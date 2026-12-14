//! Merging into HEAD, the operation stopped on conflicts (merge, cherry-pick, revert, rebase, stash) and resolving them.

use std::collections::BTreeSet;
use std::path::Path;

use git2::{Oid, Repository, RepositoryState, build::CheckoutBuilder};

use super::repo::{Identity, advance_head, ensure_clean, ensure_idle, remove_if_present, signature, workdir};
use super::{GitError, Result, short_oid};

/// What `merge` did.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum MergeOutcome {
    /// The other side was already in HEAD.
    UpToDate,
    /// HEAD moved forward to the other side (no merge commit).
    FastForwarded { to: String },
    /// A merge commit was created.
    Merged { commit: String },
    /// Would conflict in this many files: nothing changed (`stop` was off).
    WouldConflict(usize),
    /// Stopped on conflicts in this many files; the repository is now merging.
    Stopped(usize),
}

/// How an operation that may stop on conflicts went.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Applied {
    Done,
    /// Would conflict in this many files: nothing changed.
    WouldConflict(usize),
    /// Stopped on conflicts in this many files, left to resolve.
    Stopped(usize),
}

/// What left conflicts or a commit to conclude in the repository.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Operation {
    Merge,
    CherryPick,
    Revert,
    /// Stopped at `step` of `total` while rebasing `branch`; `ours` when started here, so `rebase::resume` can go on.
    Rebase {
        branch: String,
        step: usize,
        total: usize,
        ours: bool,
        /// Commits cherry-picked together onto `branch` (ours too), not a rebase of it.
        picks: bool,
    },
    /// Conflicted files with no operation to conclude here (a stash applied with conflicts, a git sequence).
    Conflicts,
}

impl Operation {
    /// Whether the composer's commit concludes it (or goes on with our rebase).
    pub fn concludes(&self) -> bool {
        match self {
            Operation::Merge | Operation::CherryPick | Operation::Revert => true,
            Operation::Rebase { ours, .. } => *ours,
            Operation::Conflicts => false,
        }
    }
}

/// The operation in progress, read from the repository.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Ongoing {
    pub op: Operation,
    /// The prepared commit message, comment lines removed.
    pub message: String,
    /// Paths still conflicted in the index.
    pub conflicts: Vec<String>,
}

/// Merge `rev` (a branch name or commit oid) into HEAD; on conflicts `stop` leaves them to resolve, else nothing changes.
pub fn merge(repo_path: &Path, rev: &str, identity: &Identity, stop: bool) -> Result<MergeOutcome> {
    let repo = super::repo::open(repo_path)?;
    preflight(&repo)?;

    let (theirs, label, refname) = resolve(&repo, rev)?;
    // From the ref when there is one, so conflict markers name the branch.
    let annotated = match &refname {
        Some(name) => repo.reference_to_annotated_commit(&repo.find_reference(name)?)?,
        None => repo.find_annotated_commit(theirs)?,
    };
    let (analysis, _) = repo.merge_analysis(&[&annotated])?;
    let head = repo.head()?;
    let head_commit = head.peel_to_commit()?;

    if analysis.is_up_to_date() {
        return Ok(MergeOutcome::UpToDate);
    }
    if analysis.is_fast_forward() {
        advance_head(&repo, theirs, &format!("merge {label}: Fast-forward"))?;
        return Ok(MergeOutcome::FastForwarded { to: short_oid(&theirs) });
    }

    let message = match head.shorthand().ok().filter(|_| head.is_branch()) {
        Some(into) => format!("Merge {label} into {into}"),
        None => format!("Merge {label}"),
    };
    let their_commit = repo.find_commit(theirs)?;
    let mut index = repo.merge_commits(&head_commit, &their_commit, None)?;
    if !index.has_conflicts() {
        let tree = repo.find_tree(index.write_tree_to(&repo)?)?;
        let sig = signature(&repo, identity)?;
        let oid = repo.commit(None, &sig, &sig, &message, &tree, &[&head_commit, &their_commit])?;
        advance_head(&repo, oid, &format!("merge {label}: Merge made by Squirken"))?;
        return Ok(MergeOutcome::Merged { commit: short_oid(&oid) });
    }
    if !stop {
        return Ok(MergeOutcome::WouldConflict(conflict_count(&index)?));
    }

    // Conflicts: let libgit2 write the merge state, markers and all.
    repo.merge(&[&annotated], None, Some(&mut conflict_checkout()))?;
    std::fs::write(repo.path().join("MERGE_MSG"), format!("{message}\n"))?;
    let conflicts = conflicted_paths(&repo)?.len();
    Ok(MergeOutcome::Stopped(conflicts))
}

/// The operation in progress, if one stopped on conflicts or waits for its commit.
pub fn ongoing(repo: &Repository) -> Result<Option<Ongoing>> {
    let op = match repo.state() {
        RepositoryState::Merge => Operation::Merge,
        RepositoryState::CherryPick => Operation::CherryPick,
        RepositoryState::Revert => Operation::Revert,
        RepositoryState::RebaseInteractive | RepositoryState::RebaseMerge => {
            let Some((op, message)) = super::rebase::ongoing(repo) else { return Ok(None) };
            return Ok(Some(Ongoing { op, message, conflicts: conflicted_paths(repo)? }));
        }
        // A sequence started with git (`cherry-pick A..B`) goes on with git: only its conflicts are resolved here.
        RepositoryState::Clean | RepositoryState::CherryPickSequence | RepositoryState::RevertSequence => {
            let conflicts = conflicted_paths(repo)?;
            return Ok((!conflicts.is_empty()).then(|| Ongoing { op: Operation::Conflicts, message: String::new(), conflicts }));
        }
        _ => return Ok(None),
    };
    let raw = std::fs::read_to_string(repo.path().join("MERGE_MSG")).unwrap_or_default();
    Ok(Some(Ongoing { op, message: strip_comments(&raw), conflicts: conflicted_paths(repo)? }))
}

/// A safe checkout that writes conflict markers.
pub(crate) fn conflict_checkout() -> CheckoutBuilder<'static> {
    let mut checkout = CheckoutBuilder::new();
    checkout.safe().allow_conflicts(true).conflict_style_merge(true);
    checkout
}

/// The outcome of an operation that just wrote its conflicts.
pub(crate) fn stopped(repo: &Repository) -> Result<Applied> {
    Ok(Applied::Stopped(conflict_count(&fresh_index(repo)?)?))
}

/// The message without git's comment lines.
pub(crate) fn strip_comments(raw: &str) -> String {
    raw.lines().filter(|l| !l.starts_with('#')).collect::<Vec<_>>().join("\n").trim().to_string()
}

/// Commit the resolved index as the merge, cherry-pick or revert in progress, and leave its state.
pub fn conclude(repo: &Repository, message: &str, identity: &Identity) -> Result<String> {
    let state = repo.state();
    let Some((other_head, what)) = other_head(state) else {
        return Err(GitError::Message("nothing to conclude".into()));
    };
    if message.trim().is_empty() {
        return Err(GitError::Message("commit message is empty".into()));
    }
    let mut index = fresh_index(repo)?;
    if index.has_conflicts() {
        return Err(GitError::Message(format!("resolve every conflict before committing the {what}")));
    }
    let tree = repo.find_tree(index.write_tree()?)?;
    let head = repo.head()?.peel_to_commit()?;
    // MERGE_HEAD lists the other parents; a cherry-pick or revert has HEAD alone.
    let others = other_heads(repo, other_head)?;
    let mut parents = vec![head.clone()];
    if state == RepositoryState::Merge {
        for oid in &others {
            parents.push(repo.find_commit(*oid)?);
        }
    } else if tree.id() == head.tree_id() {
        return Err(GitError::Message(format!("the resolved {what} changes nothing — abort it instead")));
    }
    let parent_refs: Vec<&git2::Commit> = parents.iter().collect();
    let sig = signature(repo, identity)?;
    // A cherry-pick keeps the picked commit's author.
    let author = match (state, others.first()) {
        (RepositoryState::CherryPick, Some(picked)) => repo.find_commit(*picked)?.author().to_owned(),
        _ => sig.clone(),
    };
    let oid = repo.commit(Some("HEAD"), &author, &sig, message.trim(), &tree, &parent_refs)?;
    repo.cleanup_state()?;
    Ok(short_oid(&oid))
}

/// The file naming the other side of a merge, cherry-pick or revert, and what to call it.
fn other_head(state: RepositoryState) -> Option<(&'static str, &'static str)> {
    match state {
        RepositoryState::Merge => Some(("MERGE_HEAD", "merge")),
        RepositoryState::CherryPick => Some(("CHERRY_PICK_HEAD", "cherry-pick")),
        RepositoryState::Revert => Some(("REVERT_HEAD", "revert")),
        _ => None,
    }
}

/// The commits listed in `MERGE_HEAD` (or `CHERRY_PICK_HEAD`, `REVERT_HEAD`).
fn other_heads(repo: &Repository, file: &str) -> Result<Vec<Oid>> {
    Ok(std::fs::read_to_string(repo.path().join(file))?
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty())
        .map(Oid::from_str)
        .collect::<std::result::Result<_, _>>()?)
}

/// Abandon the operation in progress like `git reset --merge`: only the paths it touched go back to HEAD.
pub fn abort(repo_path: &Path) -> Result<()> {
    let mut repo = super::repo::open(repo_path)?;
    let state = repo.state();
    match other_head(state) {
        Some((file, _)) => {
            let head = repo.head()?.peel_to_commit()?;
            let paths = touched_paths(&repo, &head, &other_heads(&repo, file)?, state == RepositoryState::Merge)?;
            if !paths.is_empty() {
                repo.reset_default(Some(head.as_object()), &paths)?;
                let mut checkout = CheckoutBuilder::new();
                checkout.force().remove_untracked(true).disable_pathspec_match(true);
                for path in &paths {
                    checkout.path(path);
                }
                repo.checkout_head(Some(&mut checkout))?;
            }
            repo.cleanup_state()?;
            Ok(())
        }
        None if matches!(state, RepositoryState::RebaseInteractive | RepositoryState::RebaseMerge) => {
            super::rebase::abort(&mut repo)
        }
        None => Err(GitError::Message("nothing to abort".into())),
    }
}

/// Paths the operation may have written: the conflicts, and what each other side changes from its base.
fn touched_paths(repo: &Repository, head: &git2::Commit, others: &[Oid], merge: bool) -> Result<Vec<String>> {
    let mut paths: BTreeSet<String> = conflicted_paths(repo)?.into_iter().collect();
    for &oid in others {
        let other = repo.find_commit(oid)?;
        // A merge brings what changed since the merge base; a cherry-pick or revert its commit's own change.
        let base = if merge {
            repo.merge_base(head.id(), oid).ok().map(|b| repo.find_commit(b)).transpose()?
        } else {
            other.parent(0).ok()
        };
        let base_tree = base.map(|b| b.tree()).transpose()?;
        let diff = repo.diff_tree_to_tree(base_tree.as_ref(), Some(&other.tree()?), None)?;
        paths.extend(super::rebase::diff_paths(&diff).map(|p| p.to_string_lossy().into_owned()));
    }
    Ok(paths.into_iter().collect())
}

// --- conflict resolution ---------------------------------------------------

/// A piece of a conflicted file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Region {
    /// Text both sides agree on (line endings kept).
    Common(String),
    Conflict(Conflict),
}

/// One `<<<<<<<` … `>>>>>>>` block.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Conflict {
    /// Labels after the markers (e.g. `HEAD`, `feature`).
    pub ours_label: String,
    pub theirs_label: String,
    pub ours: String,
    /// The common ancestor's text, when the markers include it (diff3 style).
    pub base: Option<String>,
    pub theirs: String,
}

/// A conflicted file as it is on disk, split into regions.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ConflictFile {
    pub path: String,
    pub regions: Vec<Region>,
    /// The file isn't text, or one side deleted it: only whole-file choices apply.
    pub whole_file_only: bool,
    /// Which sides exist in the index (false: that side deleted the file).
    pub has_ours: bool,
    pub has_theirs: bool,
}

impl ConflictFile {
    pub fn conflict_count(&self) -> usize {
        self.regions.iter().filter(|r| matches!(r, Region::Conflict(_))).count()
    }
}

/// How to settle one conflict block (or a whole file).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Pick {
    Ours,
    Theirs,
    /// Ours, then theirs.
    Both,
}

/// Read and parse a conflicted file.
pub fn conflict_file(repo: &Repository, rel: &str) -> Result<ConflictFile> {
    let (has_ours, has_theirs) = stage_presence(repo, rel)?;
    let workdir = workdir(repo)?;
    let bytes = std::fs::read(workdir.join(rel)).unwrap_or_default();
    let text = String::from_utf8(bytes).ok().filter(|t| !t.contains('\0'));
    let (regions, whole_file_only) = match text {
        Some(t) if has_ours && has_theirs => (parse(&t), false),
        _ => (Vec::new(), true),
    };
    Ok(ConflictFile { path: rel.to_string(), regions, whole_file_only, has_ours, has_theirs })
}

/// Replace conflict block `n` (0-based, in file order) with `pick`.
pub fn resolve_block(repo: &Repository, rel: &str, n: usize, pick: Pick) -> Result<()> {
    let full = workdir(repo)?.join(rel);
    let text = std::fs::read_to_string(&full)?;
    let mut regions = parse(&text);
    let block = regions
        .iter_mut()
        .filter(|r| matches!(r, Region::Conflict(_)))
        .nth(n)
        .ok_or_else(|| GitError::Message("that conflict is already resolved — refresh".into()))?;
    if let Region::Conflict(c) = block {
        *block = Region::Common(match pick {
            Pick::Ours => c.ours.clone(),
            Pick::Theirs => c.theirs.clone(),
            Pick::Both => join_sides(&c.ours, &c.theirs),
        });
    }
    std::fs::write(&full, render(&regions))?;
    Ok(())
}

/// Resolve the whole file to one side's index stage (deleting it if that side did), staged.
pub fn resolve_file(repo: &Repository, rel: &str, pick: Pick) -> Result<()> {
    let stage = match pick {
        Pick::Ours => 2,
        Pick::Theirs => 3,
        Pick::Both => return Err(GitError::Message("pick one side for the whole file".into())),
    };
    let full = workdir(repo)?.join(rel);
    let mut index = fresh_index(repo)?;
    match index.get_path(Path::new(rel), stage) {
        Some(entry) => {
            let blob = repo.find_blob(entry.id)?;
            if let Some(parent) = full.parent() {
                std::fs::create_dir_all(parent)?;
            }
            write_entry(&full, blob.content(), entry.mode)?;
            index.add_path(Path::new(rel))?;
        }
        None => {
            remove_if_present(&full)?;
            index.remove_path(Path::new(rel))?;
        }
    }
    index.write()?;
    Ok(())
}

/// Write an index entry's content as its mode says: a symlink, or a file with or without the exec bit.
fn write_entry(full: &Path, content: &[u8], mode: u32) -> Result<()> {
    // Never write through whatever sits there now (a symlink would redirect the write).
    if std::fs::symlink_metadata(full).is_ok_and(|m| !m.is_dir()) {
        std::fs::remove_file(full)?;
    }
    #[cfg(unix)]
    {
        use std::os::unix::ffi::OsStrExt;
        use std::os::unix::fs::PermissionsExt;
        if mode == 0o120000 {
            std::os::unix::fs::symlink(std::ffi::OsStr::from_bytes(content), full)?;
            return Ok(());
        }
        std::fs::write(full, content)?;
        let perms = if mode == 0o100755 { 0o755 } else { 0o644 };
        std::fs::set_permissions(full, std::fs::Permissions::from_mode(perms))?;
    }
    #[cfg(not(unix))]
    {
        let _ = mode;
        std::fs::write(full, content)?;
    }
    Ok(())
}

/// Stage the file as on disk, clearing its conflict; refused while markers remain.
pub fn mark_resolved(repo: &Repository, rel: &str) -> Result<()> {
    let full = workdir(repo)?.join(rel);
    let mut index = fresh_index(repo)?;
    if std::fs::symlink_metadata(&full).is_ok() {
        if let Ok(text) = std::fs::read_to_string(&full)
            && parse(&text).iter().any(|r| matches!(r, Region::Conflict(_)))
        {
            return Err(GitError::Message(format!(
                "{rel} still has conflict markers — pick a side for each block first"
            )));
        }
        index.add_path(Path::new(rel))?;
    } else {
        index.remove_path(Path::new(rel))?;
    }
    index.write()?;
    Ok(())
}

/// Split text into common and conflict regions; unterminated markers stay plain text.
pub fn parse(text: &str) -> Vec<Region> {
    enum Part {
        Ours,
        Base,
        Theirs,
    }
    let mut out: Vec<Region> = Vec::new();
    let mut common = String::new();
    let mut open: Option<(Conflict, Part, String)> = None; // (block, part, raw text so far)

    for line in text.split_inclusive('\n') {
        let bare = line.trim_end_matches(['\n', '\r']);
        match &mut open {
            None => {
                if let Some(label) = marker(bare, '<') {
                    let c = Conflict {
                        ours_label: label.to_string(),
                        theirs_label: String::new(),
                        ours: String::new(),
                        base: None,
                        theirs: String::new(),
                    };
                    open = Some((c, Part::Ours, line.to_string()));
                } else {
                    common.push_str(line);
                }
            }
            Some((c, part, raw)) => {
                raw.push_str(line);
                if matches!(part, Part::Ours) && marker(bare, '|').is_some() {
                    c.base = Some(String::new());
                    *part = Part::Base;
                } else if !matches!(part, Part::Theirs) && marker(bare, '=').is_some() {
                    *part = Part::Theirs;
                } else if matches!(part, Part::Theirs) && let Some(label) = marker(bare, '>') {
                    c.theirs_label = label.to_string();
                    if !common.is_empty() {
                        out.push(Region::Common(std::mem::take(&mut common)));
                    }
                    let (c, _, _) = open.take().expect("open block");
                    out.push(Region::Conflict(c));
                } else {
                    match part {
                        Part::Ours => c.ours.push_str(line),
                        Part::Base => c.base.get_or_insert_with(String::new).push_str(line),
                        Part::Theirs => c.theirs.push_str(line),
                    }
                }
            }
        }
    }
    if let Some((_, _, raw)) = open {
        common.push_str(&raw);
    }
    if !common.is_empty() {
        out.push(Region::Common(common));
    }
    out
}

/// Seven `ch`s at the start of the line, then the label (`=======` has none).
fn marker(line: &str, ch: char) -> Option<&str> {
    let run = match ch {
        '<' => "<<<<<<<",
        '|' => "|||||||",
        '=' => "=======",
        '>' => ">>>>>>>",
        _ => return None,
    };
    let rest = line.strip_prefix(run)?;
    if ch == '=' {
        return rest.trim().is_empty().then_some("");
    }
    if rest.starts_with(ch) {
        return None;
    }
    Some(rest.trim())
}

fn render(regions: &[Region]) -> String {
    let mut out = String::new();
    for r in regions {
        match r {
            Region::Common(t) => out.push_str(t),
            Region::Conflict(c) => {
                let nl = if c.ours.contains("\r\n") || c.theirs.contains("\r\n") { "\r\n" } else { "\n" };
                out.push_str(&format!("<<<<<<< {}{nl}", c.ours_label));
                out.push_str(&c.ours);
                if let Some(base) = &c.base {
                    out.push_str(&format!("|||||||{nl}"));
                    out.push_str(base);
                }
                out.push_str(&format!("======={nl}"));
                out.push_str(&c.theirs);
                out.push_str(&format!(">>>>>>> {}{nl}", c.theirs_label));
            }
        }
    }
    out
}

/// Ours then theirs, with a newline between them if ours lacks one.
fn join_sides(ours: &str, theirs: &str) -> String {
    if ours.is_empty() || ours.ends_with('\n') {
        format!("{ours}{theirs}")
    } else {
        format!("{ours}\n{theirs}")
    }
}

// --- helpers ---------------------------------------------------------------

fn preflight(repo: &Repository) -> Result<()> {
    ensure_idle(repo)?;
    if repo.head().is_err() {
        return Err(GitError::Message("commit something before merging".into()));
    }
    ensure_clean(repo, "merging")
}

/// The commit to merge, its label for the message, and its ref (so markers name the branch).
fn resolve(repo: &Repository, rev: &str) -> Result<(Oid, String, Option<String>)> {
    for (kind, what) in [
        (git2::BranchType::Local, "branch"),
        (git2::BranchType::Remote, "remote-tracking branch"),
    ] {
        if let Ok(b) = repo.find_branch(rev, kind) {
            let oid = b.get().peel_to_commit()?.id();
            let refname = b.get().name().ok().map(str::to_string);
            return Ok((oid, format!("{what} '{rev}'"), refname));
        }
    }
    let oid = repo.revparse_single(rev)?.peel_to_commit()?.id();
    Ok((oid, format!("commit '{}'", short_oid(&oid)), None))
}

fn conflicted_paths(repo: &Repository) -> Result<Vec<String>> {
    paths_in_conflict(&fresh_index(repo)?)
}

/// How many files an (in-memory) index leaves conflicted.
pub(crate) fn conflict_count(index: &git2::Index) -> Result<usize> {
    Ok(paths_in_conflict(index)?.len())
}

fn paths_in_conflict(index: &git2::Index) -> Result<Vec<String>> {
    let mut out: Vec<String> = Vec::new();
    for c in index.conflicts()? {
        let c = c?;
        let entry = c.our.or(c.their).or(c.ancestor);
        if let Some(e) = entry {
            let path = String::from_utf8_lossy(&e.path).into_owned();
            if !out.contains(&path) {
                out.push(path);
            }
        }
    }
    out.sort();
    Ok(out)
}

/// Whether the index holds an "ours" (stage 2) and "theirs" (stage 3) entry.
fn stage_presence(repo: &Repository, rel: &str) -> Result<(bool, bool)> {
    let index = fresh_index(repo)?;
    let p = Path::new(rel);
    Ok((index.get_path(p, 2).is_some(), index.get_path(p, 3).is_some()))
}

/// The index re-read from disk: another handle may have rewritten it within the cached mtime.
pub(crate) fn fresh_index(repo: &Repository) -> Result<git2::Index> {
    let mut index = repo.index()?;
    index.read(true)?;
    Ok(index)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::{branch, testutil::TestRepo};

    fn identity() -> Identity {
        Identity { name: "Merger".into(), email: "m@example.com".into() }
    }

    fn read(t: &TestRepo, rel: &str) -> Option<String> {
        std::fs::read_to_string(t.path().join(rel)).ok()
    }

    fn default_branch(t: &TestRepo) -> String {
        t.repo.head().unwrap().shorthand().unwrap().to_string()
    }

    /// main: base → main edit; topic: base → topic edit, both on `file`.
    fn diverged(file: &str, main: &str, topic: &str) -> (TestRepo, String) {
        let t = TestRepo::new();
        t.commit_file(file, "L1\nL2\nL3\n", "base");
        let main_name = default_branch(&t);
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        t.commit_file(file, topic, "topic edit");
        branch::switch(&t.repo, &main_name).unwrap();
        t.commit_file(file, main, "main edit");
        (t, main_name)
    }

    #[test]
    fn fast_forward() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let main = default_branch(&t);
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        let tip = t.commit_file("b.txt", "b", "topic");
        branch::switch(&t.repo, &main).unwrap();

        let out = merge(t.path(), "topic", &identity(), true).unwrap();
        assert_eq!(out, MergeOutcome::FastForwarded { to: short_oid(&tip) });
        assert_eq!(t.repo.head().unwrap().target().unwrap(), tip);
        assert_eq!(read(&t, "b.txt").as_deref(), Some("b"));
        assert_eq!(merge(t.path(), "topic", &identity(), true).unwrap(), MergeOutcome::UpToDate);
    }

    #[test]
    fn clean_merge_creates_commit() {
        let (t, main) = diverged("a.txt", "MAIN\nL2\nL3\n", "L1\nL2\nTOPIC\n");
        let out = merge(t.path(), "topic", &identity(), true).unwrap();
        assert!(matches!(out, MergeOutcome::Merged { .. }), "{out:?}");
        let head = t.repo.head().unwrap().peel_to_commit().unwrap();
        assert_eq!(head.parent_count(), 2);
        assert_eq!(head.summary().unwrap().unwrap(), format!("Merge branch 'topic' into {main}"));
        assert_eq!(read(&t, "a.txt").as_deref(), Some("MAIN\nL2\nTOPIC\n"));
        assert_eq!(t.repo.state(), RepositoryState::Clean);
    }

    #[test]
    fn dirty_tree_refused() {
        let (t, _) = diverged("a.txt", "MAIN\nL2\nL3\n", "L1\nL2\nTOPIC\n");
        std::fs::write(t.path().join("a.txt"), "dirty\n").unwrap();
        assert!(merge(t.path(), "topic", &identity(), true).is_err());
    }

    #[test]
    fn a_conflict_without_stop_changes_nothing() {
        let (t, _) = diverged("a.txt", "MAIN\nL2\nL3\n", "TOPIC\nL2\nL3\n");
        let head = t.repo.head().unwrap().target();
        assert_eq!(merge(t.path(), "topic", &identity(), false).unwrap(), MergeOutcome::WouldConflict(1));
        assert_eq!(t.repo.state(), RepositoryState::Clean);
        assert_eq!(t.repo.head().unwrap().target(), head);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("MAIN\nL2\nL3\n"));
    }

    #[test]
    fn conflict_resolve_blocks_and_conclude() {
        let (t, _) = diverged("a.txt", "MAIN\nL2\nL3\n", "TOPIC\nL2\nL3\n");
        let out = merge(t.path(), "topic", &identity(), true).unwrap();
        assert_eq!(out, MergeOutcome::Stopped(1));

        let st = ongoing(&t.repo).unwrap().unwrap();
        assert_eq!(st.conflicts, vec!["a.txt".to_string()]);
        assert!(st.message.starts_with("Merge branch 'topic'"));

        let cf = conflict_file(&t.repo, "a.txt").unwrap();
        assert_eq!(cf.conflict_count(), 1);
        let Region::Conflict(c) = &cf.regions[0] else { panic!("{cf:?}") };
        assert_eq!(c.ours, "MAIN\n");
        assert_eq!(c.theirs, "TOPIC\n");
        assert_eq!(c.theirs_label, "topic");

        // Not resolved yet: committing and marking are refused.
        assert!(conclude(&t.repo, &st.message, &identity()).is_err());
        assert!(mark_resolved(&t.repo, "a.txt").is_err());

        resolve_block(&t.repo, "a.txt", 0, Pick::Both).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("MAIN\nTOPIC\nL2\nL3\n"));
        mark_resolved(&t.repo, "a.txt").unwrap();
        assert!(ongoing(&t.repo).unwrap().unwrap().conflicts.is_empty());

        conclude(&t.repo, &st.message, &identity()).unwrap();
        assert_eq!(t.repo.state(), RepositoryState::Clean);
        let head = t.repo.head().unwrap().peel_to_commit().unwrap();
        assert_eq!(head.parent_count(), 2);
    }

    #[test]
    fn resolve_whole_file_and_abort() {
        let (t, _) = diverged("a.txt", "MAIN\nL2\nL3\n", "TOPIC\nL2\nL3\n");
        merge(t.path(), "topic", &identity(), true).unwrap();
        resolve_file(&t.repo, "a.txt", Pick::Theirs).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("TOPIC\nL2\nL3\n"));
        assert!(ongoing(&t.repo).unwrap().unwrap().conflicts.is_empty());

        abort(t.path()).unwrap();
        assert_eq!(t.repo.state(), RepositoryState::Clean);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("MAIN\nL2\nL3\n"));
    }

    #[test]
    fn abort_keeps_unrelated_local_changes() {
        let t = TestRepo::new();
        t.commit_file("other.txt", "committed\n", "other");
        t.commit_file("a.txt", "L1\n", "base");
        let main = default_branch(&t);
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        t.commit_file("added.txt", "new\n", "topic adds");
        t.commit_file("a.txt", "TOPIC\n", "topic edit");
        branch::switch(&t.repo, &main).unwrap();
        t.commit_file("a.txt", "MAIN\n", "main edit");

        assert_eq!(merge(t.path(), "topic", &identity(), true).unwrap(), MergeOutcome::Stopped(1));
        // As if the merge had been started from a dirty tree with git.
        std::fs::write(t.path().join("other.txt"), "local edit\n").unwrap();
        std::fs::write(t.path().join("stray.txt"), "untracked\n").unwrap();

        abort(t.path()).unwrap();
        assert_eq!(t.repo.state(), RepositoryState::Clean);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("MAIN\n"));
        assert_eq!(read(&t, "added.txt"), None);
        assert_eq!(read(&t, "other.txt").as_deref(), Some("local edit\n"));
        assert_eq!(read(&t, "stray.txt").as_deref(), Some("untracked\n"));
        let index = fresh_index(&t.repo).unwrap();
        assert!(!index.has_conflicts());
        assert!(index.get_path(Path::new("added.txt"), 0).is_none());
        let head = t.repo.head().unwrap().peel_to_tree().unwrap();
        let entry = index.get_path(Path::new("a.txt"), 0).unwrap();
        assert_eq!(entry.id, head.get_path(Path::new("a.txt")).unwrap().id());
    }

    #[cfg(unix)]
    #[test]
    fn whole_file_resolution_keeps_the_exec_bit() {
        use std::os::unix::fs::PermissionsExt;
        let t = TestRepo::new();
        t.commit_file("run.sh", "L1\n", "base");
        let main = default_branch(&t);
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        let full = t.path().join("run.sh");
        std::fs::set_permissions(&full, std::fs::Permissions::from_mode(0o755)).unwrap();
        t.commit_file("run.sh", "TOPIC\n", "topic edit");
        branch::switch(&t.repo, &main).unwrap();
        t.commit_file("run.sh", "MAIN\n", "main edit");

        assert_eq!(merge(t.path(), "topic", &identity(), true).unwrap(), MergeOutcome::Stopped(1));
        resolve_file(&t.repo, "run.sh", Pick::Theirs).unwrap();
        assert_eq!(read(&t, "run.sh").as_deref(), Some("TOPIC\n"));
        let mode = std::fs::metadata(&full).unwrap().permissions().mode();
        assert_eq!(mode & 0o111, 0o111, "{mode:o}");
        let entry = t.repo.index().unwrap().get_path(Path::new("run.sh"), 0).unwrap();
        assert_eq!(entry.mode, 0o100755);
    }

    #[test]
    fn modify_delete_conflict_is_whole_file() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "base");
        let main = default_branch(&t);
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        {
            let mut i = t.repo.index().unwrap();
            i.remove_path(Path::new("a.txt")).unwrap();
            i.write().unwrap();
            std::fs::remove_file(t.path().join("a.txt")).unwrap();
            let tree = t.repo.find_tree(i.write_tree().unwrap()).unwrap();
            let sig = t.repo.signature().unwrap();
            let parent = t.repo.head().unwrap().peel_to_commit().unwrap();
            t.repo.commit(Some("HEAD"), &sig, &sig, "delete", &tree, &[&parent]).unwrap();
        }
        branch::switch(&t.repo, &main).unwrap();
        t.commit_file("a.txt", "2\n", "modify");

        assert_eq!(merge(t.path(), "topic", &identity(), true).unwrap(), MergeOutcome::Stopped(1));
        let cf = conflict_file(&t.repo, "a.txt").unwrap();
        assert!(cf.whole_file_only && cf.has_ours && !cf.has_theirs);
        resolve_file(&t.repo, "a.txt", Pick::Theirs).unwrap();
        assert_eq!(read(&t, "a.txt"), None);
        assert!(ongoing(&t.repo).unwrap().unwrap().conflicts.is_empty());
    }

    #[test]
    fn parse_round_trips_and_handles_diff3() {
        let text = "a\n<<<<<<< HEAD\nours\n||||||| base\nold\n=======\ntheirs\n>>>>>>> topic\nz\n";
        let regions = parse(text);
        assert_eq!(regions.len(), 3);
        let Region::Conflict(c) = &regions[1] else { panic!() };
        assert_eq!((c.ours.as_str(), c.base.as_deref(), c.theirs.as_str()), ("ours\n", Some("old\n"), "theirs\n"));
        assert_eq!(c.theirs_label, "topic");

        let plain = "x\n<<<<<<< HEAD\nunterminated\n";
        assert_eq!(parse(plain), vec![Region::Common(plain.to_string())]);
        assert_eq!(render(&parse("<<<<<<< a\r\n1\r\n=======\r\n2\r\n>>>>>>> b\r\n")), "<<<<<<< a\r\n1\r\n=======\r\n2\r\n>>>>>>> b\r\n");
    }
}


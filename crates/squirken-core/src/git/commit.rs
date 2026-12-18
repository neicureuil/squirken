//! Reading commit details and creating commits.

use git2::{Oid, Repository, Signature};

use super::repo::Identity;
use super::{ChangeKind, GitError, Result, short_oid};

/// Per-file change summary shown in the commit details panel.
#[derive(Debug, Clone)]
pub struct FileChange {
    pub path: String,
    pub change: ChangeKind,
    pub additions: usize,
    pub deletions: usize,
}

/// Everything the right-hand details panel needs about one commit.
#[derive(Debug, Clone)]
pub struct CommitDetails {
    pub oid: String,
    pub short_oid: String,
    pub summary: String,
    pub body: String,
    pub author_name: String,
    pub author_email: String,
    /// Author timestamp, seconds since epoch (UTC).
    pub author_time: i64,
    pub committer_name: String,
    pub committer_time: i64,
    /// Full ids: the front end shortens them for display and selects by them.
    pub parents: Vec<String>,
    pub files: Vec<FileChange>,
}

/// Load full details for a commit, including its per-file change summary.
pub fn details(repo: &Repository, oid: &str) -> Result<CommitDetails> {
    let oid = Oid::from_str(oid)?;
    let commit = repo.find_commit(oid)?;

    let author = commit.author();
    let committer = commit.committer();
    let summary = commit.summary().ok().flatten().unwrap_or("").to_string();
    let body = commit.body().ok().flatten().unwrap_or("").trim_end().to_string();

    let parents: Vec<String> = commit.parent_ids().map(|p| p.to_string()).collect();

    let files = super::diff::commit_stats(repo, &oid.to_string())?
        .into_iter()
        .map(|d| FileChange {
            path: d.display_path().to_string(),
            change: classify(&d),
            additions: d.additions,
            deletions: d.deletions,
        })
        .collect();

    Ok(CommitDetails {
        oid: oid.to_string(),
        short_oid: short_oid(&oid),
        summary,
        body,
        author_name: author.name().unwrap_or("").to_string(),
        author_email: author.email().unwrap_or("").to_string(),
        author_time: author.when().seconds(),
        committer_name: committer.name().unwrap_or("").to_string(),
        committer_time: committer.when().seconds(),
        parents,
        files,
    })
}

fn classify(d: &super::diff::FileDiff) -> ChangeKind {
    match (&d.old_path, &d.new_path) {
        (None, Some(_)) => ChangeKind::Added,
        (Some(_), None) => ChangeKind::Deleted,
        (Some(o), Some(n)) if o != n => ChangeKind::Renamed,
        _ => ChangeKind::Modified,
    }
}

/// Create a commit from the current index onto HEAD using `identity`.
/// Handles the unborn-branch (very first commit) case.
pub fn create(repo: &Repository, message: &str, identity: &Identity) -> Result<Oid> {
    let sig = committer(message, identity)?;
    // A merge concludes through `merge::conclude`; a plain commit here would drop MERGE_HEAD.
    super::repo::ensure_idle(repo)?;

    let mut index = repo.index()?;
    let tree_oid = index.write_tree()?;
    let tree = repo.find_tree(tree_oid)?;

    let parents: Vec<git2::Commit> = match repo.head() {
        Ok(head) => vec![head.peel_to_commit()?],
        Err(e) if e.code() == git2::ErrorCode::UnbornBranch => vec![],
        Err(e) => return Err(e.into()),
    };
    let parent_refs: Vec<&git2::Commit> = parents.iter().collect();

    let oid = repo.commit(Some("HEAD"), &sig, &sig, message.trim(), &tree, &parent_refs)?;
    Ok(oid)
}

/// HEAD's message to prefill when amending, and whether it is already pushed upstream.
#[derive(Debug, Clone)]
pub struct AmendBase {
    pub message: String,
    pub pushed: bool,
}

/// Read HEAD for amending. Fails on an unborn branch.
pub fn amend_base(repo: &Repository) -> Result<AmendBase> {
    let head = repo
        .head()
        .map_err(|_| GitError::Message("there is no commit to amend yet".into()))?;
    let commit = head.peel_to_commit()?;
    let pushed = head
        .is_branch()
        .then(|| git2::Branch::wrap(head))
        .and_then(|b| b.upstream().ok())
        .and_then(|up| up.get().target())
        .is_some_and(|up| {
            up == commit.id() || repo.graph_descendant_of(up, commit.id()).unwrap_or(false)
        });
    Ok(AmendBase {
        message: String::from_utf8_lossy(commit.message_bytes()).trim_end().to_string(),
        pushed,
    })
}

/// Replace HEAD with the current index and `message`, keeping its author.
pub fn amend(repo: &Repository, message: &str, identity: &Identity) -> Result<Oid> {
    let sig = committer(message, identity)?;
    super::repo::ensure_idle(repo)?;
    let head = repo
        .head()
        .map_err(|_| GitError::Message("there is no commit to amend yet".into()))?
        .peel_to_commit()?;
    let tree = repo.find_tree(repo.index()?.write_tree()?)?;
    Ok(head.amend(Some("HEAD"), None, Some(&sig), None, Some(message.trim()), Some(&tree))?)
}

/// The committer signature, once the message and identity are usable.
fn committer(message: &str, identity: &Identity) -> Result<Signature<'static>> {
    if message.trim().is_empty() {
        return Err(GitError::Message("commit message is empty".into()));
    }
    if !identity.is_complete() {
        return Err(GitError::Message(
            "set your name and email in settings before committing".into(),
        ));
    }
    Ok(Signature::now(identity.name.trim(), identity.email.trim())?)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn create_and_read_details() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "init");

        // Stage a change and commit via our own code path.
        std::fs::write(t.workdir().join("a.txt"), "1\n2\n").unwrap();
        crate::git::status::stage(&t.repo, "a.txt").unwrap();
        let id = Identity {
            name: "Dana".into(),
            email: "dana@example.com".into(),
        };
        let oid = create(&t.repo, "add a line\n\nwith a body", &id).unwrap();

        let d = details(&t.repo, &oid.to_string()).unwrap();
        assert_eq!(d.summary, "add a line");
        assert_eq!(d.body, "with a body");
        assert_eq!(d.author_name, "Dana");
        let parent = t.repo.find_commit(oid).unwrap().parent_id(0).unwrap();
        assert_eq!(d.parents, vec![parent.to_string()]);
        assert!(d.files.iter().any(|f| f.path == "a.txt" && f.additions >= 1));
    }

    #[test]
    fn body_survives_a_multi_line_subject() {
        let t = TestRepo::new();
        let oid = t.commit_file("a.txt", "1\n", "first line\nsecond line\n\nthe body");
        let d = details(&t.repo, &oid.to_string()).unwrap();
        assert_eq!(d.summary, "first line second line");
        assert_eq!(d.body, "the body");
        assert_eq!(d.files[0].additions, 1);
    }

    #[test]
    fn commit_refused_mid_merge() {
        let t = TestRepo::new();
        let head = t.commit_file("a.txt", "1\n", "init");
        std::fs::write(t.repo.path().join("MERGE_HEAD"), format!("{head}\n")).unwrap();
        let id = Identity { name: "Dana".into(), email: "dana@example.com".into() };
        assert!(create(&t.repo, "msg", &id).is_err());
    }

    #[test]
    fn empty_message_rejected() {
        let t = TestRepo::new();
        let id = Identity {
            name: "Dana".into(),
            email: "dana@example.com".into(),
        };
        assert!(create(&t.repo, "   ", &id).is_err());
    }

    #[test]
    fn amend_replaces_head() {
        let t = TestRepo::new();
        let base = t.commit_file("a.txt", "1\n", "init");
        let old = t.commit_file("a.txt", "2\n", "tpyo\n\nbody");

        let b = amend_base(&t.repo).unwrap();
        assert_eq!(b.message, "tpyo\n\nbody");
        assert!(!b.pushed);

        std::fs::write(t.workdir().join("b.txt"), "b").unwrap();
        crate::git::status::stage(&t.repo, "b.txt").unwrap();
        let id = Identity {
            name: "Dana".into(),
            email: "dana@example.com".into(),
        };
        let oid = amend(&t.repo, "typo fixed", &id).unwrap();
        assert_ne!(oid, old);

        let c = t.repo.find_commit(oid).unwrap();
        assert_eq!(c.message().unwrap(), "typo fixed");
        assert_eq!(c.parent_ids().collect::<Vec<_>>(), vec![base]);
        assert_eq!(c.author().name().unwrap(), "Test User");
        assert_eq!(c.committer().name().unwrap(), "Dana");
        assert!(c.tree().unwrap().get_path(std::path::Path::new("b.txt")).is_ok());
        assert_eq!(t.repo.head().unwrap().target().unwrap(), oid);
    }

    #[test]
    fn amend_base_detects_pushed_head() {
        let t = TestRepo::new();
        let head = t.commit_file("a.txt", "1\n", "init");
        // A fake remote-tracking branch at HEAD, set as upstream.
        t.repo.reference("refs/remotes/origin/main", head, true, "test").unwrap();
        let mut cfg = t.repo.config().unwrap();
        let branch = t.repo.head().unwrap().shorthand().unwrap().to_string();
        cfg.set_str(&format!("branch.{branch}.remote"), "origin").unwrap();
        cfg.set_str(&format!("branch.{branch}.merge"), "refs/heads/main").unwrap();
        cfg.set_str("remote.origin.url", "https://example.com/x.git").unwrap();
        cfg.set_str("remote.origin.fetch", "+refs/heads/*:refs/remotes/origin/*").unwrap();
        assert!(amend_base(&t.repo).unwrap().pushed);

        t.commit_file("a.txt", "2\n", "local");
        assert!(!amend_base(&t.repo).unwrap().pushed);
    }
}

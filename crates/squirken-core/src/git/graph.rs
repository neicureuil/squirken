//! Commit-graph lane layout: a `git log --all --graph` computed off the UI
//! thread into plain data the canvas renderer can draw directly.
//!
//! Algorithm (see project spec):
//!   1. Collect the page of commits: HEAD's own line is walked first (so the
//!      current branch is always loaded, even when other branches are far ahead
//!      in time), then the rest of the refs fill the budget newest-first.
//!   2. Order them children-before-parents, but float HEAD's line to the top so
//!      the current branch leads the graph (a commit can never sit above its own
//!      children, so a branch strictly ahead of HEAD still renders above it).
//!   3. Maintain `lanes`: each slot holds the oid that lane is heading toward.
//!   4. For each commit C: its column is the leftmost lane already heading to C
//!      (or a fresh lane if C is a branch tip). The first parent keeps C's lane;
//!      extra parents (merges) take free/new lanes; lanes that converged on C
//!      are freed.
//!   5. Emit per-commit geometry. Edge `to_col` is fixed up to the parent's real
//!      column in a second pass so curves land on the parent dot.

use std::collections::{BTreeSet, HashMap, HashSet};

use git2::{Oid, Repository};

use super::{RefKind, RefLabel, Result};

/// An edge from a commit down to one of its parents.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ParentLink {
    pub oid: String,
    pub from_col: usize,
    /// Column of the parent dot (fixed up after layout). Falls back to the
    /// reserved lane when the parent is beyond the loaded page.
    pub to_col: usize,
    /// Lane index the edge belongs to, used to pick its color.
    pub color: usize,
}

/// A laid-out commit ready to render.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GraphNode {
    pub oid: String,
    pub summary: String,
    pub author_name: String,
    pub author_email: String,
    pub time: i64,
    pub column: usize,
    pub row: usize,
    pub parents: Vec<ParentLink>,
    pub refs: Vec<RefLabel>,
    pub is_merge: bool,
    /// Synthetic "uncommitted changes" node sitting on HEAD's lane (row 0).
    pub is_wip: bool,
}

/// The full laid-out graph for the current page.
#[derive(Debug, Clone, Default)]
pub struct CommitGraph {
    pub nodes: Vec<GraphNode>,
    /// Widest lane index used + 1 (drives canvas width).
    pub lane_count: usize,
    /// True if the revwalk had more commits than `limit`.
    pub has_more: bool,
}

/// Which branches (full ref names) the graph walks; the checked-out branch always shows.
#[derive(Debug, Clone, Default, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct RefFilter {
    /// Left out: their commits only show if another shown ref reaches them.
    #[serde(default)]
    pub hidden: BTreeSet<String>,
    /// When non-empty, only these branches (plus HEAD) are walked, tags excluded.
    #[serde(default)]
    pub solo: BTreeSet<String>,
}

impl RefFilter {
    pub fn is_active(&self) -> bool {
        !self.hidden.is_empty() || !self.solo.is_empty()
    }

    /// Whether the graph walks `refname`. `head` is HEAD's branch ref, if any.
    pub fn shows(&self, refname: &str, head: Option<&str>) -> bool {
        if head == Some(refname) {
            return true;
        }
        if !self.solo.is_empty() {
            return self.solo.contains(refname);
        }
        !self.hidden.contains(refname)
    }

    /// Whether a ref pill is drawn: tags unless soloing, branches per `shows`.
    fn shows_label(&self, label: &RefLabel, head: Option<&str>) -> bool {
        let full = match label.kind {
            RefKind::Head => return true,
            RefKind::Tag => return self.solo.is_empty(),
            RefKind::LocalBranch => format!("refs/heads/{}", label.name),
            RefKind::RemoteBranch => format!("refs/remotes/{}", label.name),
        };
        self.shows(&full, head)
    }
}

/// Build the laid-out graph for the first `limit` commits reachable from all
/// refs. `decorations` maps oid → ref pills (from `branch::decorations`).
pub fn build(
    repo: &Repository,
    decorations: &HashMap<Oid, Vec<RefLabel>>,
    limit: usize,
    include_uncommitted: bool,
    filter: &RefFilter,
) -> Result<CommitGraph> {
    let head = repo.head().ok();
    let head_ref = head.as_ref().filter(|h| h.is_branch()).and_then(|h| h.name().ok().map(str::to_string));
    let head_ref = head_ref.as_deref();
    let head_tip = head.as_ref().and_then(|h| h.peel_to_commit().ok()).map(|c| c.id());

    // HEAD's reachable line (bounded). Used both to float the current branch to
    // the top and to guarantee it's loaded when it's behind other branches.
    let mut head_set: HashSet<Oid> = HashSet::new();
    let mut head_line: Vec<Oid> = Vec::new();
    let mut cache = CommitCache::default();
    // Both walks are `newest_first`: they read about `limit` commits. (A
    // libgit2 revwalk sorted by time or topology reads the *whole* history
    // before yielding anything — ~100 ms per 30k commits, on every reload.)
    // Which commits make the page is all they decide; the page itself is put
    // in children-before-parents order by `topo_order_head_first` below.
    if let Some(tip) = head_tip {
        let (line, _) = newest_first(repo, &mut cache, &[tip], limit)?;
        head_set.extend(line.iter().copied());
        head_line = line;
    }

    // Newest-first across every ref, peeled to the commit it points at.
    let mut tips: Vec<Oid> = Vec::new();
    for reference in repo.references()? {
        let reference = reference?;
        // Branches and tags only (not refs/stash, notes, …); `origin/HEAD` aliases a branch.
        let Ok(name) = reference.name() else { continue };
        let walked = ["refs/heads/", "refs/remotes/", "refs/tags/"].iter().any(|p| name.starts_with(p));
        if !walked || reference.kind() == Some(git2::ReferenceType::Symbolic) {
            continue;
        }
        // Detached HEAD is pushed below; a soloed or hidden branch is skipped.
        if filter.is_active() && !filter.shows(name, head_ref) {
            continue;
        }
        if let Ok(commit) = reference.peel_to_commit() {
            tips.push(commit.id());
        }
    }
    // HEAD always shows, even detached or with every branch filtered out.
    if let Some(tip) = head_tip {
        tips.push(tip);
    }
    let (base, mut has_more) = newest_first(repo, &mut cache, &tips, limit)?;
    let base_set: HashSet<Oid> = base.iter().copied().collect();

    // Assemble the page. When HEAD's tip isn't among the newest commits (we're on
    // a branch that's behind others in time), seed its line first so the current
    // branch stays visible; otherwise the ref walk already covers it.
    let mut candidates: Vec<Oid> = Vec::new();
    let mut seen: HashSet<Oid> = HashSet::new();
    if head_tip.is_some_and(|h| !base_set.contains(&h)) {
        for &oid in &head_line {
            if candidates.len() >= limit {
                has_more = true;
                break;
            }
            if seen.insert(oid) {
                candidates.push(oid);
            }
        }
    }
    for &oid in &base {
        if candidates.len() >= limit {
            has_more = true;
            break;
        }
        if seen.insert(oid) {
            candidates.push(oid);
        }
    }

    // Children-before-parents, HEAD's line first.
    let order = topo_order_head_first(repo, &mut cache, &candidates, &head_set)?;

    let mut lanes = Lanes::default();
    let mut nodes: Vec<GraphNode> = Vec::new();
    let mut columns: HashMap<Oid, usize> = HashMap::with_capacity(order.len());
    let mut max_lane = 0usize;

    // A dirty working tree gets a synthetic "uncommitted changes" node pinned to
    // the very top of the graph (row 0), with a connector running down to HEAD.
    // We reserve HEAD's lane up front so no other commit can claim it and the
    // connector stays a clean single lane all the way down, even when commits
    // sit on top of HEAD. The node itself is inserted after layout.
    let wip_head = head_tip.filter(|_| include_uncommitted);
    if let Some(head_oid) = wip_head {
        let column = lanes.alloc();
        lanes.set(column, Some(head_oid));
    }

    for &oid in &order {
        let commit = repo.find_commit(oid)?;
        let parents = cache.get(repo, oid)?.parents.clone();

        // --- column for this commit -------------------------------------
        let incoming = lanes.heading_to(oid);
        let column = match incoming.first() {
            Some(&first) => first,
            None => lanes.alloc(),
        };

        // Free every extra lane that converged on this commit.
        for &lane in incoming.iter().skip(1) {
            lanes.set(lane, None);
        }

        // --- route parents ----------------------------------------------
        let mut links: Vec<ParentLink> = Vec::new();
        if let Some((first_parent, rest)) = parents.split_first() {
            // First parent keeps this commit's lane.
            lanes.set(column, Some(*first_parent));
            links.push(ParentLink {
                oid: first_parent.to_string(),
                from_col: column,
                to_col: column, // fixed up later
                color: column,
            });

            for parent in rest {
                // Reuse a lane already heading to this parent, else take a free one.
                let lane = match lanes.first_heading_to(*parent) {
                    Some(lane) => lane,
                    None => {
                        let lane = lanes.alloc();
                        lanes.set(lane, Some(*parent));
                        lane
                    }
                };
                links.push(ParentLink {
                    oid: parent.to_string(),
                    from_col: column,
                    to_col: lane,
                    color: lane,
                });
            }
        } else {
            // Root commit: nothing continues in this lane.
            lanes.set(column, None);
        }

        max_lane = max_lane.max(lanes.len().saturating_sub(1)).max(column);

        columns.insert(oid, column);
        let summary = commit.summary().ok().flatten().unwrap_or("").to_string();
        let author = commit.author();
        nodes.push(GraphNode {
            oid: oid.to_string(),
            summary,
            author_name: author.name().unwrap_or("").to_string(),
            author_email: author.email().unwrap_or("").to_string(),
            time: author.when().seconds(),
            column,
            row: nodes.len(),
            parents: links,
            refs: decorations
                .get(&oid)
                .map(|labels| {
                    labels.iter().filter(|l| filter.shows_label(l, head_ref)).cloned().collect()
                })
                .unwrap_or_default(),
            is_merge: parents.len() > 1,
            is_wip: false,
        });
    }

    // Second pass: point each edge at its parent's real column when loaded.
    for (node, &oid) in nodes.iter_mut().zip(&order) {
        let parents = cache.get(repo, oid)?.parents.iter();
        for (link, parent) in node.parents.iter_mut().zip(parents) {
            if let Some(&col) = columns.get(parent) {
                link.to_col = col;
            }
        }
    }

    // Insert the uncommitted-changes node at the very top (row 0), on HEAD's
    // (reserved) lane so its connector runs straight down to HEAD. Then renumber
    // rows so `row == index` (the canvas maps clicks back through that).
    if let Some(head_oid) = wip_head {
        let head_hex = head_oid.to_string();
        let col = columns.get(&head_oid).copied().unwrap_or(0);
        nodes.insert(
            0,
            GraphNode {
                oid: String::new(),
                summary: String::new(),
                author_name: String::new(),
                author_email: String::new(),
                time: 0,
                column: col,
                row: 0,
                parents: vec![ParentLink {
                    oid: head_hex,
                    from_col: col,
                    to_col: col,
                    color: col,
                }],
                refs: Vec::new(),
                is_merge: false,
                is_wip: true,
            },
        );
        for (i, n) in nodes.iter_mut().enumerate() {
            n.row = i;
        }
    }

    Ok(CommitGraph {
        nodes,
        lane_count: max_lane + 1,
        has_more,
    })
}

/// The lanes and, for each oid, the lanes heading toward it: no scan of every lane per commit.
#[derive(Default)]
struct Lanes {
    /// `slots[i]` = the oid lane i is currently heading toward, or None if free.
    slots: Vec<Option<Oid>>,
    heading: HashMap<Oid, Vec<usize>>,
}

impl Lanes {
    fn len(&self) -> usize {
        self.slots.len()
    }

    /// Leftmost free lane, or a newly appended one.
    fn alloc(&mut self) -> usize {
        match self.slots.iter().position(Option::is_none) {
            Some(i) => i,
            None => {
                self.slots.push(None);
                self.slots.len() - 1
            }
        }
    }

    fn set(&mut self, lane: usize, target: Option<Oid>) {
        if let Some(old) = self.slots[lane].take()
            && let Some(lanes) = self.heading.get_mut(&old)
        {
            lanes.retain(|&l| l != lane);
            if lanes.is_empty() {
                self.heading.remove(&old);
            }
        }
        if let Some(oid) = target {
            self.heading.entry(oid).or_default().push(lane);
        }
        self.slots[lane] = target;
    }

    /// The lanes heading toward `oid`, leftmost first.
    fn heading_to(&self, oid: Oid) -> Vec<usize> {
        let mut lanes = self.heading.get(&oid).cloned().unwrap_or_default();
        lanes.sort_unstable();
        lanes
    }

    fn first_heading_to(&self, oid: Oid) -> Option<usize> {
        self.heading.get(&oid)?.iter().min().copied()
    }
}

/// Committer time and parents of each commit read so far: the walks, the topo sort and the
/// edge fixup share them instead of re-reading every commit from the odb.
#[derive(Default)]
struct CommitCache(HashMap<Oid, CommitMeta>);

struct CommitMeta {
    time: i64,
    parents: Vec<Oid>,
}

impl CommitCache {
    fn get(&mut self, repo: &Repository, oid: Oid) -> Result<&CommitMeta> {
        use std::collections::hash_map::Entry;
        Ok(match self.0.entry(oid) {
            Entry::Occupied(e) => e.into_mut(),
            Entry::Vacant(e) => {
                let commit = repo.find_commit(oid)?;
                e.insert(CommitMeta { time: commit.time().seconds(), parents: commit.parent_ids().collect() })
            }
        })
    }
}

/// Up to `limit` commits reachable from `tips`, newest (committer time)
/// first, and whether more remain. Incremental: a max-heap of the frontier,
/// seeded with the tips — pop the newest, push its unseen parents — so it
/// reads about `limit` commits plus the frontier, never the whole history.
/// Ties in time go to the larger oid, so the order is deterministic.
fn newest_first(
    repo: &Repository,
    cache: &mut CommitCache,
    tips: &[Oid],
    limit: usize,
) -> Result<(Vec<Oid>, bool)> {
    use std::collections::BinaryHeap;

    let mut heap: BinaryHeap<(i64, Oid)> = BinaryHeap::new();
    let mut seen: HashSet<Oid> = HashSet::new();
    for &tip in tips {
        if seen.insert(tip) {
            heap.push((cache.get(repo, tip)?.time, tip));
        }
    }
    let mut out = Vec::new();
    while let Some((_, oid)) = heap.pop() {
        if out.len() >= limit {
            return Ok((out, true));
        }
        out.push(oid);
        let parents = cache.get(repo, oid)?.parents.clone();
        for parent in parents {
            if seen.insert(parent) {
                heap.push((cache.get(repo, parent)?.time, parent));
            }
        }
    }
    Ok((out, false))
}

/// Order `candidates` so every commit precedes its parents (children first),
/// while emitting HEAD's reachable line before unrelated branches. Topology
/// always wins: a commit is never placed above one of its own children, so a
/// branch strictly ahead of HEAD still renders above it.
fn topo_order_head_first(
    repo: &Repository,
    cache: &mut CommitCache,
    candidates: &[Oid],
    head_set: &HashSet<Oid>,
) -> Result<Vec<Oid>> {
    use std::collections::BinaryHeap;

    let cand_set: HashSet<Oid> = candidates.iter().copied().collect();
    let mut parents_in: HashMap<Oid, Vec<Oid>> = HashMap::new();
    let mut time: HashMap<Oid, i64> = HashMap::new();
    // `child_count[c]` = loaded children still waiting to be emitted before `c`.
    let mut child_count: HashMap<Oid, usize> = candidates.iter().map(|&o| (o, 0)).collect();
    for &oid in candidates {
        let meta = cache.get(repo, oid)?;
        time.insert(oid, meta.time);
        let ps: Vec<Oid> = meta.parents.iter().copied().filter(|p| cand_set.contains(p)).collect();
        for &p in &ps {
            *child_count.get_mut(&p).unwrap() += 1;
        }
        parents_in.insert(oid, ps);
    }

    // Max-heap keyed (in_head, time, oid): HEAD's line wins, then newest-first.
    struct Cand {
        in_head: bool,
        time: i64,
        oid: Oid,
    }
    impl PartialEq for Cand {
        fn eq(&self, other: &Self) -> bool {
            self.cmp(other) == std::cmp::Ordering::Equal
        }
    }
    impl Eq for Cand {}
    impl Ord for Cand {
        fn cmp(&self, other: &Self) -> std::cmp::Ordering {
            self.in_head
                .cmp(&other.in_head)
                .then_with(|| self.time.cmp(&other.time))
                .then_with(|| self.oid.as_bytes().cmp(other.oid.as_bytes()))
        }
    }
    impl PartialOrd for Cand {
        fn partial_cmp(&self, other: &Self) -> Option<std::cmp::Ordering> {
            Some(self.cmp(other))
        }
    }

    let mk = |oid: Oid| Cand {
        in_head: head_set.contains(&oid),
        time: time.get(&oid).copied().unwrap_or(0),
        oid,
    };

    // Seed with commits that have no loaded children (the visible tips).
    let mut heap: BinaryHeap<Cand> = candidates
        .iter()
        .filter(|&&o| child_count[&o] == 0)
        .map(|&o| mk(o))
        .collect();

    let mut order = Vec::with_capacity(candidates.len());
    while let Some(c) = heap.pop() {
        order.push(c.oid);
        if let Some(ps) = parents_in.get(&c.oid) {
            for &p in ps {
                let cnt = child_count.get_mut(&p).unwrap();
                *cnt -= 1;
                if *cnt == 0 {
                    heap.push(mk(p));
                }
            }
        }
    }
    Ok(order)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::branch;
    use crate::git::testutil::TestRepo;

    fn empty_decos() -> HashMap<Oid, Vec<RefLabel>> {
        HashMap::new()
    }

    #[test]
    fn newest_first_interleaves_tips_by_date_and_stops_at_the_limit() {
        // master: m1 ← m2 ← m4 ; feature (from m1): f3 ← f5 — commits are a
        // second apart in creation order (TestRepo's clock).
        let t = TestRepo::new();
        let m1 = t.commit_file("a", "1", "m1");
        let m2 = t.commit_file("a", "2", "m2");
        t.repo.branch("feature", &t.repo.find_commit(m1).unwrap(), false).unwrap();
        branch::switch(&t.repo, "feature").unwrap();
        let f3 = t.commit_file("b", "3", "f3");
        branch::switch(&t.repo, "master").or_else(|_| branch::switch(&t.repo, "main")).unwrap();
        let m4 = t.commit_file("a", "4", "m4");
        branch::switch(&t.repo, "feature").unwrap();
        let f5 = t.commit_file("b", "5", "f5");

        let c = &mut CommitCache::default();
        let (all, more) = newest_first(&t.repo, c, &[m4, f5], 100).unwrap();
        assert_eq!(all, vec![f5, m4, f3, m2, m1], "newest first across both lines, each once");
        assert!(!more);

        let (page, more) = newest_first(&t.repo, c, &[m4, f5], 3).unwrap();
        assert_eq!(page, vec![f5, m4, f3]);
        assert!(more, "commits remain past the limit");

        // The same tip twice is walked once.
        let (dup, _) = newest_first(&t.repo, c, &[m4, m4], 100).unwrap();
        assert_eq!(dup, vec![m4, m2, m1]);
    }

    #[test]
    fn filter_hides_and_solos_branches() {
        let t = TestRepo::new();
        let base = t.commit_file("a", "1", "base");
        let main = t.repo.head().unwrap().name().unwrap().to_string();
        for name in ["one", "two"] {
            t.repo.branch(name, &t.repo.find_commit(base).unwrap(), false).unwrap();
            branch::switch(&t.repo, name).unwrap();
            t.commit_file(name, name, &format!("{name}-work"));
        }
        branch::switch(&t.repo, main.trim_start_matches("refs/heads/")).unwrap();
        t.commit_file("a", "2", "main-work");
        let decos = branch::decorations(&t.repo).unwrap();
        let summaries = |f: &RefFilter| -> Vec<String> {
            let g = build(&t.repo, &decos, 100, false, f).unwrap();
            let mut s: Vec<String> = g.nodes.iter().map(|n| n.summary.clone()).collect();
            s.sort();
            s
        };

        assert_eq!(summaries(&RefFilter::default()).len(), 4);

        let hidden = RefFilter { hidden: ["refs/heads/one".to_string()].into(), ..Default::default() };
        assert_eq!(summaries(&hidden), vec!["base", "main-work", "two-work"]);
        let g = build(&t.repo, &decos, 100, false, &hidden).unwrap();
        assert!(g.nodes.iter().all(|n| n.refs.iter().all(|r| r.name != "one")), "pill dropped");

        // Solo keeps the soloed branch and HEAD's line only.
        let solo = RefFilter { solo: ["refs/heads/two".to_string()].into(), ..Default::default() };
        assert_eq!(summaries(&solo), vec!["base", "main-work", "two-work"]);

        // The checked-out branch can't be hidden.
        let head_hidden = RefFilter { hidden: [main.clone()].into(), ..Default::default() };
        assert!(summaries(&head_hidden).contains(&"main-work".to_string()));
    }

    #[test]
    fn stash_and_other_refs_are_not_walked() {
        let mut t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        std::fs::write(t.path().join("a"), "dirty").unwrap();
        let sig = git2::Signature::now("T", "t@example.com").unwrap();
        t.repo.stash_save(&sig, "wip", None).unwrap();
        let g = build(&t.repo, &empty_decos(), 100, false, &RefFilter::default()).unwrap();
        assert_eq!(g.nodes.len(), 1, "only c1: {:?}", g.nodes.iter().map(|n| &n.summary).collect::<Vec<_>>());
    }

    #[test]
    fn linear_history_single_lane() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        t.commit_file("a", "2", "c2");
        t.commit_file("a", "3", "c3");
        let g = build(&t.repo, &empty_decos(), 100, false, &RefFilter::default()).unwrap();
        assert_eq!(g.nodes.len(), 3);
        assert!(g.nodes.iter().all(|n| n.column == 0), "all in lane 0");
        assert_eq!(g.lane_count, 1);
        // Newest first.
        assert_eq!(g.nodes[0].summary, "c3");
    }

    #[test]
    fn merge_uses_two_lanes_then_converges() {
        let t = TestRepo::new();
        // base
        let base = t.commit_file("a", "1", "base");
        // feature branch off base
        t.repo
            .branch("feature", &t.repo.find_commit(base).unwrap(), false)
            .unwrap();
        // advance main
        t.commit_file("a", "2", "main-work");
        let main_tip = t.repo.head().unwrap().target().unwrap();
        // commit on feature
        branch::switch(&t.repo, "feature").unwrap();
        let feat = t.commit_file("b", "x", "feature-work");
        // back to main and merge feature in
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();
        merge_no_ff(&t, main_tip, feat);

        let decos = branch::decorations(&t.repo).unwrap();
        let g = build(&t.repo, &decos, 100, false, &RefFilter::default()).unwrap();

        // The merge commit has two parents.
        let merge = g.nodes.iter().find(|n| n.is_merge).expect("a merge node");
        assert_eq!(merge.parents.len(), 2);
        // At least two lanes are in play.
        assert!(g.lane_count >= 2, "merge fans out to >=2 lanes");
        // Every edge's parent resolves to a loaded node.
        let oids: std::collections::HashSet<_> =
            g.nodes.iter().map(|n| n.oid.clone()).collect();
        for n in &g.nodes {
            for p in &n.parents {
                assert!(oids.contains(&p.oid), "parent {} present", p.oid);
            }
        }
    }

    #[test]
    fn uncommitted_node_connects_to_head_even_when_head_is_not_newest() {
        let t = TestRepo::new();
        let base = t.commit_file("a", "1", "base");
        // A feature branch gets a newer commit than HEAD will be on.
        t.repo
            .branch("feature", &t.repo.find_commit(base).unwrap(), false)
            .unwrap();
        branch::switch(&t.repo, "feature").unwrap();
        t.commit_file("b", "x", "feature-newer");
        // Check out the older branch, so HEAD is NOT the newest commit.
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();
        let head_oid = t
            .repo
            .head()
            .unwrap()
            .peel_to_commit()
            .unwrap()
            .id()
            .to_string();

        let g = build(&t.repo, &empty_decos(), 100, true, &RefFilter::default()).unwrap();

        let head_idx = g
            .nodes
            .iter()
            .position(|n| n.oid == head_oid)
            .expect("head node present");
        let wip = &g.nodes[0];
        let head_node = &g.nodes[head_idx];

        // The wip node is pinned to the top even though HEAD isn't the newest.
        assert!(wip.is_wip, "wip is the very first row");
        assert_eq!(wip.parents.len(), 1);
        assert_eq!(wip.parents[0].oid, head_oid, "wip parent is HEAD");
        assert_eq!(
            wip.parents[0].to_col, head_node.column,
            "connector lands on HEAD's actual column",
        );
        assert_eq!(wip.column, head_node.column, "wip shares HEAD's lane");
    }

    #[test]
    fn head_line_leads_even_when_another_branch_is_newer() {
        let t = TestRepo::new();
        let base = t.commit_file("a", "1", "base");
        // Advance the default branch by one commit; capture its tip.
        t.commit_file("a", "2", "main-1");
        let main_tip = t.repo.head().unwrap().target().unwrap();
        // A feature branch off `base` gets two *newer* commits.
        t.repo
            .branch("feature", &t.repo.find_commit(base).unwrap(), false)
            .unwrap();
        branch::switch(&t.repo, "feature").unwrap();
        t.commit_file("b", "x", "feat-1");
        t.commit_file("b", "y", "feat-2");
        // Check out the (older) default branch: HEAD is now behind feature in time.
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();

        let g = build(&t.repo, &empty_decos(), 100, false, &RefFilter::default()).unwrap();

        // Despite feature holding the newest commits, the current branch leads.
        assert_eq!(
            g.nodes[0].oid,
            main_tip.to_string(),
            "current branch tip is the top row",
        );
        // And feature's commits are still present, just below.
        assert!(g.nodes.iter().any(|n| n.summary == "feat-2"));
    }

    #[test]
    fn head_line_loaded_even_when_beyond_the_time_page() {
        // HEAD is one old commit; another branch has more recent commits than
        // the page can hold. The current branch must still be loaded.
        let t = TestRepo::new();
        let base = t.commit_file("a", "0", "base");
        let head_oid = base.to_string();
        t.repo
            .branch("feature", &t.repo.find_commit(base).unwrap(), false)
            .unwrap();
        branch::switch(&t.repo, "feature").unwrap();
        for i in 0..5 {
            t.commit_file("b", &i.to_string(), &format!("feat-{i}"));
        }
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();

        // Page of 2 would, by time alone, hold only the two newest feature commits.
        let g = build(&t.repo, &empty_decos(), 2, false, &RefFilter::default()).unwrap();
        assert!(
            g.nodes.iter().any(|n| n.oid == head_oid),
            "HEAD is loaded despite being older than the time page",
        );
        assert_eq!(g.nodes[0].oid, head_oid, "and it leads the graph");
    }

    #[test]
    fn wip_pinned_to_top_when_commits_are_on_top() {
        // HEAD is `B`; another branch builds `C`, `D` on top of it. The
        // uncommitted node must stay pinned to the very top of the graph, above
        // those descendants, with its connector running down to HEAD.
        let t = TestRepo::new();
        t.commit_file("a", "1", "A-base");
        let b = t.commit_file("a", "2", "B-head");
        let head_hex = b.to_string();
        t.repo
            .branch("feature", &t.repo.find_commit(b).unwrap(), false)
            .unwrap();
        branch::switch(&t.repo, "feature").unwrap();
        t.commit_file("c", "x", "C");
        t.commit_file("c", "y", "D");
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();

        let g = build(&t.repo, &empty_decos(), 100, true, &RefFilter::default()).unwrap();

        assert!(g.nodes[0].is_wip, "wip is the very first row");
        let head_idx = g
            .nodes
            .iter()
            .position(|n| n.oid == head_hex)
            .expect("head present");
        assert!(head_idx > 1, "descendant commits render between the wip and HEAD");
        let wip = &g.nodes[0];
        assert_eq!(wip.parents[0].oid, head_hex, "wip parent is HEAD");
        assert_eq!(
            wip.column, g.nodes[head_idx].column,
            "wip shares HEAD's lane so the connector is straight",
        );
    }

    #[test]
    fn no_uncommitted_node_when_clean() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        let g = build(&t.repo, &empty_decos(), 100, false, &RefFilter::default()).unwrap();
        assert!(!g.nodes.iter().any(|n| n.is_wip));
    }

    #[test]
    fn respects_limit_and_sets_has_more() {
        let t = TestRepo::new();
        for i in 0..5 {
            t.commit_file("a", &i.to_string(), &format!("c{i}"));
        }
        let g = build(&t.repo, &empty_decos(), 3, false, &RefFilter::default()).unwrap();
        assert_eq!(g.nodes.len(), 3);
        assert!(g.has_more);
    }

    // Helper: create a real no-fast-forward merge commit of `feat` into HEAD.
    fn merge_no_ff(t: &TestRepo, main_tip: Oid, feat: Oid) {
        let sig = git2::Signature::now("Test User", "test@example.com").unwrap();
        let main_commit = t.repo.find_commit(main_tip).unwrap();
        let feat_commit = t.repo.find_commit(feat).unwrap();
        let tree = main_commit.tree().unwrap();
        t.repo
            .commit(
                Some("HEAD"),
                &sig,
                &sig,
                "Merge feature",
                &tree,
                &[&main_commit, &feat_commit],
            )
            .unwrap();
    }
}

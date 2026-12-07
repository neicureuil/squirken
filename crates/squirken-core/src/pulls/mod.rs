//! Pull requests on a repository's forge, one submodule per provider, decoded into provider-agnostic types.

mod azure;
mod gitea;
mod github;

use serde::Deserialize;

use crate::forge::{ForgeAccount, ForgeKind, RepoSlug};
use crate::git::changes::MAX_PREVIEW_LINES;
use crate::git::diff::{DiffHunk, DiffLine, DiffLineKind};

/// Where a pull request stands.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PullState {
    Open,
    Draft,
    Merged,
    Closed,
}

impl PullState {
    pub fn is_open(self) -> bool {
        matches!(self, PullState::Open | PullState::Draft)
    }
}

/// Which pull requests a listing asks for.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PullFilter {
    /// Open and draft ones.
    Open,
    /// Merged and closed ones.
    Closed,
}

impl PullFilter {
    /// The `state` GitHub and Gitea list by.
    fn as_str(self) -> &'static str {
        match self {
            PullFilter::Open => "open",
            PullFilter::Closed => "closed",
        }
    }
}

/// Where a CI check, or all of a pull request's together, stands.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CheckState {
    Pending,
    Success,
    Failure,
    /// Skipped, cancelled or neutral: it counts for nothing.
    Skipped,
}

/// One CI check on a pull request's head (a GitHub Actions job, a commit status…).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullCheck {
    pub name: String,
    pub state: CheckState,
    pub description: String,
    /// Its page (the run's log, the CI's build).
    pub url: Option<String>,
}

/// What a review says.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ReviewVerdict {
    Approve,
    RequestChanges,
    Comment,
}

/// How a pull request is merged.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MergeMethod {
    Merge,
    Squash,
    Rebase,
}

impl MergeMethod {
    /// The name GitHub and Gitea merge by.
    fn as_str(self) -> &'static str {
        match self {
            MergeMethod::Merge => "merge",
            MergeMethod::Squash => "squash",
            MergeMethod::Rebase => "rebase",
        }
    }
}

/// A pull request as a listing shows it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullRequest {
    pub number: u64,
    pub title: String,
    pub author: String,
    pub state: PullState,
    /// The branch it merges (short name).
    pub source: String,
    /// The branch it merges into (short name).
    pub target: String,
    /// Its page on the forge.
    pub url: String,
    /// Last update (or creation, where the forge has no update time), Unix seconds.
    pub updated: i64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullCommit {
    pub oid: String,
    pub summary: String,
    pub author: String,
    pub time: i64,
}

/// A file the pull request changes, with its hunks when the forge gives them (none past `MAX_PREVIEW_LINES` lines).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullFile {
    pub path: String,
    pub additions: u32,
    pub deletions: u32,
    pub hunks: Vec<DiffHunk>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullReview {
    pub author: String,
    pub verdict: ReviewVerdict,
    pub body: String,
    pub time: i64,
}

/// A comment, on the conversation or (with `path`) on a line of a file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullComment {
    pub author: String,
    pub body: String,
    pub time: i64,
    pub path: Option<String>,
    pub line: Option<u32>,
}

/// Everything the detail of a pull request shows.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullDetail {
    pub pull: PullRequest,
    pub body: String,
    /// The source branch's tip on the forge.
    pub head: String,
    /// Whether it merges cleanly (`None`: the forge hasn't computed it yet).
    pub mergeable: Option<bool>,
    /// The CI checks on `head`.
    pub checks: Vec<PullCheck>,
    pub commits: Vec<PullCommit>,
    pub files: Vec<PullFile>,
    pub reviews: Vec<PullReview>,
    /// Oldest first.
    pub comments: Vec<PullComment>,
}

impl PullDetail {
    /// The checks' combined state (`None`: there are none that count).
    pub fn check_state(&self) -> Option<CheckState> {
        combine(self.checks.iter().map(|c| c.state))
    }
}

/// What a new pull request is made of.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NewPull {
    /// The source branch's name on the remote.
    pub source: String,
    pub target: String,
    pub title: String,
    pub body: String,
    pub draft: bool,
}

/// The repository's pull requests on its account's forge, the token to reach them.
#[derive(Debug, Clone)]
pub struct Target {
    pub account: ForgeAccount,
    pub token: String,
    pub slug: RepoSlug,
}

impl Target {
    /// The server URL a Gitea or Azure DevOps account needs.
    fn server(&self) -> Result<String, String> {
        self.account.url.clone().ok_or_else(|| match self.account.kind {
            ForgeKind::AzureDevOps => "This Azure DevOps account has no organization URL.".to_string(),
            _ => "This Gitea account has no server URL.".to_string(),
        })
    }
}

pub async fn list(target: Target, filter: PullFilter) -> Result<Vec<PullRequest>, String> {
    match target.account.kind {
        ForgeKind::GitHub => github::list(&target, filter).await,
        ForgeKind::Gitea => gitea::list(&target, filter).await,
        ForgeKind::AzureDevOps => azure::list(&target, filter).await,
    }
}

pub async fn detail(target: Target, number: u64) -> Result<PullDetail, String> {
    match target.account.kind {
        ForgeKind::GitHub => github::detail(&target, number).await,
        ForgeKind::Gitea => gitea::detail(&target, number).await,
        ForgeKind::AzureDevOps => azure::detail(&target, number).await,
    }
}

/// Open a pull request; returns its number.
pub async fn create(target: Target, new: NewPull) -> Result<u64, String> {
    match target.account.kind {
        ForgeKind::GitHub => github::create(&target, &new).await,
        ForgeKind::Gitea => gitea::create(&target, &new).await,
        ForgeKind::AzureDevOps => azure::create(&target, &new).await,
    }
}

/// Merge pull request `number`, whose source tip is `head`; `delete_branch` then deletes its source branch.
pub async fn merge(
    target: Target,
    pull: PullRequest,
    head: String,
    method: MergeMethod,
    delete_branch: bool,
) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub => github::merge(&target, &pull, &head, method, delete_branch).await,
        ForgeKind::Gitea => gitea::merge(&target, pull.number, method, delete_branch).await,
        ForgeKind::AzureDevOps => azure::merge(&target, pull.number, &head, method, delete_branch).await,
    }
}

/// Close pull request `number` without merging it.
pub async fn close(target: Target, number: u64) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub => github::close(&target, number).await,
        ForgeKind::Gitea => gitea::close(&target, number).await,
        ForgeKind::AzureDevOps => azure::close(&target, number).await,
    }
}

pub async fn review(target: Target, number: u64, verdict: ReviewVerdict, body: String) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub => github::review(&target, number, verdict, &body).await,
        ForgeKind::Gitea => gitea::review(&target, number, verdict, &body).await,
        ForgeKind::AzureDevOps => azure::review(&target, number, verdict, &body).await,
    }
}

/// Comment on the conversation of pull request `number`.
pub async fn comment(target: Target, number: u64, body: String) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub => github::comment(&target, number, &body).await,
        ForgeKind::Gitea => gitea::comment(&target, number, &body).await,
        ForgeKind::AzureDevOps => azure::comment(&target, number, &body).await,
    }
}

// --- shared helpers -------------------------------------------------------

/// An error answer's `{ "message": …, "errors": [{ "message": … }] }`.
#[derive(Deserialize)]
struct ErrorBody {
    #[serde(default)]
    message: String,
    #[serde(default)]
    errors: Vec<ErrorDetail>,
}

#[derive(Deserialize)]
struct ErrorDetail {
    #[serde(default)]
    message: String,
}

/// Send `request`; an error status becomes the server's message.
async fn send(request: reqwest::RequestBuilder) -> Result<reqwest::Response, String> {
    let resp = request.send().await.map_err(|e| e.to_string())?;
    let status = resp.status();
    if crate::forge::token_rejected(status) {
        return Err("the token was not accepted".into());
    }
    if status.is_success() {
        return Ok(resp);
    }
    let text = resp.text().await.unwrap_or_default();
    Err(match serde_json::from_str::<ErrorBody>(&text) {
        Ok(body) => {
            let details = body.errors.into_iter().map(|e| e.message).filter(|m| !m.is_empty());
            let message: Vec<String> = std::iter::once(body.message).filter(|m| !m.is_empty()).chain(details).collect();
            if message.is_empty() { format!("the server returned {status}") } else { message.join(" — ") }
        }
        Err(_) => format!("the server returned {status}"),
    })
}

/// One state out of several: any failure fails, else anything running is pending; skipped ones don't count.
fn combine(checks: impl IntoIterator<Item = CheckState>) -> Option<CheckState> {
    checks.into_iter().filter(|c| *c != CheckState::Skipped).fold(None, |acc, c| match (acc, c) {
        (Some(CheckState::Failure), _) | (_, CheckState::Failure) => Some(CheckState::Failure),
        (Some(CheckState::Pending), _) | (_, CheckState::Pending) => Some(CheckState::Pending),
        _ => Some(CheckState::Success),
    })
}

/// Send `request` and decode its JSON answer.
async fn json<T: serde::de::DeserializeOwned>(request: reqwest::RequestBuilder) -> Result<T, String> {
    send(request).await?.json().await.map_err(|e| format!("unexpected answer from the server: {e}"))
}

/// Seconds since the epoch of an RFC 3339 time (`…T12:00:00.123+02:00`); 0 when unreadable.
fn parse_time(s: &str) -> i64 {
    fn num(s: &str, range: std::ops::Range<usize>) -> Option<i64> {
        s.get(range)?.parse().ok()
    }
    let parsed = (|| {
        let (y, mo, d) = (num(s, 0..4)?, num(s, 5..7)?, num(s, 8..10)?);
        let (h, mi, se) = (num(s, 11..13)?, num(s, 14..16)?, num(s, 17..19)?);
        // Days from civil (Howard Hinnant's algorithm).
        let y = if mo <= 2 { y - 1 } else { y };
        let era = y.div_euclid(400);
        let yoe = y - era * 400;
        let doy = (153 * (mo + if mo > 2 { -3 } else { 9 }) + 2) / 5 + d - 1;
        let days = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468;
        let rest = s[19..].trim_start_matches(|c: char| c == '.' || c.is_ascii_digit());
        let offset = match rest.as_bytes().first() {
            Some(b'+' | b'-') => {
                let sign = if rest.starts_with('-') { -1 } else { 1 };
                sign * (num(rest, 1..3)? * 3600 + num(rest, 4..6)? * 60)
            }
            _ => 0,
        };
        Some(days * 86_400 + h * 3600 + mi * 60 + se - offset)
    })();
    parsed.unwrap_or(0)
}

/// A unified diff split per file into (path, hunks from the first `@@`), the shape of GitHub's `patch`.
fn split_diff(text: &str) -> Vec<(String, String)> {
    let mut files: Vec<(String, String)> = Vec::new();
    let mut in_hunks = false;
    for line in text.lines() {
        if let Some(header) = line.strip_prefix("diff --git ") {
            let path = header.rsplit_once(" b/").map_or(header, |(_, b)| b);
            files.push((path.to_string(), String::new()));
            in_hunks = false;
        } else if let Some((_, patch)) = files.last_mut() {
            in_hunks |= line.starts_with("@@");
            if in_hunks {
                patch.push_str(line);
                patch.push('\n');
            }
        }
    }
    files
}

/// A file's hunks from its patch text (from the first `@@`); none when longer than `MAX_PREVIEW_LINES`.
fn parse_patch(patch: &str) -> Vec<DiffHunk> {
    if patch.lines().count() > MAX_PREVIEW_LINES {
        return Vec::new();
    }
    let mut hunks: Vec<DiffHunk> = Vec::new();
    let (mut old, mut new) = (0u32, 0u32);
    for line in patch.lines() {
        if line.starts_with("@@") {
            // `@@ -old,count +new,count @@ context`
            let start = |sign: char| {
                line.split_whitespace()
                    .find_map(|w| w.strip_prefix(sign))
                    .and_then(|w| w.split(',').next()?.parse().ok())
                    .unwrap_or(1)
            };
            (old, new) = (start('-'), start('+'));
            hunks.push(DiffHunk { header: line.to_string(), lines: Vec::new() });
            continue;
        }
        let Some(hunk) = hunks.last_mut() else { continue };
        let (kind, content) = match line.split_at_checked(1) {
            Some(("+", rest)) => (DiffLineKind::Added, rest),
            Some(("-", rest)) => (DiffLineKind::Removed, rest),
            Some((" ", rest)) => (DiffLineKind::Context, rest),
            // `\ No newline at end of file`, or an empty context line some servers trim.
            Some(("\\", _)) => continue,
            _ => (DiffLineKind::Context, ""),
        };
        let (old_lineno, new_lineno) = match kind {
            DiffLineKind::Added => (None, Some(new)),
            DiffLineKind::Removed => (Some(old), None),
            DiffLineKind::Context => (Some(old), Some(new)),
        };
        old += u32::from(kind != DiffLineKind::Added);
        new += u32::from(kind != DiffLineKind::Removed);
        hunk.lines.push(DiffLine { kind, old_lineno, new_lineno, content: content.to_string() });
    }
    hunks
}

/// The first line of a commit message.
fn summary_of(message: &str) -> String {
    message.lines().next().unwrap_or_default().to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn checks_combine_into_the_worst_state() {
        use CheckState::*;
        assert_eq!(combine(vec![]), None);
        assert_eq!(combine(vec![Success, Skipped]), Some(Success));
        assert_eq!(combine(vec![Success, Pending]), Some(Pending));
        assert_eq!(combine(vec![Pending, Failure, Success]), Some(Failure));
        assert_eq!(combine(vec![Skipped]), None);
    }

    #[test]
    fn times_parse_with_fractions_and_offsets() {
        assert_eq!(parse_time("1970-01-01T00:00:00Z"), 0);
        assert_eq!(parse_time("2024-05-01T10:00:00Z"), 1_714_557_600);
        assert_eq!(parse_time("2024-05-01T12:00:00.1234567+02:00"), 1_714_557_600);
        assert_eq!(parse_time("2024-05-01T08:30:00-01:30"), 1_714_557_600);
        assert_eq!(parse_time("garbage"), 0);
    }

    #[test]
    fn a_patch_parses_into_numbered_hunks() {
        let hunks = parse_patch("@@ -3,3 +3,3 @@ fn main\n a\n-b\n+c\n\\ No newline at end of file\n@@ -10 +10,2 @@\n+d\n e\n");
        assert_eq!(hunks.len(), 2);
        assert_eq!(hunks[0].header, "@@ -3,3 +3,3 @@ fn main");
        let rows: Vec<(DiffLineKind, Option<u32>, Option<u32>, &str)> =
            hunks[0].lines.iter().map(|l| (l.kind, l.old_lineno, l.new_lineno, l.content.as_str())).collect();
        use DiffLineKind::*;
        assert_eq!(rows, [(Context, Some(3), Some(3), "a"), (Removed, Some(4), None, "b"), (Added, None, Some(4), "c")]);
        assert_eq!(hunks[1].lines[1].old_lineno, Some(10));
        assert_eq!(hunks[1].lines[1].new_lineno, Some(11));
    }

    #[test]
    fn a_diff_splits_into_per_file_hunks() {
        let diff = "diff --git a/src/a.rs b/src/a.rs\nindex 1..2 100644\n--- a/src/a.rs\n+++ b/src/a.rs\n\
                    @@ -1 +1 @@\n-old\n+new\ndiff --git a/b.txt b/b.txt\nnew file mode 100644\n";
        let files = split_diff(diff);
        assert_eq!(files.len(), 2);
        assert_eq!(files[0], ("src/a.rs".to_string(), "@@ -1 +1 @@\n-old\n+new\n".to_string()));
        assert_eq!(files[1], ("b.txt".to_string(), String::new()));
    }
}

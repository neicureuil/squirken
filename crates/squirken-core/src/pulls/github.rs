//! GitHub's pull requests over its REST API; Gitea's mirrors it, so the decoders here serve both.

use serde::Deserialize;
use serde_json::json;

use super::{
    CheckState, MergeMethod, NewPull, PullCheck, PullComment, PullCommit, PullDetail, PullFile, PullFilter,
    PullRequest, PullReview, PullState, ReviewVerdict, Target, parse_patch, parse_time, summary_of,
};

const API: &str = "https://api.github.com";

fn client(token: &str) -> Result<reqwest::Client, String> {
    use reqwest::header::{ACCEPT, AUTHORIZATION, HeaderMap, HeaderValue};
    let mut headers = HeaderMap::new();
    let mut auth = HeaderValue::from_str(&format!("Bearer {token}")).map_err(|e| e.to_string())?;
    auth.set_sensitive(true);
    headers.insert(AUTHORIZATION, auth);
    headers.insert(ACCEPT, HeaderValue::from_static("application/vnd.github+json"));
    headers.insert("X-GitHub-Api-Version", HeaderValue::from_static("2022-11-28"));
    crate::forge::http_client(headers)
}

/// `…/repos/{owner}/{name}` on `api`.
pub(super) fn repo_url(api: &str, target: &Target) -> String {
    format!("{api}/repos/{}/{}", target.slug.owner, target.slug.name)
}

// --- decoding (shared with Gitea) -----------------------------------------

#[derive(Deserialize)]
pub(super) struct User {
    #[serde(default)]
    login: String,
}

#[derive(Deserialize)]
pub(super) struct Branch {
    #[serde(rename = "ref", default)]
    name: String,
    #[serde(default)]
    pub(super) sha: String,
}

#[derive(Deserialize)]
pub(super) struct Pull {
    pub(super) number: u64,
    #[serde(default)]
    title: String,
    user: Option<User>,
    #[serde(default)]
    state: String,
    #[serde(default)]
    draft: bool,
    /// Gitea's flag; GitHub only sets `merged_at` in listings.
    #[serde(default)]
    merged: bool,
    merged_at: Option<String>,
    pub(super) head: Branch,
    base: Branch,
    #[serde(default)]
    html_url: String,
    #[serde(default)]
    updated_at: String,
    pub(super) body: Option<String>,
    pub(super) mergeable: Option<bool>,
}

/// Gitea marks drafts with a `WIP:` / `[WIP]` title prefix.
fn is_wip(title: &str) -> bool {
    let t = title.trim_start().to_ascii_uppercase();
    t.starts_with("WIP:") || t.starts_with("[WIP]")
}

pub(super) fn convert(p: &Pull) -> PullRequest {
    let state = match p.state.as_str() {
        _ if p.merged || p.merged_at.is_some() => PullState::Merged,
        "closed" => PullState::Closed,
        _ if p.draft || is_wip(&p.title) => PullState::Draft,
        _ => PullState::Open,
    };
    PullRequest {
        number: p.number,
        title: p.title.clone(),
        author: p.user.as_ref().map(|u| u.login.clone()).unwrap_or_default(),
        state,
        source: p.head.name.clone(),
        target: p.base.name.clone(),
        url: p.html_url.clone(),
        updated: parse_time(&p.updated_at),
    }
}

#[derive(Deserialize)]
pub(super) struct Commit {
    sha: String,
    commit: CommitData,
}

#[derive(Deserialize)]
struct CommitData {
    #[serde(default)]
    message: String,
    author: Option<Signature>,
}

#[derive(Deserialize)]
struct Signature {
    #[serde(default)]
    name: String,
    #[serde(default)]
    date: String,
}

pub(super) fn convert_commit(c: Commit) -> PullCommit {
    let (author, time) = c.commit.author.map(|a| (a.name, parse_time(&a.date))).unwrap_or_default();
    PullCommit { oid: c.sha, summary: summary_of(&c.commit.message), author, time }
}

#[derive(Deserialize)]
pub(super) struct Review {
    user: Option<User>,
    #[serde(default)]
    state: String,
    #[serde(default)]
    body: String,
    #[serde(default)]
    submitted_at: Option<String>,
}

/// A submitted review (pending, dismissed and requests left out), from GitHub's or Gitea's state names.
pub(super) fn convert_review(r: Review) -> Option<PullReview> {
    let verdict = match r.state.as_str() {
        "APPROVED" => ReviewVerdict::Approve,
        "CHANGES_REQUESTED" | "REQUEST_CHANGES" => ReviewVerdict::RequestChanges,
        "COMMENTED" | "COMMENT" if !r.body.trim().is_empty() => ReviewVerdict::Comment,
        _ => return None,
    };
    Some(PullReview {
        author: r.user.map(|u| u.login).unwrap_or_default(),
        verdict,
        body: r.body,
        time: r.submitted_at.as_deref().map(parse_time).unwrap_or(0),
    })
}

#[derive(Deserialize)]
pub(super) struct Comment {
    user: Option<User>,
    #[serde(default)]
    body: String,
    #[serde(default)]
    created_at: String,
    path: Option<String>,
    line: Option<u32>,
    original_line: Option<u32>,
}

pub(super) fn convert_comment(c: Comment) -> PullComment {
    PullComment {
        author: c.user.map(|u| u.login).unwrap_or_default(),
        body: c.body,
        time: parse_time(&c.created_at),
        path: c.path.filter(|p| !p.is_empty()),
        line: c.line.or(c.original_line).filter(|l| *l > 0),
    }
}

/// `…/commits/{sha}/status`: the latest status of each context.
#[derive(Deserialize)]
pub(super) struct CombinedStatus {
    #[serde(default)]
    statuses: Vec<CommitStatus>,
}

/// A commit status (Gitea names its state `status`).
#[derive(Deserialize)]
struct CommitStatus {
    #[serde(alias = "status", default)]
    state: String,
    #[serde(default)]
    context: String,
    description: Option<String>,
    target_url: Option<String>,
}

impl CombinedStatus {
    pub(super) fn checks(self) -> Vec<PullCheck> {
        self.statuses
            .into_iter()
            .map(|s| PullCheck {
                state: match s.state.as_str() {
                    "success" => CheckState::Success,
                    "failure" | "error" | "warning" => CheckState::Failure,
                    "pending" => CheckState::Pending,
                    _ => CheckState::Skipped,
                },
                name: s.context,
                description: s.description.unwrap_or_default(),
                url: s.target_url.filter(|u| !u.is_empty()),
            })
            .collect()
    }
}

#[derive(Deserialize)]
struct CheckRuns {
    #[serde(default)]
    check_runs: Vec<CheckRun>,
}

#[derive(Deserialize)]
struct CheckRun {
    #[serde(default)]
    name: String,
    #[serde(default)]
    status: String,
    conclusion: Option<String>,
    html_url: Option<String>,
    output: Option<CheckOutput>,
}

#[derive(Deserialize)]
struct CheckOutput {
    title: Option<String>,
}

impl CheckRun {
    fn check(self) -> PullCheck {
        let state = match (self.status.as_str(), self.conclusion.as_deref()) {
            ("completed", Some("failure" | "timed_out" | "action_required" | "startup_failure")) => CheckState::Failure,
            ("completed", Some("success")) => CheckState::Success,
            ("completed", _) => CheckState::Skipped,
            _ => CheckState::Pending,
        };
        PullCheck {
            name: self.name,
            state,
            description: self.output.and_then(|o| o.title).unwrap_or_default(),
            url: self.html_url,
        }
    }
}

/// A changed file; Gitea gives no `patch`.
#[derive(Deserialize)]
pub(super) struct File {
    pub(super) filename: String,
    #[serde(default)]
    pub(super) additions: u32,
    #[serde(default)]
    pub(super) deletions: u32,
    patch: Option<String>,
}

#[derive(Deserialize)]
struct Created {
    number: u64,
}

// --- calls ------------------------------------------------------------------

pub(super) async fn list(target: &Target, filter: PullFilter) -> Result<Vec<PullRequest>, String> {
    let request = client(&target.token)?.get(format!("{}/pulls", repo_url(API, target))).query(&[
        ("state", filter.as_str()),
        ("sort", "updated"),
        ("direction", "desc"),
        ("per_page", "50"),
    ]);
    let pulls: Vec<Pull> = super::json(request).await?;
    Ok(pulls.iter().map(convert).collect())
}

pub(super) async fn detail(target: &Target, number: u64) -> Result<PullDetail, String> {
    let client = client(&target.token)?;
    let base = repo_url(API, target);
    let get = |path: String| client.get(format!("{base}/{path}")).query(&[("per_page", "100")]);
    let pull: Pull = super::json(get(format!("pulls/{number}"))).await?;
    let head = pull.head.sha.clone();
    let (commits, files, reviews, comments, line_comments, status, runs) = futures::join!(
        super::json::<Vec<Commit>>(get(format!("pulls/{number}/commits"))),
        super::json::<Vec<File>>(get(format!("pulls/{number}/files"))),
        super::json::<Vec<Review>>(get(format!("pulls/{number}/reviews"))),
        super::json::<Vec<Comment>>(get(format!("issues/{number}/comments"))),
        super::json::<Vec<Comment>>(get(format!("pulls/{number}/comments"))),
        super::json::<CombinedStatus>(get(format!("commits/{head}/status"))),
        super::json::<CheckRuns>(get(format!("commits/{head}/check-runs"))),
    );
    // Checks are best-effort: a token without that scope still shows the rest.
    let statuses = status.map(CombinedStatus::checks).unwrap_or_default();
    let runs = runs.map(|r| r.check_runs).unwrap_or_default();
    let checks: Vec<PullCheck> = runs.into_iter().map(CheckRun::check).chain(statuses).collect();
    let mut comments: Vec<PullComment> = comments?.into_iter().chain(line_comments?).map(convert_comment).collect();
    comments.sort_by_key(|c| c.time);
    Ok(PullDetail {
        pull: convert(&pull),
        body: pull.body.unwrap_or_default(),
        head,
        mergeable: pull.mergeable,
        checks,
        commits: commits?.into_iter().map(convert_commit).collect(),
        files: files?
            .into_iter()
            .map(|f| PullFile {
                path: f.filename,
                additions: f.additions,
                deletions: f.deletions,
                hunks: f.patch.as_deref().map(parse_patch).unwrap_or_default(),
            })
            .collect(),
        reviews: reviews?.into_iter().filter_map(convert_review).collect(),
        comments,
    })
}

pub(super) async fn create(target: &Target, new: &NewPull) -> Result<u64, String> {
    let body = json!({ "title": new.title, "head": new.source, "base": new.target, "body": new.body, "draft": new.draft });
    let request = client(&target.token)?.post(format!("{}/pulls", repo_url(API, target))).json(&body);
    Ok(super::json::<Created>(request).await?.number)
}

pub(super) async fn merge(
    target: &Target,
    pull: &PullRequest,
    head: &str,
    method: MergeMethod,
    delete_branch: bool,
) -> Result<(), String> {
    let client = client(&target.token)?;
    let base = repo_url(API, target);
    let body = json!({ "merge_method": method.as_str(), "sha": head });
    super::send(client.put(format!("{base}/pulls/{}/merge", pull.number)).json(&body)).await?;
    if delete_branch {
        super::send(client.delete(format!("{base}/git/refs/heads/{}", pull.source))).await?;
    }
    Ok(())
}

pub(super) async fn close(target: &Target, number: u64) -> Result<(), String> {
    let request = client(&target.token)?
        .patch(format!("{}/pulls/{number}", repo_url(API, target)))
        .json(&json!({ "state": "closed" }));
    super::send(request).await.map(drop)
}

pub(super) async fn review(target: &Target, number: u64, verdict: ReviewVerdict, body: &str) -> Result<(), String> {
    let event = match verdict {
        ReviewVerdict::Approve => "APPROVE",
        ReviewVerdict::RequestChanges => "REQUEST_CHANGES",
        ReviewVerdict::Comment => "COMMENT",
    };
    let request = client(&target.token)?
        .post(format!("{}/pulls/{number}/reviews", repo_url(API, target)))
        .json(&json!({ "event": event, "body": body }));
    super::send(request).await.map(drop)
}

pub(super) async fn comment(target: &Target, number: u64, body: &str) -> Result<(), String> {
    let request = client(&target.token)?
        .post(format!("{}/issues/{number}/comments", repo_url(API, target)))
        .json(&json!({ "body": body }));
    super::send(request).await.map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pulls_decode_their_state() {
        let pulls: Vec<Pull> = serde_json::from_str(
            r#"[
                {"number":7,"title":"Add graph","user":{"login":"dana"},"state":"open","draft":false,
                 "head":{"ref":"feat/graph","sha":"abc"},"base":{"ref":"main","sha":"def"},
                 "html_url":"https://github.com/acme/app/pull/7","updated_at":"1970-01-01T00:01:00Z"},
                {"number":6,"title":"Spike","user":{"login":"fox"},"state":"open","draft":true,
                 "head":{"ref":"spike"},"base":{"ref":"main"}},
                {"number":5,"title":"Fix","state":"closed","merged_at":"2024-01-01T00:00:00Z",
                 "head":{"ref":"fix"},"base":{"ref":"main"}},
                {"number":4,"title":"Nope","state":"closed","head":{"ref":"nope"},"base":{"ref":"main"}},
                {"number":3,"title":"WIP: gitea draft","state":"open","merged":false,
                 "head":{"ref":"wip"},"base":{"ref":"main"}}
            ]"#,
        )
        .unwrap();
        let pulls: Vec<PullRequest> = pulls.iter().map(convert).collect();
        let states: Vec<PullState> = pulls.iter().map(|p| p.state).collect();
        use PullState::*;
        assert_eq!(states, [Open, Draft, Merged, Closed, Draft]);
        assert_eq!(pulls[0].author, "dana");
        assert_eq!(pulls[0].source, "feat/graph");
        assert_eq!(pulls[0].target, "main");
        assert_eq!(pulls[0].updated, 60);
    }

    #[test]
    fn reviews_keep_verdicts_and_comments_with_a_body() {
        let reviews: Vec<Review> = serde_json::from_str(
            r#"[
                {"user":{"login":"a"},"state":"APPROVED","body":""},
                {"user":{"login":"b"},"state":"CHANGES_REQUESTED","body":"Rename it"},
                {"user":{"login":"c"},"state":"REQUEST_CHANGES","body":"Gitea's name"},
                {"user":{"login":"d"},"state":"COMMENTED","body":""},
                {"user":{"login":"e"},"state":"PENDING","body":"draft"}
            ]"#,
        )
        .unwrap();
        let verdicts: Vec<(String, ReviewVerdict)> =
            reviews.into_iter().filter_map(convert_review).map(|r| (r.author, r.verdict)).collect();
        assert_eq!(
            verdicts,
            [
                ("a".into(), ReviewVerdict::Approve),
                ("b".into(), ReviewVerdict::RequestChanges),
                ("c".into(), ReviewVerdict::RequestChanges)
            ]
        );
    }

    #[test]
    fn checks_read_runs_and_statuses_and_combine() {
        use CheckState::*;
        let combine = super::super::combine;
        assert_eq!(combine(vec![]), None);
        assert_eq!(combine(vec![Success, Skipped]), Some(Success));
        assert_eq!(combine(vec![Success, Pending]), Some(Pending));
        assert_eq!(combine(vec![Pending, Failure, Success]), Some(Failure));
        assert_eq!(combine(vec![Skipped]), None);
        let runs: CheckRuns = serde_json::from_str(
            r#"{"check_runs":[{"name":"lint","status":"completed","conclusion":"skipped"},
                {"name":"test","status":"in_progress","conclusion":null,"html_url":"https://x/1","output":{"title":"Running"}}]}"#,
        )
        .unwrap();
        let runs: Vec<PullCheck> = runs.check_runs.into_iter().map(CheckRun::check).collect();
        assert_eq!(runs.iter().map(|c| c.state).collect::<Vec<_>>(), [Skipped, Pending]);
        assert_eq!((runs[1].name.as_str(), runs[1].description.as_str(), runs[1].url.as_deref()), ("test", "Running", Some("https://x/1")));
        // Gitea names a status' state `status`.
        let status: CombinedStatus = serde_json::from_str(
            r#"{"statuses":[{"status":"failure","context":"ci/build","description":"Failed","target_url":""}]}"#,
        )
        .unwrap();
        let checks = status.checks();
        assert_eq!((checks[0].name.as_str(), checks[0].state, checks[0].url.clone()), ("ci/build", Failure, None));
    }
}

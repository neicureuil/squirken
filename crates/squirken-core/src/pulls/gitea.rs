//! Gitea's pull requests (`/api/v1`). Its answers mirror GitHub's, so they
//! go through GitHub's decoders; file patches come from the pull's `.diff`.

use serde_json::json;

use super::github::{
    self, CombinedStatus, Comment, Commit, Pull, Review, convert, convert_comment, convert_commit, convert_review,
};
use super::{
    MergeMethod, NewPull, PullComment, PullDetail, PullFile, PullFilter, PullRequest, ReviewVerdict, Target,
    parse_patch, split_diff,
};
use crate::gitea::{api_base, client};

fn repo_url(target: &Target) -> Result<String, String> {
    Ok(github::repo_url(&api_base(&target.server()?), target))
}

#[derive(serde::Deserialize)]
struct File {
    filename: String,
    #[serde(default)]
    additions: u32,
    #[serde(default)]
    deletions: u32,
}

pub(super) async fn list(target: &Target, filter: PullFilter) -> Result<Vec<PullRequest>, String> {
    let state = match filter {
        PullFilter::Open => "open",
        PullFilter::Closed => "closed",
    };
    let request = client(&target.token)?
        .get(format!("{}/pulls", repo_url(target)?))
        .query(&[("state", state), ("sort", "recentupdate"), ("limit", "50")]);
    let pulls: Vec<Pull> = super::json(request).await?;
    Ok(pulls.iter().map(convert).collect())
}

pub(super) async fn detail(target: &Target, number: u64) -> Result<PullDetail, String> {
    let client = client(&target.token)?;
    let base = repo_url(target)?;
    let get = |path: String| client.get(format!("{base}/{path}")).query(&[("limit", "100")]);
    let pull: Pull = super::json(get(format!("pulls/{number}"))).await?;
    let head = pull.head_sha().to_string();
    let diff = async {
        let resp = super::send(client.get(format!("{base}/pulls/{number}.diff"))).await?;
        resp.text().await.map_err(|e| e.to_string())
    };
    let (commits, files, diff, reviews, comments, status) = futures::join!(
        super::json::<Vec<Commit>>(get(format!("pulls/{number}/commits"))),
        super::json::<Vec<File>>(get(format!("pulls/{number}/files"))),
        diff,
        super::json::<Vec<Review>>(get(format!("pulls/{number}/reviews"))),
        super::json::<Vec<Comment>>(get(format!("issues/{number}/comments"))),
        super::json::<CombinedStatus>(get(format!("commits/{head}/status"))),
    );
    // The patches are a bonus: without them the files still list.
    let patches = diff.map(|d| split_diff(&d)).unwrap_or_default();
    let patch_of = |path: &str| patches.iter().find(|(p, _)| p == path).map(|(_, patch)| patch.clone());
    let mut comments: Vec<PullComment> = comments?.into_iter().map(convert_comment).collect();
    comments.sort_by_key(|c| c.time);
    Ok(PullDetail {
        pull: convert(&pull),
        body: pull.body().to_string(),
        head,
        mergeable: pull.mergeable(),
        checks: status.ok().and_then(|s| s.check()),
        commits: commits?.into_iter().map(convert_commit).collect(),
        files: files?
            .into_iter()
            .map(|f| PullFile {
                hunks: patch_of(&f.filename).as_deref().map(parse_patch).unwrap_or_default(),
                path: f.filename,
                additions: f.additions,
                deletions: f.deletions,
            })
            .collect(),
        reviews: reviews?.into_iter().filter_map(convert_review).collect(),
        comments,
    })
}

pub(super) async fn create(target: &Target, new: &NewPull) -> Result<u64, String> {
    // Gitea has no draft flag on creation: a `WIP:` title prefix marks one.
    let title = if new.draft { format!("WIP: {}", new.title) } else { new.title.clone() };
    let body = json!({ "title": title, "head": new.source, "base": new.target, "body": new.body });
    let request = client(&target.token)?.post(format!("{}/pulls", repo_url(target)?)).json(&body);
    let created: Pull = super::json(request).await?;
    Ok(convert(&created).number)
}

pub(super) async fn merge(target: &Target, number: u64, method: MergeMethod, delete_branch: bool) -> Result<(), String> {
    let method = match method {
        MergeMethod::Merge => "merge",
        MergeMethod::Squash => "squash",
        MergeMethod::Rebase => "rebase",
    };
    let body = json!({ "Do": method, "delete_branch_after_merge": delete_branch });
    let request = client(&target.token)?.post(format!("{}/pulls/{number}/merge", repo_url(target)?)).json(&body);
    super::send(request).await.map(drop)
}

pub(super) async fn close(target: &Target, number: u64) -> Result<(), String> {
    let request = client(&target.token)?
        .patch(format!("{}/pulls/{number}", repo_url(target)?))
        .json(&json!({ "state": "closed" }));
    super::send(request).await.map(drop)
}

pub(super) async fn review(target: &Target, number: u64, verdict: ReviewVerdict, body: &str) -> Result<(), String> {
    let event = match verdict {
        ReviewVerdict::Approve => "APPROVED",
        ReviewVerdict::RequestChanges => "REQUEST_CHANGES",
        ReviewVerdict::Comment => "COMMENT",
    };
    let request = client(&target.token)?
        .post(format!("{}/pulls/{number}/reviews", repo_url(target)?))
        .json(&json!({ "event": event, "body": body }));
    super::send(request).await.map(drop)
}

pub(super) async fn comment(target: &Target, number: u64, body: &str) -> Result<(), String> {
    let request = client(&target.token)?
        .post(format!("{}/issues/{number}/comments", repo_url(target)?))
        .json(&json!({ "body": body }));
    super::send(request).await.map(drop)
}

//! Gitea's pull requests (`/api/v1`) through GitHub's decoders; file patches come from the pull's `.diff`.

use serde_json::json;

use super::github::{
    CombinedStatus, Comment, Commit, File, Pull, Review, all, convert, convert_comment, convert_commit, convert_review,
};
use super::{
    MergeMethod, NewPull, PullComment, PullDetail, PullFile, PullFilter, PullRequest, ReviewVerdict, Target,
    parse_patch, split_diff,
};
use crate::gitea::{api_base, client};

fn repo_url(target: &Target) -> Result<String, String> {
    Ok(crate::github::repo_url(&api_base(&target.server()?), target))
}

pub(super) async fn list(target: &Target, filter: PullFilter) -> Result<Vec<PullRequest>, String> {
    let request = client(&target.token)?
        .get(format!("{}/pulls", repo_url(target)?))
        .query(&[("state", filter.as_str()), ("sort", "recentupdate"), ("limit", "50")]);
    let pulls: Vec<Pull> = super::json(request).await?;
    Ok(pulls.iter().map(convert).collect())
}

pub(super) async fn detail(target: &Target, number: u64) -> Result<PullDetail, String> {
    let client = client(&target.token)?;
    let base = repo_url(target)?;
    let url = |path: String| format!("{base}/{path}");
    let get = |path: String| client.get(url(path));
    let pull: Pull = super::json(get(format!("pulls/{number}"))).await?;
    let head = pull.head.sha.clone();
    let diff = super::text(client.get(format!("{base}/pulls/{number}.diff")));
    let (commits, files, diff, reviews, comments, status) = futures::join!(
        all::<Commit>(&client, url(format!("pulls/{number}/commits")), true),
        all::<File>(&client, url(format!("pulls/{number}/files")), true),
        diff,
        all::<Review>(&client, url(format!("pulls/{number}/reviews")), true),
        all::<Comment>(&client, url(format!("issues/{number}/comments")), true),
        super::json::<CombinedStatus>(get(format!("commits/{head}/status"))),
    );
    // The patches are a bonus: without them the files still list.
    let patches = diff.map(|d| split_diff(&d)).unwrap_or_default();
    let patch_of = |path: &str| patches.iter().find(|(p, _)| p == path).map(|(_, patch)| patch.clone());
    let mut comments: Vec<PullComment> = comments?.into_iter().map(convert_comment).collect();
    comments.sort_by_key(|c| c.time);
    Ok(PullDetail {
        pull: convert(&pull),
        body: pull.body.clone().unwrap_or_default(),
        head,
        mergeable: pull.mergeable,
        checks: status.map(CombinedStatus::checks).unwrap_or_default(),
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
    Ok(created.number)
}

pub(super) async fn merge(target: &Target, number: u64, method: MergeMethod, delete_branch: bool) -> Result<(), String> {
    let body = json!({ "Do": method.as_str(), "delete_branch_after_merge": delete_branch });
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

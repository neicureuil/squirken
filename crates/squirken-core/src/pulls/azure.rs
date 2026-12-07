//! Azure DevOps pull requests: reviews are the reviewers' votes, comments the threads; files come without patches.

use serde::Deserialize;
use serde_json::json;

use super::{
    CheckState, MergeMethod, NewPull, PullCheck, PullComment, PullCommit, PullDetail, PullFile, PullFilter,
    PullRequest, PullReview, PullState, ReviewVerdict, Target, parse_time, summary_of,
};
use crate::azure::{API_VERSION, client, current_user_id, normalize_org};

/// The organization's URL and the repository's API base on it.
fn urls(target: &Target) -> Result<(String, String), String> {
    let org = normalize_org(&target.server()?);
    let api = format!("{org}/{}/_apis/git/repositories/{}", target.slug.owner, target.slug.name);
    Ok((org, api))
}

fn get(target: &Target, url: String) -> Result<reqwest::RequestBuilder, String> {
    Ok(with_auth(client()?.get(url), target))
}

fn with_auth(request: reqwest::RequestBuilder, target: &Target) -> reqwest::RequestBuilder {
    request.basic_auth("", Some(&target.token)).query(&[("api-version", API_VERSION)])
}

#[derive(Deserialize)]
struct List<T> {
    #[serde(default = "Vec::new")]
    value: Vec<T>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Pull {
    pull_request_id: u64,
    #[serde(default)]
    title: String,
    created_by: Option<Person>,
    #[serde(default)]
    status: String,
    #[serde(default)]
    is_draft: bool,
    #[serde(default)]
    source_ref_name: String,
    #[serde(default)]
    target_ref_name: String,
    #[serde(default)]
    creation_date: String,
    closed_date: Option<String>,
    description: Option<String>,
    merge_status: Option<String>,
    last_merge_source_commit: Option<CommitRef>,
    #[serde(default)]
    reviewers: Vec<Reviewer>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Person {
    #[serde(default)]
    display_name: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct CommitRef {
    commit_id: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Reviewer {
    #[serde(default)]
    display_name: String,
    #[serde(default)]
    vote: i32,
}

fn short_ref(name: &str) -> String {
    name.trim_start_matches("refs/heads/").to_string()
}

fn convert(p: &Pull, org: &str, target: &Target) -> PullRequest {
    let state = match p.status.as_str() {
        "completed" => PullState::Merged,
        "abandoned" => PullState::Closed,
        _ if p.is_draft => PullState::Draft,
        _ => PullState::Open,
    };
    PullRequest {
        number: p.pull_request_id,
        title: p.title.clone(),
        author: p.created_by.as_ref().map(|a| a.display_name.clone()).unwrap_or_default(),
        state,
        source: short_ref(&p.source_ref_name),
        target: short_ref(&p.target_ref_name),
        url: format!("{org}/{}/_git/{}/pullrequest/{}", target.slug.owner, target.slug.name, p.pull_request_id),
        updated: parse_time(p.closed_date.as_deref().unwrap_or(&p.creation_date)),
    }
}

/// The reviewers' votes: 10 approved (5 with suggestions), -5 waiting for the author, -10 rejected.
fn reviews_of(p: &Pull) -> Vec<PullReview> {
    let verdict = |vote: i32| match vote {
        v if v > 0 => Some(ReviewVerdict::Approve),
        v if v < 0 => Some(ReviewVerdict::RequestChanges),
        _ => None,
    };
    p.reviewers
        .iter()
        .filter_map(|r| {
            let verdict = verdict(r.vote)?;
            Some(PullReview { author: r.display_name.clone(), verdict, body: String::new(), time: 0 })
        })
        .collect()
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Commit {
    commit_id: String,
    #[serde(default)]
    comment: String,
    author: Option<Signature>,
}

#[derive(Deserialize)]
struct Signature {
    #[serde(default)]
    name: String,
    #[serde(default)]
    date: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Thread {
    thread_context: Option<ThreadContext>,
    #[serde(default)]
    comments: Vec<Comment>,
    #[serde(default)]
    is_deleted: bool,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ThreadContext {
    file_path: Option<String>,
    right_file_start: Option<Position>,
}

#[derive(Deserialize)]
struct Position {
    line: u32,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Comment {
    author: Option<Person>,
    #[serde(default)]
    content: String,
    #[serde(default)]
    published_date: String,
    #[serde(default)]
    comment_type: String,
    #[serde(default)]
    is_deleted: bool,
}

/// The people's comments of every thread (system messages left out), oldest first.
fn comments_of(threads: Vec<Thread>) -> Vec<PullComment> {
    let mut out: Vec<PullComment> = threads
        .into_iter()
        .filter(|t| !t.is_deleted)
        .flat_map(|t| {
            let path = t.thread_context.as_ref().and_then(|c| c.file_path.clone());
            let line = t.thread_context.as_ref().and_then(|c| c.right_file_start.as_ref()).map(|p| p.line);
            t.comments.into_iter().filter(|c| c.comment_type != "system" && !c.is_deleted).map(move |c| PullComment {
                author: c.author.map(|a| a.display_name).unwrap_or_default(),
                body: c.content,
                time: parse_time(&c.published_date),
                path: path.as_ref().map(|p| p.trim_start_matches('/').to_string()),
                line,
            })
        })
        .collect();
    out.sort_by_key(|c| c.time);
    out
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Status {
    #[serde(default)]
    state: String,
    context: Option<StatusContext>,
    description: Option<String>,
    target_url: Option<String>,
}

#[derive(Deserialize)]
struct StatusContext {
    #[serde(default)]
    name: String,
    #[serde(default)]
    genre: String,
}

/// The latest status of each context (`genre/name`).
fn checks_of(statuses: Vec<Status>) -> Vec<PullCheck> {
    let mut latest: Vec<PullCheck> = Vec::new();
    for s in statuses {
        let state = match s.state.as_str() {
            "succeeded" => CheckState::Success,
            "failed" | "error" => CheckState::Failure,
            "pending" => CheckState::Pending,
            "notApplicable" => CheckState::Skipped,
            _ => continue,
        };
        let name = s
            .context
            .map(|c| if c.genre.is_empty() { c.name } else { format!("{}/{}", c.genre, c.name) })
            .unwrap_or_default();
        latest.retain(|c| c.name != name);
        latest.push(PullCheck {
            name,
            state,
            description: s.description.unwrap_or_default(),
            url: s.target_url.filter(|u| !u.is_empty()),
        });
    }
    latest
}

#[derive(Deserialize)]
struct Iteration {
    id: u32,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Changes {
    #[serde(default)]
    change_entries: Vec<ChangeEntry>,
}

#[derive(Deserialize)]
struct ChangeEntry {
    item: Option<ChangeItem>,
}

#[derive(Deserialize)]
struct ChangeItem {
    path: Option<String>,
}

pub(super) async fn list(target: &Target, filter: PullFilter) -> Result<Vec<PullRequest>, String> {
    let (org, api) = urls(target)?;
    let status = match filter {
        PullFilter::Open => "active",
        PullFilter::Closed => "all",
    };
    let request = get(target, format!("{api}/pullrequests"))?.query(&[("searchCriteria.status", status), ("$top", "50")]);
    let pulls: List<Pull> = super::json(request).await?;
    let mut out: Vec<PullRequest> = pulls.value.iter().map(|p| convert(p, &org, target)).collect();
    if filter == PullFilter::Closed {
        out.retain(|p| !p.state.is_open());
    }
    out.sort_by_key(|p| std::cmp::Reverse(p.updated));
    Ok(out)
}

pub(super) async fn detail(target: &Target, number: u64) -> Result<PullDetail, String> {
    let (org, api) = urls(target)?;
    let base = format!("{api}/pullRequests/{number}");
    let pull: Pull = super::json(get(target, base.clone())?).await?;
    let (commits, threads, statuses, iterations) = futures::join!(
        super::json::<List<Commit>>(get(target, format!("{base}/commits"))?),
        super::json::<List<Thread>>(get(target, format!("{base}/threads"))?),
        super::json::<List<Status>>(get(target, format!("{base}/statuses"))?),
        super::json::<List<Iteration>>(get(target, format!("{base}/iterations"))?),
    );
    let files = match iterations?.value.last() {
        Some(last) => {
            let changes: Changes = super::json(get(target, format!("{base}/iterations/{}/changes", last.id))?).await?;
            changes
                .change_entries
                .into_iter()
                .filter_map(|c| c.item?.path)
                .map(|p| PullFile { path: p.trim_start_matches('/').to_string(), additions: 0, deletions: 0, hunks: Vec::new() })
                .collect()
        }
        None => Vec::new(),
    };
    Ok(PullDetail {
        pull: convert(&pull, &org, target),
        body: pull.description.clone().unwrap_or_default(),
        head: pull.last_merge_source_commit.as_ref().map(|c| c.commit_id.clone()).unwrap_or_default(),
        mergeable: match pull.merge_status.as_deref() {
            Some("succeeded") => Some(true),
            Some("conflicts" | "failure" | "rejectedByPolicy") => Some(false),
            _ => None,
        },
        checks: statuses.map(|s| checks_of(s.value)).unwrap_or_default(),
        commits: commits?
            .value
            .into_iter()
            .map(|c| {
                let (author, time) = c.author.map(|a| (a.name, parse_time(&a.date))).unwrap_or_default();
                PullCommit { oid: c.commit_id, summary: summary_of(&c.comment), author, time }
            })
            .collect(),
        files,
        reviews: reviews_of(&pull),
        comments: comments_of(threads?.value),
    })
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Created {
    pull_request_id: u64,
}

pub(super) async fn create(target: &Target, new: &NewPull) -> Result<u64, String> {
    let (_, api) = urls(target)?;
    let body = json!({
        "sourceRefName": format!("refs/heads/{}", new.source),
        "targetRefName": format!("refs/heads/{}", new.target),
        "title": new.title,
        "description": new.body,
        "isDraft": new.draft,
    });
    let request = with_auth(client()?.post(format!("{api}/pullrequests")), target).json(&body);
    Ok(super::json::<Created>(request).await?.pull_request_id)
}

/// Update pull request `number`'s fields.
async fn patch(target: &Target, number: u64, body: serde_json::Value) -> Result<(), String> {
    let (_, api) = urls(target)?;
    let request = with_auth(client()?.patch(format!("{api}/pullrequests/{number}")), target).json(&body);
    super::send(request).await.map(drop)
}

pub(super) async fn merge(
    target: &Target,
    number: u64,
    head: &str,
    method: MergeMethod,
    delete_branch: bool,
) -> Result<(), String> {
    let strategy = match method {
        MergeMethod::Merge => "noFastForward",
        MergeMethod::Squash => "squash",
        MergeMethod::Rebase => "rebase",
    };
    let body = json!({
        "status": "completed",
        "lastMergeSourceCommit": { "commitId": head },
        "completionOptions": { "mergeStrategy": strategy, "deleteSourceBranch": delete_branch },
    });
    patch(target, number, body).await
}

pub(super) async fn close(target: &Target, number: u64) -> Result<(), String> {
    patch(target, number, json!({ "status": "abandoned" })).await
}

pub(super) async fn review(target: &Target, number: u64, verdict: ReviewVerdict, body: &str) -> Result<(), String> {
    let vote = match verdict {
        ReviewVerdict::Approve => Some(10),
        ReviewVerdict::RequestChanges => Some(-5),
        ReviewVerdict::Comment => None,
    };
    if let Some(vote) = vote {
        let (org, api) = urls(target)?;
        let me = current_user_id(&org, &target.token).await?;
        let url = format!("{api}/pullRequests/{number}/reviewers/{me}");
        super::send(with_auth(client()?.put(url), target).json(&json!({ "vote": vote }))).await?;
    }
    if body.trim().is_empty() { Ok(()) } else { comment(target, number, body).await }
}

pub(super) async fn comment(target: &Target, number: u64, body: &str) -> Result<(), String> {
    let (_, api) = urls(target)?;
    let thread = json!({ "comments": [{ "parentCommentId": 0, "content": body, "commentType": 1 }], "status": 1 });
    let request = with_auth(client()?.post(format!("{api}/pullRequests/{number}/threads")), target).json(&thread);
    super::send(request).await.map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::forge::{ForgeAccount, ForgeKind, RepoSlug};

    fn target() -> Target {
        Target {
            account: ForgeAccount { kind: ForgeKind::AzureDevOps, url: Some("https://dev.azure.com/org".into()), login: "dana".into() },
            token: String::new(),
            slug: RepoSlug { owner: "Site".into(), name: "web".into() },
        }
    }

    #[test]
    fn pulls_decode_with_their_votes() {
        let list: List<Pull> = serde_json::from_str(
            r#"{"value":[
                {"pullRequestId":12,"title":"Add login","createdBy":{"displayName":"Dana"},"status":"active",
                 "isDraft":false,"sourceRefName":"refs/heads/feat/login","targetRefName":"refs/heads/main",
                 "creationDate":"1970-01-01T00:00:10Z",
                 "reviewers":[{"displayName":"Fox","vote":10},{"displayName":"Walter","vote":0},{"displayName":"Skinner","vote":-10}]},
                {"pullRequestId":11,"title":"Old","status":"completed","sourceRefName":"refs/heads/old",
                 "targetRefName":"refs/heads/main","creationDate":"1970-01-01T00:00:01Z","closedDate":"1970-01-01T00:00:05Z"}
            ]}"#,
        )
        .unwrap();
        let t = target();
        let pr = convert(&list.value[0], "https://dev.azure.com/org", &t);
        assert_eq!(pr.state, PullState::Open);
        assert_eq!((pr.source.as_str(), pr.target.as_str()), ("feat/login", "main"));
        assert_eq!(pr.url, "https://dev.azure.com/org/Site/_git/web/pullrequest/12");
        let votes: Vec<(String, ReviewVerdict)> = reviews_of(&list.value[0]).into_iter().map(|r| (r.author, r.verdict)).collect();
        assert_eq!(votes, [("Fox".into(), ReviewVerdict::Approve), ("Skinner".into(), ReviewVerdict::RequestChanges)]);
        let old = convert(&list.value[1], "https://dev.azure.com/org", &t);
        assert_eq!((old.state, old.updated), (PullState::Merged, 5));
    }

    #[test]
    fn threads_keep_people_and_statuses_keep_the_latest() {
        let threads: List<Thread> = serde_json::from_str(
            r#"{"value":[
                {"comments":[{"author":{"displayName":"Fox"},"content":"Looks good","publishedDate":"1970-01-01T00:00:02Z","commentType":"text"}]},
                {"comments":[{"author":{"displayName":"Bot"},"content":"Policy","publishedDate":"1970-01-01T00:00:01Z","commentType":"system"}]},
                {"threadContext":{"filePath":"/src/app.ts","rightFileStart":{"line":4,"offset":1}},
                 "comments":[{"author":{"displayName":"Dana"},"content":"Why?","publishedDate":"1970-01-01T00:00:01Z","commentType":"text"}]}
            ]}"#,
        )
        .unwrap();
        let comments = comments_of(threads.value);
        assert_eq!(comments.len(), 2);
        assert_eq!((comments[0].author.as_str(), comments[0].path.as_deref(), comments[0].line), ("Dana", Some("src/app.ts"), Some(4)));
        assert_eq!(comments[1].body, "Looks good");
        let statuses: List<Status> = serde_json::from_str(
            r#"{"value":[{"state":"failed","context":{"name":"build","genre":"ci"}},
                         {"state":"succeeded","context":{"name":"build","genre":"ci"}},
                         {"state":"pending","context":{"name":"lint","genre":"ci"}}]}"#,
        )
        .unwrap();
        let checks = checks_of(statuses.value);
        let states: Vec<(&str, CheckState)> = checks.iter().map(|c| (c.name.as_str(), c.state)).collect();
        assert_eq!(states, [("ci/build", CheckState::Success), ("ci/lint", CheckState::Pending)]);
    }
}

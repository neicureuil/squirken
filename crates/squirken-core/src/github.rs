//! GitHub discovery via `octocrab`. Async (run as controller effects); errors
//! collapse to `String` so they can ride inside a `Finished` message.

use std::time::Duration;

use octocrab::Octocrab;

use crate::forge::{RepoEntry, Target};

/// GitHub's REST API, read without octocrab by the pull requests and actions.
pub(crate) const API: &str = "https://api.github.com";

/// A REST client authenticated with `token` (Gitea answers the same routes with its own client).
pub(crate) fn rest_client(token: &str) -> Result<reqwest::Client, String> {
    use reqwest::header::{ACCEPT, AUTHORIZATION, HeaderMap, HeaderValue};
    let mut headers = HeaderMap::new();
    let mut auth = HeaderValue::from_str(&format!("Bearer {token}")).map_err(|e| e.to_string())?;
    auth.set_sensitive(true);
    headers.insert(AUTHORIZATION, auth);
    headers.insert(ACCEPT, HeaderValue::from_static("application/vnd.github+json"));
    headers.insert("X-GitHub-Api-Version", HeaderValue::from_static("2022-11-28"));
    crate::forge::http_client(headers)
}

/// `…/repos/{owner}/{name}` on `api` (GitHub's, or a Gitea's `/api/v1`).
pub(crate) fn repo_url(api: &str, target: &Target) -> String {
    format!("{api}/repos/{}/{}", target.slug.owner, target.slug.name)
}

fn client(token: &str) -> Result<Octocrab, String> {
    Octocrab::builder()
        .personal_token(token.to_string())
        .set_connect_timeout(Some(Duration::from_secs(15)))
        .set_read_timeout(Some(Duration::from_secs(30)))
        .set_write_timeout(Some(Duration::from_secs(30)))
        .build()
        .map_err(|e| e.to_string())
}

fn convert(r: octocrab::models::Repository) -> RepoEntry {
    RepoEntry {
        full_name: r.full_name.unwrap_or(r.name),
        description: r.description,
        private: r.private.unwrap_or(false),
        default_branch: r.default_branch.unwrap_or_else(|| "main".to_string()),
        ssh_url: r.ssh_url,
        clone_url: r.clone_url.map(|u| u.to_string()),
        stars: r.stargazers_count.unwrap_or(0),
    }
}

/// Verify a PAT and return the authenticated login.
pub async fn verify_token(token: String) -> Result<String, String> {
    let octo = client(&token)?;
    let user = octo.current().user().await.map_err(|e| e.to_string())?;
    Ok(user.login)
}

/// Pages of 100 read at most by `list_repos`.
const MAX_PAGES: usize = 10;

/// Every repository the authenticated user can access (own, collaborator,
/// organization), most-recently-updated first, up to `MAX_PAGES` pages.
pub async fn list_repos(token: String) -> Result<Vec<RepoEntry>, String> {
    let octo = client(&token)?;
    let mut page = octo
        .current()
        .list_repos_for_authenticated_user()
        .sort("updated")
        .per_page(100u8)
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let mut repos = page.take_items();
    for _ in 1..MAX_PAGES {
        let Some(mut next) = octo
            .get_page::<octocrab::models::Repository>(&page.next)
            .await
            .map_err(|e| e.to_string())?
        else {
            break;
        };
        repos.append(&mut next.take_items());
        page = next;
    }
    Ok(repos.into_iter().map(convert).collect())
}

/// Search public + accessible repositories matching `query`.
pub async fn search_repos(token: String, query: String) -> Result<Vec<RepoEntry>, String> {
    if query.trim().is_empty() {
        return Ok(Vec::new());
    }
    let octo = client(&token)?;
    let page = octo
        .search()
        .repositories(&query)
        .per_page(50u8)
        .send()
        .await
        .map_err(|e| e.to_string())?;
    Ok(page.items.into_iter().map(convert).collect())
}

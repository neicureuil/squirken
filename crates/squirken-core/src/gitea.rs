//! Gitea discovery via its REST API (`/api/v1`). Async (run as controller
//! effects); errors collapse to `String`. Unlike GitHub (octocrab), Gitea is
//! self-hosted, so every call takes the instance's base URL.

use std::time::Duration;

use serde::Deserialize;

use crate::forge::RepoEntry;

#[derive(Deserialize)]
struct GiteaUser {
    login: String,
}

#[derive(Deserialize)]
struct GiteaRepo {
    full_name: String,
    description: Option<String>,
    #[serde(default)]
    private: bool,
    #[serde(default)]
    default_branch: String,
    ssh_url: Option<String>,
    clone_url: Option<String>,
    #[serde(default)]
    stars_count: u32,
}

/// `/api/v1/repos/search` wraps its results in `{ "data": [...] }`.
#[derive(Deserialize)]
struct SearchResult {
    #[serde(default)]
    data: Vec<GiteaRepo>,
}

/// Normalize a user-entered server address, defaulting to HTTPS when no scheme
/// is given and dropping a trailing slash: `codeberg.org/` → `https://codeberg.org`.
pub fn normalize_base(base: &str) -> String {
    let trimmed = base.trim().trim_end_matches('/');
    if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        trimmed.to_string()
    } else {
        format!("https://{trimmed}")
    }
}

/// The instance's `…/api/v1` base. `https://codeberg.org/` → `https://codeberg.org/api/v1`.
fn api_base(base: &str) -> String {
    format!("{}/api/v1", normalize_base(base))
}

fn client(token: &str) -> Result<reqwest::Client, String> {
    use reqwest::header::{HeaderMap, HeaderValue, AUTHORIZATION, USER_AGENT};
    let mut headers = HeaderMap::new();
    let mut auth = HeaderValue::from_str(&format!("token {token}")).map_err(|e| e.to_string())?;
    auth.set_sensitive(true);
    headers.insert(AUTHORIZATION, auth);
    headers.insert(USER_AGENT, HeaderValue::from_static("Squirken"));
    reqwest::Client::builder()
        .default_headers(headers)
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(60))
        .build()
        .map_err(|e| e.to_string())
}

fn convert(r: GiteaRepo) -> RepoEntry {
    RepoEntry {
        full_name: r.full_name,
        description: r.description.filter(|d| !d.is_empty()),
        private: r.private,
        default_branch: if r.default_branch.is_empty() {
            "main".to_string()
        } else {
            r.default_branch
        },
        ssh_url: r.ssh_url.filter(|u| !u.is_empty()),
        clone_url: r.clone_url.filter(|u| !u.is_empty()),
        stars: r.stars_count,
    }
}

/// Verify a token against the instance and return the authenticated login.
pub async fn verify_token(base: String, token: String) -> Result<String, String> {
    let resp = client(&token)?
        .get(format!("{}/user", api_base(&base)))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    if !resp.status().is_success() {
        return Err(format!("Gitea returned {}", resp.status()));
    }
    let user: GiteaUser = resp.json().await.map_err(|e| e.to_string())?;
    Ok(user.login)
}

/// Repositories per page (Gitea's default server cap) and pages read at most by `list_repos`.
const PAGE_SIZE: usize = 50;
const MAX_PAGES: usize = 10;

/// List the authenticated user's repositories, up to `MAX_PAGES` pages.
pub async fn list_repos(base: String, token: String) -> Result<Vec<RepoEntry>, String> {
    let client = client(&token)?;
    let url = format!("{}/user/repos", api_base(&base));
    let mut out = Vec::new();
    for page in 1..=MAX_PAGES {
        let resp = client
            .get(&url)
            .query(&[("limit", PAGE_SIZE), ("page", page)])
            .send()
            .await
            .map_err(|e| e.to_string())?;
        if !resp.status().is_success() {
            return Err(format!("Gitea returned {}", resp.status()));
        }
        let repos: Vec<GiteaRepo> = resp.json().await.map_err(|e| e.to_string())?;
        let last = repos.len() < PAGE_SIZE;
        out.extend(repos.into_iter().map(convert));
        if last {
            break;
        }
    }
    Ok(out)
}

/// Search repositories on the instance matching `query`.
pub async fn search_repos(
    base: String,
    token: String,
    query: String,
) -> Result<Vec<RepoEntry>, String> {
    if query.trim().is_empty() {
        return Ok(Vec::new());
    }
    let resp = client(&token)?
        .get(format!("{}/repos/search", api_base(&base)))
        .query(&[("q", query.as_str()), ("limit", "50")])
        .send()
        .await
        .map_err(|e| e.to_string())?;
    if !resp.status().is_success() {
        return Err(format!("Gitea returned {}", resp.status()));
    }
    let result: SearchResult = resp.json().await.map_err(|e| e.to_string())?;
    Ok(result.data.into_iter().map(convert).collect())
}

#[cfg(test)]
mod tests {
    use super::api_base;

    #[test]
    fn api_base_normalizes_host() {
        assert_eq!(api_base("https://codeberg.org"), "https://codeberg.org/api/v1");
        assert_eq!(api_base("https://codeberg.org/"), "https://codeberg.org/api/v1");
        // Bare host defaults to HTTPS.
        assert_eq!(api_base("git.example.com"), "https://git.example.com/api/v1");
        // Explicit http is preserved (self-hosted on a LAN).
        assert_eq!(api_base("http://10.0.0.5:3000"), "http://10.0.0.5:3000/api/v1");
    }
}

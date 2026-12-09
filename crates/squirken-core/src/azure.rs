//! Azure DevOps discovery via its REST API. Async (run as controller
//! effects); errors collapse to `String`. Every call is scoped to an
//! organization (Azure DevOps Services: `https://dev.azure.com/{org}`) or a
//! collection (Azure DevOps Server: `https://host/tfs/{collection}`), and
//! authenticates with a personal access token sent as HTTP Basic auth with an
//! empty user name.

use serde::Deserialize;

use crate::forge::{RepoEntry, Target};

/// Old enough for Azure DevOps Server 2020; Services accepts it too.
pub(crate) const API_VERSION: &str = "6.0";

/// Normalize what the user typed into the organization's base URL: a bare
/// organization name means Azure DevOps Services, a host or URL is kept
/// (HTTPS by default), the trailing slash dropped.
/// `my-org` → `https://dev.azure.com/my-org`,
/// `dev.azure.com/my-org/` → `https://dev.azure.com/my-org`,
/// `https://tfs.example.com/tfs/Default` stays as is.
pub fn normalize_org(input: &str) -> String {
    let trimmed = input.trim().trim_end_matches('/');
    if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        trimmed.to_string()
    } else if trimmed.contains('.') || trimmed.contains('/') || trimmed.contains(':') {
        format!("https://{trimmed}")
    } else {
        format!("https://dev.azure.com/{trimmed}")
    }
}

/// The shared client, asking for JSON (the token goes per request, `with_auth`).
pub(crate) fn client() -> Result<crate::forge::Http, String> {
    use reqwest::header::{ACCEPT, HeaderMap, HeaderValue};
    let mut headers = HeaderMap::new();
    headers.insert(ACCEPT, HeaderValue::from_static("application/json"));
    crate::forge::http_client(headers)
}

/// `request` authenticated with `target`'s token, at `API_VERSION`.
pub(crate) fn with_auth(request: reqwest::RequestBuilder, target: &Target) -> reqwest::RequestBuilder {
    request.basic_auth("", Some(&target.token)).query(&[("api-version", API_VERSION)])
}

/// A GET of `url` authenticated with `target`'s token.
pub(crate) fn get(target: &Target, url: String) -> Result<reqwest::RequestBuilder, String> {
    Ok(with_auth(client()?.get(url), target))
}

/// The organization's URL and `target`'s repository API base on it.
pub(crate) fn repository_urls(target: &Target) -> Result<(String, String), String> {
    let org = normalize_org(&target.server()?);
    let api = format!("{org}/{}/_apis/git/repositories/{}", target.slug.owner, target.slug.name);
    Ok((org, api))
}

/// A listing's `{ "value": [...] }`.
#[derive(Deserialize)]
pub(crate) struct List<T> {
    #[serde(default = "Vec::new")]
    pub(crate) value: Vec<T>,
}

/// GET `url` with the token and decode its JSON.
async fn get_json<T: serde::de::DeserializeOwned>(url: &str, token: &str) -> Result<T, String> {
    let resp = client()?
        .get(url)
        .basic_auth("", Some(token))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let status = resp.status();
    if crate::forge::token_rejected(status) {
        return Err(crate::forge::TOKEN_REJECTED.into());
    }
    if !status.is_success() {
        return Err(format!("Azure DevOps returned {status}"));
    }
    let text = resp.text().await.map_err(|e| e.to_string())?;
    serde_json::from_str(&text).map_err(|_| "unexpected answer from the server (is the organization URL right?)".into())
}

#[derive(Deserialize)]
struct ConnectionData {
    #[serde(rename = "authenticatedUser")]
    authenticated_user: Identity,
}

#[derive(Deserialize)]
struct Identity {
    #[serde(default)]
    id: String,
    #[serde(rename = "providerDisplayName", default)]
    display_name: String,
    #[serde(default)]
    properties: IdentityProperties,
}

#[derive(Deserialize, Default)]
struct IdentityProperties {
    #[serde(rename = "Account")]
    account: Option<PropertyValue>,
}

#[derive(Deserialize)]
struct PropertyValue {
    #[serde(rename = "$value")]
    value: String,
}

/// The signed-in user's account name (an email or `DOMAIN\user`), else their display name.
fn login_of(data: ConnectionData) -> Result<String, String> {
    let user = data.authenticated_user;
    let login = user
        .properties
        .account
        .map(|a| a.value)
        .filter(|a| !a.trim().is_empty())
        .unwrap_or(user.display_name);
    // An anonymous connection (no valid token) has no name.
    if login.trim().is_empty() || login == "Anonymous" {
        return Err(crate::forge::TOKEN_REJECTED.into());
    }
    Ok(login)
}

/// Verify a token against the organization and return the signed-in login.
pub async fn verify_token(org: String, token: String) -> Result<String, String> {
    login_of(connection_data(&org, &token).await?)
}

async fn connection_data(org: &str, token: &str) -> Result<ConnectionData, String> {
    get_json(&format!("{}/_apis/connectionData", normalize_org(org)), token).await
}

/// The id of the token's user (what a pull request's reviewer is addressed by).
pub(crate) async fn current_user_id(org: &str, token: &str) -> Result<String, String> {
    let id = connection_data(org, token).await?.authenticated_user.id;
    if id.is_empty() { Err(crate::forge::TOKEN_REJECTED.into()) } else { Ok(id) }
}

#[derive(Deserialize)]
struct RepoList {
    #[serde(default)]
    value: Vec<AzureRepo>,
}

#[derive(Deserialize)]
struct AzureRepo {
    name: String,
    project: Project,
    #[serde(rename = "defaultBranch")]
    default_branch: Option<String>,
    #[serde(rename = "remoteUrl")]
    remote_url: Option<String>,
    #[serde(rename = "sshUrl")]
    ssh_url: Option<String>,
    #[serde(rename = "isDisabled", default)]
    disabled: bool,
}

#[derive(Deserialize)]
struct Project {
    name: String,
    #[serde(default)]
    description: Option<String>,
    /// `private` or `public`.
    #[serde(default)]
    visibility: Option<String>,
}

fn convert(r: AzureRepo) -> RepoEntry {
    RepoEntry {
        full_name: format!("{}/{}", r.project.name, r.name),
        description: r.project.description.filter(|d| !d.is_empty()),
        private: r.project.visibility.as_deref() != Some("public"),
        default_branch: r
            .default_branch
            .map(|b| b.trim_start_matches("refs/heads/").to_string())
            .filter(|b| !b.is_empty())
            .unwrap_or_else(|| "main".to_string()),
        ssh_url: r.ssh_url.filter(|u| !u.is_empty()),
        clone_url: r.remote_url.filter(|u| !u.is_empty()),
        stars: 0,
    }
}

/// The repositories of a `_apis/git/repositories` answer, disabled ones
/// left out, by project then name.
fn decode_repos(list: RepoList) -> Vec<RepoEntry> {
    let mut repos: Vec<RepoEntry> = list.value.into_iter().filter(|r| !r.disabled).map(convert).collect();
    repos.sort_by_key(|r| r.full_name.to_lowercase());
    repos
}

/// Every repository of every project of the organization the token can read.
pub async fn list_repos(org: String, token: String) -> Result<Vec<RepoEntry>, String> {
    let url = format!("{}/_apis/git/repositories?api-version={API_VERSION}", normalize_org(&org));
    Ok(decode_repos(get_json(&url, &token).await?))
}

/// The organization's repositories whose `project/name` contains `query`
/// (case-insensitive). Azure DevOps has no repository search, so this
/// filters the full list.
pub async fn search_repos(org: String, token: String, query: String) -> Result<Vec<RepoEntry>, String> {
    let needle = query.trim().to_lowercase();
    if needle.is_empty() {
        return Ok(Vec::new());
    }
    let repos = list_repos(org, token).await?;
    Ok(repos.into_iter().filter(|r| r.full_name.to_lowercase().contains(&needle)).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn org_names_and_urls_normalize() {
        assert_eq!(normalize_org("my-org"), "https://dev.azure.com/my-org");
        assert_eq!(normalize_org(" dev.azure.com/my-org/ "), "https://dev.azure.com/my-org");
        assert_eq!(normalize_org("https://dev.azure.com/my-org/"), "https://dev.azure.com/my-org");
        assert_eq!(normalize_org("https://tfs.example.com/tfs/Default"), "https://tfs.example.com/tfs/Default");
        assert_eq!(normalize_org("http://10.0.0.5:8080/tfs/Main"), "http://10.0.0.5:8080/tfs/Main");
    }

    #[test]
    fn the_login_is_the_account_else_the_display_name() {
        let with_account: ConnectionData = serde_json::from_str(
            r#"{"authenticatedUser":{"providerDisplayName":"Dana Scully",
                "properties":{"Account":{"$type":"System.String","$value":"dana@example.com"}}}}"#,
        )
        .unwrap();
        assert_eq!(login_of(with_account).unwrap(), "dana@example.com");
        let name_only: ConnectionData =
            serde_json::from_str(r#"{"authenticatedUser":{"providerDisplayName":"Dana Scully"}}"#).unwrap();
        assert_eq!(login_of(name_only).unwrap(), "Dana Scully");
        let anonymous: ConnectionData =
            serde_json::from_str(r#"{"authenticatedUser":{"providerDisplayName":"Anonymous","properties":{}}}"#)
                .unwrap();
        assert!(login_of(anonymous).is_err());
    }

    #[test]
    fn repositories_decode_by_project_without_disabled_ones() {
        let list: RepoList = serde_json::from_str(
            r#"{"count":3,"value":[
                {"name":"web","project":{"name":"Site","visibility":"public","description":"The site"},
                 "defaultBranch":"refs/heads/develop",
                 "remoteUrl":"https://my-org@dev.azure.com/my-org/Site/_git/web",
                 "sshUrl":"git@ssh.dev.azure.com:v3/my-org/Site/web"},
                {"name":"api","project":{"name":"Backend","visibility":"private"},
                 "remoteUrl":"https://my-org@dev.azure.com/my-org/Backend/_git/api"},
                {"name":"old","project":{"name":"Backend"},"isDisabled":true}
            ]}"#,
        )
        .unwrap();
        let repos = decode_repos(list);
        assert_eq!(repos.iter().map(|r| r.full_name.as_str()).collect::<Vec<_>>(), ["Backend/api", "Site/web"]);
        let (api, web) = (&repos[0], &repos[1]);
        assert!(api.private);
        assert_eq!(api.default_branch, "main");
        assert_eq!(api.ssh_url, None);
        assert!(!web.private);
        assert_eq!(web.default_branch, "develop");
        assert_eq!(web.description.as_deref(), Some("The site"));
        assert_eq!(web.preferred_clone_url().as_deref(), Some("git@ssh.dev.azure.com:v3/my-org/Site/web"));
    }
}

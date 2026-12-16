//! Provider-agnostic types shared by the hosting integrations (GitHub, Gitea,
//! Azure DevOps).
//! Each provider module decodes its own API into these so the UI can list and
//! clone repositories uniformly.

use std::sync::OnceLock;
use std::time::Duration;

use reqwest::header::{HeaderMap, HeaderValue};

use serde::{Deserialize, Serialize};

/// What a request whose token was refused fails with.
pub(crate) const TOKEN_REJECTED: &str = "the token was not accepted";

/// A rejected token: 401, or — Azure's way — a 203 with the sign-in page.
pub(crate) fn token_rejected(status: reqwest::StatusCode) -> bool {
    status == reqwest::StatusCode::UNAUTHORIZED || status == reqwest::StatusCode::NON_AUTHORITATIVE_INFORMATION
}

/// The process's one HTTP client (its connection pool shared by every forge), with Squirken's user agent and the usual timeouts.
fn shared_client() -> Result<reqwest::Client, String> {
    static CLIENT: OnceLock<Result<reqwest::Client, String>> = OnceLock::new();
    CLIENT
        .get_or_init(|| {
            reqwest::Client::builder()
                .user_agent("Squirken")
                .connect_timeout(Duration::from_secs(15))
                .timeout(Duration::from_secs(60))
                .build()
                .map_err(|e| e.to_string())
        })
        .clone()
}

/// The shared HTTP client, adding these headers (an account's authorization…) to each request.
#[derive(Clone)]
pub(crate) struct Http {
    client: reqwest::Client,
    headers: HeaderMap,
}

impl Http {
    pub(crate) fn request(&self, method: reqwest::Method, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.client.request(method, url).headers(self.headers.clone())
    }

    pub(crate) fn get(&self, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.request(reqwest::Method::GET, url)
    }

    pub(crate) fn post(&self, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.request(reqwest::Method::POST, url)
    }

    pub(crate) fn put(&self, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.request(reqwest::Method::PUT, url)
    }

    pub(crate) fn patch(&self, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.request(reqwest::Method::PATCH, url)
    }

    pub(crate) fn delete(&self, url: impl reqwest::IntoUrl) -> reqwest::RequestBuilder {
        self.request(reqwest::Method::DELETE, url)
    }
}

/// The shared HTTP client, sending these extra headers with each request.
pub(crate) fn http_client(headers: HeaderMap) -> Result<Http, String> {
    Ok(Http { client: shared_client()?, headers })
}

/// An `Authorization` header value, kept out of logs.
pub(crate) fn authorization(value: &str) -> Result<HeaderValue, String> {
    let mut auth = HeaderValue::from_str(value).map_err(|e| e.to_string())?;
    auth.set_sensitive(true);
    Ok(auth)
}

/// Pages read at most by `paged`.
const MAX_PAGES: usize = 10;

/// Every item of a paged listing, `page(n)` asking for page `n` (from 1) of `per_page` items, up to `MAX_PAGES` pages.
pub(crate) async fn paged<T: serde::de::DeserializeOwned>(
    per_page: usize,
    page: impl Fn(usize) -> reqwest::RequestBuilder,
) -> Result<Vec<T>, String> {
    let mut out = Vec::new();
    for n in 1..=MAX_PAGES {
        let items: Vec<T> = json(page(n)).await?;
        let last = items.len() < per_page;
        out.extend(items);
        if last {
            break;
        }
    }
    Ok(out)
}

/// Why a server address can't carry a token: plain `http://` to anything but this machine.
pub(crate) fn insecure_server(url: &str) -> Option<String> {
    let rest = url.strip_prefix("http://")?;
    let authority = rest.split('/').next().unwrap_or(rest);
    let host = authority.rsplit('@').next().unwrap_or(authority);
    let host = match host.strip_prefix('[') {
        Some(v6) => v6.split(']').next().unwrap_or(v6),
        None => strip_port(host),
    };
    let local = matches!(host.to_lowercase().as_str(), "localhost" | "127.0.0.1" | "::1");
    (!local).then(|| format!("Use an https:// address for {url}: the token would travel unencrypted."))
}

/// A repository on its account's forge, with the token to reach it.
#[derive(Debug, Clone)]
pub struct Target {
    pub account: ForgeAccount,
    pub token: String,
    pub slug: RepoSlug,
}

impl Target {
    /// The server URL a Gitea or Azure DevOps account needs.
    pub(crate) fn server(&self) -> Result<String, String> {
        self.account.url.clone().ok_or_else(|| match self.account.kind {
            ForgeKind::AzureDevOps => "This Azure DevOps account has no organization URL.".to_string(),
            _ => "This Gitea account has no server URL.".to_string(),
        })
    }
}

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
pub(crate) async fn send(request: reqwest::RequestBuilder) -> Result<reqwest::Response, String> {
    checked(request.send().await.map_err(|e| e.to_string())?).await
}

/// `resp`, or the server's message when its status is an error.
async fn checked(resp: reqwest::Response) -> Result<reqwest::Response, String> {
    let status = resp.status();
    if token_rejected(status) {
        return Err(TOKEN_REJECTED.into());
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

/// Send `request` and decode its JSON answer.
pub(crate) async fn json<T: serde::de::DeserializeOwned>(request: reqwest::RequestBuilder) -> Result<T, String> {
    decoded(send(request).await?).await
}

/// Like [`json`], `None` when the server has no such thing (404).
pub(crate) async fn json_if_found<T: serde::de::DeserializeOwned>(
    request: reqwest::RequestBuilder,
) -> Result<Option<T>, String> {
    let resp = request.send().await.map_err(|e| e.to_string())?;
    if resp.status() == reqwest::StatusCode::NOT_FOUND {
        return Ok(None);
    }
    decoded(checked(resp).await?).await.map(Some)
}

async fn decoded<T: serde::de::DeserializeOwned>(resp: reqwest::Response) -> Result<T, String> {
    resp.json().await.map_err(|e| format!("unexpected answer from the server: {e}"))
}

/// Send `request` and read its answer as text.
pub(crate) async fn text(request: reqwest::RequestBuilder) -> Result<String, String> {
    send(request).await?.text().await.map_err(|e| e.to_string())
}

/// Seconds since the epoch of an RFC 3339 time (`…T12:00:00.123+02:00`); 0 when unreadable.
pub(crate) fn parse_time(s: &str) -> i64 {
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

/// A repository surfaced from a hosting provider, trimmed to what the UI shows.
#[derive(Debug, Clone)]
pub struct RepoEntry {
    pub full_name: String,
    pub description: Option<String>,
    pub private: bool,
    pub default_branch: String,
    pub ssh_url: Option<String>,
    pub clone_url: Option<String>,
    pub stars: u32,
}

impl RepoEntry {
    /// Preferred URL to clone with — SSH if available, else HTTPS.
    pub fn preferred_clone_url(&self) -> Option<String> {
        self.ssh_url.clone().or_else(|| self.clone_url.clone())
    }
}

/// The kind of hosting provider an account lives on.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ForgeKind {
    /// github.com.
    GitHub,
    /// A Gitea, Forgejo or Codeberg instance (self-hosted, so it has a URL).
    Gitea,
    /// An Azure DevOps organization (Services) or collection (Server); its
    /// URL is the organization's.
    #[serde(rename = "azure")]
    AzureDevOps,
}

impl ForgeKind {
    pub fn label(self) -> &'static str {
        match self {
            ForgeKind::GitHub => "GitHub",
            ForgeKind::Gitea => "Gitea",
            ForgeKind::AzureDevOps => "Azure DevOps",
        }
    }
}

/// A connected hosting account. Its token lives in the keychain, keyed by
/// [`ForgeAccount::id`]. Several accounts may share a kind (two Gitea servers,
/// a personal and a work GitHub login…).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ForgeAccount {
    pub kind: ForgeKind,
    /// The instance's base URL (normalized by [`crate::gitea::normalize_base`]),
    /// or the Azure DevOps organization's (by [`crate::azure::normalize_org`]);
    /// `None` for GitHub.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub url: Option<String>,
    pub login: String,
}

impl ForgeAccount {
    /// Stable identity: `github:{login}` / `gitea:{host}:{login}` /
    /// `azure:{host/org}:{login}`. Used to address the account in commands
    /// and as its keychain key.
    pub fn id(&self) -> String {
        match self.kind {
            ForgeKind::GitHub => format!("github:{}", self.login),
            ForgeKind::Gitea => format!("gitea:{}:{}", self.host(), self.login),
            ForgeKind::AzureDevOps => format!("azure:{}:{}", self.host(), self.login),
        }
    }

    /// The server without the scheme — its host (and port), plus the
    /// organization's path for Azure DevOps (`dev.azure.com/my-org`);
    /// `github.com` for GitHub.
    pub fn host(&self) -> &str {
        match (self.kind, self.url.as_deref()) {
            (ForgeKind::Gitea | ForgeKind::AzureDevOps, Some(url)) => {
                url.trim_start_matches("https://").trim_start_matches("http://")
            }
            _ => "github.com",
        }
    }

    /// What a picker shows: `GitHub · login` / `host · login`.
    pub fn label(&self) -> String {
        match self.kind {
            ForgeKind::GitHub => format!("GitHub · {}", self.login),
            ForgeKind::Gitea | ForgeKind::AzureDevOps => format!("{} · {}", self.host(), self.login),
        }
    }
}

/// Where a repository lives on its forge: `owner/name` (Azure DevOps: `project/name` in the account's organization).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RepoSlug {
    pub owner: String,
    pub name: String,
}

/// A remote URL as (lowercase host, path segments): `git@github.com:a/b.git` → (`github.com`, [`a`, `b`]).
fn remote_location(url: &str) -> Option<(String, Vec<String>)> {
    let (authority, path) = match url.split_once("://") {
        Some((_, rest)) => rest.split_once('/').unwrap_or((rest, "")),
        None => url.split_once(':')?,
    };
    let host = strip_port(authority.rsplit('@').next().unwrap_or(authority)).to_lowercase();
    let path = path.trim_matches('/').trim_end_matches(".git");
    let segments: Vec<String> = path.split('/').filter(|s| !s.is_empty()).map(str::to_string).collect();
    (!host.is_empty()).then_some((host, segments))
}

/// `host:port` → `host`.
fn strip_port(authority: &str) -> &str {
    authority.split(':').next().unwrap_or(authority)
}

/// An account's server as `host/path` without scheme or port, lowercase.
fn account_location(account: &ForgeAccount) -> String {
    let host = account.host();
    let (authority, path) = host.split_once('/').unwrap_or((host, ""));
    let path = path.trim_matches('/');
    let base = strip_port(authority).to_lowercase();
    if path.is_empty() { base } else { format!("{base}/{}", path.to_lowercase()) }
}

/// The slug of a remote on `account`'s server, if it lives there.
fn slug_on(account: &ForgeAccount, host: &str, segments: &[String]) -> Option<RepoSlug> {
    let slug = |owner: &String, name: &String| Some(RepoSlug { owner: owner.clone(), name: name.clone() });
    match account.kind {
        ForgeKind::GitHub => match segments {
            [owner, name] if host == "github.com" => slug(owner, name),
            _ => None,
        },
        ForgeKind::Gitea => {
            let location = account_location(account);
            let (base, prefix) = location.split_once('/').unwrap_or((&location, ""));
            if host != base {
                return None;
            }
            // A server under a sub-path (`https://host/git`) carries it in HTTPS remotes only.
            let skip = if !prefix.is_empty() && segments.first().is_some_and(|s| s.eq_ignore_ascii_case(prefix)) { 1 } else { 0 };
            match &segments[skip..] {
                [owner, name] => slug(owner, name),
                _ => None,
            }
        }
        ForgeKind::AzureDevOps => {
            let (server, project, name) = azure_parts(host, segments)?;
            (server == account_location(account)).then_some(RepoSlug { owner: project, name })
        }
    }
}

/// An Azure DevOps remote (ssh `v3`, `_git`, `visualstudio.com`, TFS) as (organization `host/path`, project, repository).
fn azure_parts(host: &str, segments: &[String]) -> Option<(String, String, String)> {
    if host == "ssh.dev.azure.com" {
        return match segments {
            [v3, org, project, name] if v3 == "v3" => {
                Some((format!("dev.azure.com/{}", org.to_lowercase()), project.clone(), name.clone()))
            }
            _ => None,
        };
    }
    let git = segments.iter().position(|s| s == "_git")?;
    let (project, name) = (segments.get(git.checked_sub(1)?)?, segments.get(git + 1)?);
    let server = match host.strip_suffix(".visualstudio.com") {
        Some(org) => format!("dev.azure.com/{org}"),
        None => std::iter::once(host.to_string())
            .chain(segments[..git - 1].iter().map(|s| s.to_lowercase()))
            .collect::<Vec<_>>()
            .join("/"),
    };
    Some((server, project.clone(), name.clone()))
}

/// The first of `accounts` whose server hosts the remote at `url`, with the repository's slug there.
pub fn match_remote<'a>(accounts: &'a [ForgeAccount], url: &str) -> Option<(&'a ForgeAccount, RepoSlug)> {
    let (host, segments) = remote_location(url)?;
    accounts.iter().find_map(|a| slug_on(a, &host, &segments).map(|slug| (a, slug)))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn gitea(url: &str, login: &str) -> ForgeAccount {
        ForgeAccount {
            kind: ForgeKind::Gitea,
            url: Some(crate::gitea::normalize_base(url)),
            login: login.into(),
        }
    }

    #[test]
    fn plain_http_is_refused_but_for_this_machine() {
        assert!(insecure_server("https://git.example.com").is_none());
        assert!(insecure_server("http://git.example.com:3000").is_some());
        assert!(insecure_server("http://10.0.0.5:3000/tfs").is_some());
        assert!(insecure_server("http://localhost:3000").is_none());
        assert!(insecure_server("http://127.0.0.1/git").is_none());
        assert!(insecure_server("http://[::1]:3000").is_none());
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
    fn ids_tell_servers_apart_and_ignore_url_spelling() {
        assert_ne!(gitea("codeberg.org", "dana").id(), gitea("git.example.com", "dana").id());
        assert_eq!(gitea("https://codeberg.org/", "dana").id(), gitea("codeberg.org", "dana").id());
        assert_eq!(gitea("codeberg.org", "dana").label(), "codeberg.org · dana");
        let gh = ForgeAccount { kind: ForgeKind::GitHub, url: None, login: "dana".into() };
        assert_eq!(gh.id(), "github:dana");
        assert_eq!(gh.label(), "GitHub · dana");
    }

    #[test]
    fn azure_accounts_are_told_apart_by_organization() {
        let azure = |org: &str| ForgeAccount {
            kind: ForgeKind::AzureDevOps,
            url: Some(crate::azure::normalize_org(org)),
            login: "dana@example.com".into(),
        };
        assert_eq!(azure("my-org").id(), "azure:dev.azure.com/my-org:dana@example.com");
        assert_eq!(azure("https://dev.azure.com/my-org/").id(), azure("my-org").id());
        assert_ne!(azure("my-org").id(), azure("other-org").id());
        assert_eq!(azure("my-org").label(), "dev.azure.com/my-org · dana@example.com");
        // Saved as "azure" in settings.json.
        assert_eq!(serde_json::to_string(&ForgeKind::AzureDevOps).unwrap(), r#""azure""#);
    }

    #[test]
    fn remotes_match_the_account_of_their_server() {
        let gh = ForgeAccount { kind: ForgeKind::GitHub, url: None, login: "dana".into() };
        let tea = gitea("https://git.example.com:3000", "dana");
        let sub = gitea("https://example.org/git", "dana");
        let azure = ForgeAccount {
            kind: ForgeKind::AzureDevOps,
            url: Some(crate::azure::normalize_org("my-org")),
            login: "dana".into(),
        };
        let server = ForgeAccount {
            kind: ForgeKind::AzureDevOps,
            url: Some(crate::azure::normalize_org("https://tfs.example.com/tfs/Default")),
            login: "dana".into(),
        };
        let accounts = [gh, tea, sub, azure, server];
        let found = |url: &str| match_remote(&accounts, url).map(|(a, s)| (a.id(), s.owner, s.name));
        let hit = |id: &str, owner: &str, name: &str| Some((id.to_string(), owner.to_string(), name.to_string()));
        assert_eq!(found("git@github.com:acme/app.git"), hit("github:dana", "acme", "app"));
        assert_eq!(found("https://github.com/acme/app"), hit("github:dana", "acme", "app"));
        assert_eq!(found("ssh://git@git.example.com:2222/acme/app.git"), hit("gitea:git.example.com:3000:dana", "acme", "app"));
        assert_eq!(found("https://example.org/git/acme/app.git"), hit("gitea:example.org/git:dana", "acme", "app"));
        assert_eq!(
            found("git@ssh.dev.azure.com:v3/My-Org/Site/web"),
            hit("azure:dev.azure.com/my-org:dana", "Site", "web")
        );
        assert_eq!(
            found("https://my-org@dev.azure.com/my-org/Site/_git/web"),
            hit("azure:dev.azure.com/my-org:dana", "Site", "web")
        );
        assert_eq!(found("https://my-org.visualstudio.com/Site/_git/web"), hit("azure:dev.azure.com/my-org:dana", "Site", "web"));
        assert_eq!(
            found("https://tfs.example.com/tfs/Default/Site/_git/web"),
            hit("azure:tfs.example.com/tfs/Default:dana", "Site", "web")
        );
        assert_eq!(found("https://gitlab.com/acme/app.git"), None);
        assert_eq!(found("https://dev.azure.com/other-org/Site/_git/web"), None);
    }
}

//! Provider-agnostic types shared by the hosting integrations (GitHub, Gitea,
//! Azure DevOps).
//! Each provider module decodes its own API into these so the UI can list and
//! clone repositories uniformly.

use std::time::Duration;

use serde::{Deserialize, Serialize};

/// A rejected token: 401, or — Azure's way — a 203 with the sign-in page.
pub(crate) fn token_rejected(status: reqwest::StatusCode) -> bool {
    status == reqwest::StatusCode::UNAUTHORIZED || status == reqwest::StatusCode::NON_AUTHORITATIVE_INFORMATION
}

/// An HTTP client with Squirken's user agent, the usual timeouts and these extra headers.
pub(crate) fn http_client(mut headers: reqwest::header::HeaderMap) -> Result<reqwest::Client, String> {
    use reqwest::header::{HeaderValue, USER_AGENT};
    headers.insert(USER_AGENT, HeaderValue::from_static("Squirken"));
    reqwest::Client::builder()
        .default_headers(headers)
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(60))
        .build()
        .map_err(|e| e.to_string())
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

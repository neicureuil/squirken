//! Provider-agnostic types shared by the hosting integrations (GitHub, Gitea,
//! Azure DevOps).
//! Each provider module decodes its own API into these so the UI can list and
//! clone repositories uniformly.

use std::time::Duration;

use serde::{Deserialize, Serialize};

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
}

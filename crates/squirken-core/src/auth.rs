//! Secret storage in the OS keychain via `keyring`. Hosting tokens and any SSH
//! passphrase live here and never touch disk in plaintext, as do HTTPS git
//! credentials the user chose to remember.

use keyring::Entry;

use crate::forge::{ForgeAccount, ForgeKind};

const FORGE_TOKEN_SERVICE: &str = "fr.neicureuil.squirken.forge-token";
const PASSPHRASE_SERVICE: &str = "fr.neicureuil.squirken.ssh-passphrase";
const GIT_CREDENTIALS_SERVICE: &str = "fr.neicureuil.squirken.git-credentials";

/// Where tokens lived when there was one account per provider (keyed by login).
const LEGACY_GITHUB_SERVICE: &str = "dev.Squirken.github-token";
const LEGACY_GITEA_SERVICE: &str = "dev.Squirken.gitea-token";

fn entry(service: &str, user: &str) -> Result<Entry, String> {
    Entry::new(service, user).map_err(|e| e.to_string())
}

/// Store the access token of a hosting account (GitHub PAT, Gitea token,
/// Azure DevOps PAT).
pub fn store_forge_token(account: &ForgeAccount, token: &str) -> Result<(), String> {
    entry(FORGE_TOKEN_SERVICE, &account.id())?
        .set_password(token)
        .map_err(|e| e.to_string())
}

/// Fetch a hosting account's token, if any. A token saved before accounts
/// existed (one per provider, keyed by login) is moved under the account's key.
pub fn load_forge_token(account: &ForgeAccount) -> Option<String> {
    if let Ok(token) = entry(FORGE_TOKEN_SERVICE, &account.id()).ok()?.get_password() {
        return Some(token);
    }
    let legacy_service = match account.kind {
        ForgeKind::GitHub => LEGACY_GITHUB_SERVICE,
        ForgeKind::Gitea => LEGACY_GITEA_SERVICE,
        // Came after accounts: nothing to migrate.
        ForgeKind::AzureDevOps => return None,
    };
    let legacy = entry(legacy_service, &account.login).ok()?;
    let token = legacy.get_password().ok()?;
    if store_forge_token(account, &token).is_ok() {
        let _ = legacy.delete_credential();
    }
    Some(token)
}

/// Remove a hosting account's token.
pub fn delete_forge_token(account: &ForgeAccount) -> Result<(), String> {
    delete(FORGE_TOKEN_SERVICE, &account.id())
}

/// Store an SSH key passphrase keyed by the key's path.
pub fn store_passphrase(key_id: &str, passphrase: &str) -> Result<(), String> {
    entry(PASSPHRASE_SERVICE, key_id)?
        .set_password(passphrase)
        .map_err(|e| e.to_string())
}

/// Fetch a stored SSH key passphrase.
pub fn load_passphrase(key_id: &str) -> Option<String> {
    entry(PASSPHRASE_SERVICE, key_id).ok()?.get_password().ok()
}

/// Remove a stored SSH key passphrase (missing counts as removed).
pub fn delete_passphrase(key_id: &str) -> Result<(), String> {
    delete(PASSPHRASE_SERVICE, key_id)
}

/// Remove stored HTTPS git credentials for a host (missing counts as removed).
pub fn delete_git_credentials(host: &str) -> Result<(), String> {
    delete(GIT_CREDENTIALS_SERVICE, host)
}

fn delete(service: &str, user: &str) -> Result<(), String> {
    match entry(service, user)?.delete_credential() {
        Ok(()) | Err(keyring::Error::NoEntry) => Ok(()),
        Err(e) => Err(e.to_string()),
    }
}

/// Store HTTPS git credentials for a remote host.
pub fn store_git_credentials(host: &str, username: &str, password: &str) -> Result<(), String> {
    let secret = serde_json::to_string(&(username, password)).map_err(|e| e.to_string())?;
    entry(GIT_CREDENTIALS_SERVICE, host)?
        .set_password(&secret)
        .map_err(|e| e.to_string())
}

/// Fetch stored HTTPS git credentials `(username, password)` for a host.
pub fn load_git_credentials(host: &str) -> Option<(String, String)> {
    let secret = entry(GIT_CREDENTIALS_SERVICE, host).ok()?.get_password().ok()?;
    serde_json::from_str(&secret).ok()
}

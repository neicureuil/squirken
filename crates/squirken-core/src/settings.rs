//! Non-secret, JSON-persisted settings in the platform config dir. Secrets
//! (hosting tokens, SSH passphrase) never land here — they go to the keychain
//! via `crate::auth`.

use std::path::{Path, PathBuf};

use directories::ProjectDirs;
use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};

use crate::forge::{ForgeAccount, ForgeKind};
use crate::git::repo::Identity;

const MAX_RECENT: usize = 12;

/// A named group of repositories shown together in the workspace overview.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Workspace {
    pub name: String,
    #[serde(default, serialize_with = "utf8_paths")]
    pub repos: Vec<PathBuf>,
    /// Commit identity used for every repo of this workspace, taking
    /// precedence over git config (e.g. a work email for client repos).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub identity: Option<Identity>,
    /// What the rail draws for it instead of its first letter.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub icon: Option<WorkspaceIcon>,
    /// Background color of its rail tile (`0xRRGGBB`), instead of one picked from its name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub color: Option<u32>,
}

/// A workspace's icon: a symbol the front end maps to a pictogram, or an image in `Settings::icon_path`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WorkspaceIcon {
    Symbol(String),
    Image(String),
}

impl Workspace {
    pub fn new(name: impl Into<String>) -> Self {
        Workspace {
            name: name.into(),
            repos: Vec::new(),
            identity: None,
            icon: None,
            color: None,
        }
    }

    pub fn contains(&self, path: &Path) -> bool {
        self.repos.iter().any(|p| p == path)
    }

    /// Append `path` unless it's already listed. Returns whether it was added.
    pub fn add(&mut self, path: PathBuf) -> bool {
        if self.contains(&path) {
            return false;
        }
        self.repos.push(path);
        true
    }
}

/// Fetch behavior, shared by fetch, pull and their workspace-wide variants.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct FetchSettings {
    /// Drop remote-tracking branches deleted on the remote (`git fetch --prune`).
    pub prune: bool,
}

impl Default for FetchSettings {
    fn default() -> Self {
        Self { prune: true }
    }
}

impl FetchSettings {
    fn is_default(&self) -> bool {
        *self == Self::default()
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct Settings {
    #[serde(default, serialize_with = "utf8_paths")]
    pub recent_repos: Vec<PathBuf>,
    /// Overrides git config identity when set (mirrors what we write to config).
    #[serde(default)]
    pub author_name: String,
    #[serde(default)]
    pub author_email: String,
    /// Connected hosting accounts, in the order they were added (tokens live
    /// in the keychain, see `auth::load_forge_token`).
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub forge_accounts: Vec<ForgeAccount>,
    /// The single GitHub / Gitea connection of older files, read once and
    /// folded into `forge_accounts` by `migrate_forges`.
    #[serde(default, skip_serializing)]
    github_login: Option<String>,
    #[serde(default, skip_serializing)]
    gitea_url: Option<String>,
    #[serde(default, skip_serializing)]
    gitea_login: Option<String>,
    /// Workspaces, in rail order, and the index of the active one.
    #[serde(default)]
    pub workspaces: Vec<Workspace>,
    #[serde(default)]
    pub active_workspace: usize,
    /// Graph branch filter per canonical repository path; empty filters aren't stored.
    #[serde(default, serialize_with = "utf8_keys")]
    pub ref_filters: std::collections::BTreeMap<PathBuf, crate::git::graph::RefFilter>,
    /// How fetch / pull talk to remotes.
    #[serde(default, skip_serializing_if = "FetchSettings::is_default")]
    pub fetch: FetchSettings,
    /// Every other key: a front end's own visual preferences (theme, panel and
    /// column widths…), kept at the top level so the file reads the same as
    /// before the core/UI split. Accessed typed via `ui_prefs` / `set_ui_prefs`.
    #[serde(flatten)]
    pub ui: serde_json::Map<String, serde_json::Value>,
    /// Whether `save` writes the file: only settings that came from `load`
    /// do, so settings built in memory (tests) never touch the user's file.
    #[serde(skip)]
    persist: bool,
}

impl Settings {
    /// A front end's preferences, decoded from the extra top-level keys
    /// (missing or malformed keys fall back to `T`'s serde defaults).
    pub fn ui_prefs<T: DeserializeOwned + Default>(&self) -> T {
        serde_json::from_value(serde_json::Value::Object(self.ui.clone())).unwrap_or_default()
    }

    /// Merge a front end's preferences into the extra keys (others are kept,
    /// so two front ends can share the file). Doesn't save.
    pub fn set_ui_prefs<T: Serialize>(&mut self, prefs: &T) {
        if let Ok(serde_json::Value::Object(map)) = serde_json::to_value(prefs) {
            self.ui.extend(map);
        }
    }

    /// Path to the settings file, creating the parent dir as needed.
    /// `SQUIRKEN_CONFIG_DIR` replaces the platform config dir (demos and
    /// screenshot runs that must not touch the user's file).
    pub fn path() -> Option<PathBuf> {
        let dir = Self::dir()?;
        let _ = std::fs::create_dir_all(&dir);
        Some(dir.join("settings.json"))
    }

    /// The config dir, not created.
    fn dir() -> Option<PathBuf> {
        match std::env::var_os("SQUIRKEN_CONFIG_DIR") {
            Some(dir) if !dir.is_empty() => Some(PathBuf::from(dir)),
            _ => Some(ProjectDirs::from("fr", "neicureuil", "squirken")?.config_dir().to_path_buf()),
        }
    }

    fn icons_dir() -> Option<PathBuf> {
        Some(Self::dir()?.join("workspace-icons"))
    }

    /// Where the workspace image `id` (`WorkspaceIcon::Image`) is stored.
    pub fn icon_path(id: &str) -> Option<PathBuf> {
        Some(Self::icons_dir()?.join(id))
    }

    /// Store a workspace image under an id hashed from its content (a new image, a new path); in-memory settings write nothing.
    pub(crate) fn save_icon(&self, png: &[u8]) -> std::io::Result<String> {
        use std::hash::{Hash, Hasher};
        let mut hasher = std::collections::hash_map::DefaultHasher::new();
        png.hash(&mut hasher);
        let id = format!("{:016x}.png", hasher.finish());
        if self.persist {
            let dir = Self::icons_dir().ok_or_else(|| std::io::Error::other("no config directory"))?;
            std::fs::create_dir_all(&dir)?;
            write_atomic(&dir.join(&id), png)?;
        }
        Ok(id)
    }

    /// Delete the stored images no workspace uses anymore.
    pub(crate) fn prune_icons(&self) {
        if !self.persist {
            return;
        }
        let Some(entries) = Self::icons_dir().and_then(|dir| std::fs::read_dir(dir).ok()) else { return };
        let used: std::collections::HashSet<_> = self
            .workspaces
            .iter()
            .filter_map(|ws| match &ws.icon {
                Some(WorkspaceIcon::Image(id)) => Some(std::ffi::OsString::from(id)),
                _ => None,
            })
            .collect();
        for entry in entries.flatten() {
            if !used.contains(&entry.file_name()) {
                let _ = std::fs::remove_file(entry.path());
            }
        }
    }

    /// Load settings, falling back to defaults on any error (missing/corrupt).
    pub fn load() -> Self {
        let Some(path) = Self::path() else {
            return Self::default();
        };
        let (mut settings, persist) = Self::read(&path);
        settings.migrate_forges();
        settings.migrate_paths();
        settings.persist = persist;
        settings
    }

    /// Parse `path`, and whether saving over it is safe: a corrupt file is copied aside first
    /// (left alone, unsaved, if even that fails).
    fn read(path: &Path) -> (Self, bool) {
        let Ok(bytes) = std::fs::read(path) else {
            return (Self::default(), true);
        };
        match serde_json::from_slice(&bytes) {
            Ok(settings) => (settings, true),
            Err(_) => {
                let stamp = std::time::SystemTime::now()
                    .duration_since(std::time::UNIX_EPOCH)
                    .map_or(0, |d| d.as_secs());
                let backup = path.with_extension(format!("json.{stamp}.bak"));
                (Self::default(), std::fs::write(backup, &bytes).is_ok())
            }
        }
    }

    /// Drop the `\\?\` prefix earlier versions stored on Windows (see
    /// `git::canonical`), merging any path then listed twice.
    fn migrate_paths(&mut self) {
        let simplified = |p: &PathBuf| dunce::simplified(p).to_path_buf();
        let dedup = |paths: &mut Vec<PathBuf>| {
            let mut seen = std::collections::HashSet::new();
            *paths = paths.iter().map(simplified).filter(|p| seen.insert(p.clone())).collect();
        };
        dedup(&mut self.recent_repos);
        for ws in &mut self.workspaces {
            dedup(&mut ws.repos);
        }
        self.ref_filters = std::mem::take(&mut self.ref_filters)
            .into_iter()
            .map(|(k, v)| (simplified(&k), v))
            .collect();
    }

    /// Fold the pre-accounts `github_login` / `gitea_url` + `gitea_login`
    /// keys into `forge_accounts`.
    fn migrate_forges(&mut self) {
        if let Some(login) = self.github_login.take() {
            self.add_forge(ForgeAccount { kind: ForgeKind::GitHub, url: None, login });
        }
        let url = self.gitea_url.take();
        if let (Some(url), Some(login)) = (url, self.gitea_login.take()) {
            let url = Some(crate::gitea::normalize_base(&url));
            self.add_forge(ForgeAccount { kind: ForgeKind::Gitea, url, login });
        }
    }

    /// Add a hosting account, replacing one with the same id. Doesn't save.
    pub fn add_forge(&mut self, account: ForgeAccount) {
        match self.forge_accounts.iter_mut().find(|a| a.id() == account.id()) {
            Some(existing) => *existing = account,
            None => self.forge_accounts.push(account),
        }
    }

    /// Persist settings; errors are swallowed (UI surfaces a toast on demand).
    pub fn save(&self) {
        if self.persist
            && let Some(path) = Self::path()
            && let Ok(text) = serde_json::to_string_pretty(self) {
                let _ = write_atomic(&path, text.as_bytes());
            }
    }

    /// Record a freshly-opened repo at the front of the recents list.
    pub fn push_recent(&mut self, path: PathBuf) {
        self.recent_repos.retain(|p| p != &path);
        self.recent_repos.insert(0, path);
        self.recent_repos.truncate(MAX_RECENT);
    }

    /// Guarantee at least one workspace exists and the active index is valid.
    /// A first run after upgrading seeds a "Default" workspace from the recents.
    pub fn ensure_workspace(&mut self) {
        if self.workspaces.is_empty() {
            let mut ws = Workspace::new("Default");
            for path in self.recent_repos.iter().filter(|p| p.exists()) {
                ws.add(path.clone());
            }
            self.workspaces.push(ws);
        }
        if self.active_workspace >= self.workspaces.len() {
            self.active_workspace = 0;
        }
    }

    pub fn active(&self) -> Option<&Workspace> {
        self.workspaces.get(self.active_workspace)
    }

    pub fn active_mut(&mut self) -> Option<&mut Workspace> {
        self.workspaces.get_mut(self.active_workspace)
    }

    /// The most recently opened repo that belongs to the active workspace.
    pub fn last_repo_in_active(&self) -> Option<PathBuf> {
        let ws = self.active()?;
        self.recent_repos
            .iter()
            .find(|p| ws.contains(p) && p.exists())
            .cloned()
    }
}

/// Write `path` through a sibling temp file and a rename, so a crash never leaves it half-written.
pub(crate) fn write_atomic(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    use std::sync::atomic::{AtomicU64, Ordering};
    static SEQ: AtomicU64 = AtomicU64::new(0);
    let mut name = path.file_name().unwrap_or_default().to_os_string();
    name.push(format!(".{}.{}.tmp", std::process::id(), SEQ.fetch_add(1, Ordering::Relaxed)));
    let tmp = path.with_file_name(name);
    let written = std::fs::write(&tmp, bytes).and_then(|()| std::fs::rename(&tmp, path));
    if written.is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
    written
}

// JSON can only hold UTF-8 paths: others are left out rather than failing every save.
fn utf8_paths<S: serde::Serializer>(paths: &[PathBuf], s: S) -> Result<S::Ok, S::Error> {
    s.collect_seq(paths.iter().filter_map(|p| p.to_str()))
}

fn utf8_keys<S: serde::Serializer, V: Serialize>(
    map: &std::collections::BTreeMap<PathBuf, V>,
    s: S,
) -> Result<S::Ok, S::Error> {
    s.collect_map(map.iter().filter_map(|(k, v)| Some((k.to_str()?, v))))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[cfg(windows)]
    #[test]
    fn migrate_paths_drops_the_verbatim_prefix() {
        let mut s = Settings {
            recent_repos: vec![PathBuf::from(r"\\?\C:\src\a"), PathBuf::from(r"C:\src\a")],
            workspaces: vec![Workspace { repos: vec![PathBuf::from(r"\\?\C:\src\b")], ..Workspace::new("W") }],
            ..Default::default()
        };
        s.ref_filters.insert(PathBuf::from(r"\\?\C:\src\b"), Default::default());
        s.migrate_paths();
        assert_eq!(s.recent_repos, vec![PathBuf::from(r"C:\src\a")]);
        assert_eq!(s.workspaces[0].repos, vec![PathBuf::from(r"C:\src\b")]);
        assert!(s.ref_filters.contains_key(&PathBuf::from(r"C:\src\b")));
    }

    #[test]
    fn ensure_workspace_seeds_default_and_clamps_index() {
        let dir = tempfile::tempdir().unwrap();
        let mut s = Settings {
            recent_repos: vec![dir.path().to_path_buf(), PathBuf::from("/does/not/exist")],
            active_workspace: 7,
            ..Default::default()
        };
        s.ensure_workspace();
        assert_eq!(s.workspaces.len(), 1);
        assert_eq!(s.active_workspace, 0);
        assert_eq!(s.workspaces[0].repos, vec![dir.path().to_path_buf()]);
        assert_eq!(s.last_repo_in_active(), Some(dir.path().to_path_buf()));

        // Idempotent once a workspace exists.
        s.ensure_workspace();
        assert_eq!(s.workspaces.len(), 1);
    }

    #[test]
    fn fetch_prunes_by_default_even_in_older_files() {
        let s: Settings = serde_json::from_str("{}").unwrap();
        assert!(s.fetch.prune);
        let s: Settings = serde_json::from_str(r#"{"fetch":{"prune":false}}"#).unwrap();
        assert!(!s.fetch.prune);
        assert!(Settings::default().fetch.prune);
    }

    #[test]
    fn workspace_identity_is_optional_in_json() {
        // Settings written before the override existed still load.
        let ws: Workspace = serde_json::from_str(r#"{"name":"W","repos":["/a"]}"#).unwrap();
        assert_eq!(ws.identity, None);
        // And an unset override isn't written out.
        assert!(!serde_json::to_string(&ws).unwrap().contains("identity"));

        let mut ws = ws;
        ws.identity = Some(Identity {
            name: "Dana".into(),
            email: "dana@work.example".into(),
        });
        let back: Workspace = serde_json::from_str(&serde_json::to_string(&ws).unwrap()).unwrap();
        assert_eq!(back, ws);
    }

    #[test]
    fn workspace_look_is_optional_in_json() {
        let ws: Workspace = serde_json::from_str(r#"{"name":"W"}"#).unwrap();
        assert_eq!((ws.icon.clone(), ws.color), (None, None));
        let json = serde_json::to_string(&ws).unwrap();
        assert!(!json.contains("icon") && !json.contains("color"));

        for icon in [WorkspaceIcon::Symbol("rocket".into()), WorkspaceIcon::Image("ab.png".into())] {
            let ws = Workspace { icon: Some(icon), color: Some(0xff8800), ..Workspace::new("W") };
            let back: Workspace = serde_json::from_str(&serde_json::to_string(&ws).unwrap()).unwrap();
            assert_eq!(back, ws);
        }
    }

    /// A settings file as written before the core/UI split: UI keys sit next
    /// to the domain ones and must survive a load/save untouched.
    const LEGACY: &str = r#"{
  "theme": "dark",
  "recent_repos": ["/r/a"],
  "author_name": "Dana",
  "author_email": "dana@example.com",
  "right_panel_width": 420.0,
  "col_graph_w": 130.0,
  "col_author_w": null,
  "col_when_w": null,
  "col_sha_w": null,
  "hide_graph_dividers": true,
  "drawer_height": 300.0,
  "workspaces": [{"name": "W", "repos": ["/r/a"]}],
  "active_workspace": 0,
  "ref_filters": {}
}"#;

    #[derive(Debug, Default, PartialEq, Serialize, Deserialize)]
    struct Prefs {
        #[serde(default)]
        theme: String,
        #[serde(default)]
        right_panel_width: Option<f32>,
        #[serde(default)]
        hide_graph_dividers: bool,
    }

    #[test]
    fn legacy_ui_keys_round_trip() {
        let s: Settings = serde_json::from_str(LEGACY).unwrap();
        assert_eq!(s.author_name, "Dana");
        assert_eq!(s.workspaces.len(), 1);
        let prefs: Prefs = s.ui_prefs();
        assert_eq!(
            prefs,
            Prefs { theme: "dark".into(), right_panel_width: Some(420.0), hide_graph_dividers: true }
        );

        let before: serde_json::Value = serde_json::from_str(LEGACY).unwrap();
        let after = serde_json::to_value(&s).unwrap();
        assert_eq!(before, after);
    }

    #[test]
    fn set_ui_prefs_merges_and_keeps_foreign_keys() {
        let mut s: Settings = serde_json::from_str(LEGACY).unwrap();
        s.set_ui_prefs(&Prefs { theme: "light".into(), right_panel_width: None, hide_graph_dividers: false });
        let prefs: Prefs = s.ui_prefs();
        assert_eq!(prefs.theme, "light");
        assert!(!prefs.hide_graph_dividers);
        // Keys another front end owns are left alone.
        assert_eq!(s.ui.get("col_graph_w"), Some(&serde_json::json!(130.0)));
    }

    #[test]
    fn single_forge_connections_migrate_to_accounts() {
        let mut s: Settings = serde_json::from_str(
            r#"{"github_login": "dana", "gitea_url": "codeberg.org/", "gitea_login": "dana"}"#,
        )
        .unwrap();
        s.migrate_forges();
        assert_eq!(
            s.forge_accounts,
            vec![
                ForgeAccount { kind: ForgeKind::GitHub, url: None, login: "dana".into() },
                ForgeAccount { kind: ForgeKind::Gitea, url: Some("https://codeberg.org".into()), login: "dana".into() },
            ]
        );
        // The old keys aren't written back.
        let json = serde_json::to_string(&s).unwrap();
        assert!(!json.contains("github_login") && !json.contains("gitea_url"));
        let back: Settings = serde_json::from_str(&json).unwrap();
        assert_eq!(back.forge_accounts, s.forge_accounts);

        // Re-adding the same account replaces it instead of duplicating.
        s.add_forge(ForgeAccount { kind: ForgeKind::GitHub, url: None, login: "dana".into() });
        assert_eq!(s.forge_accounts.len(), 2);
    }

    #[test]
    fn corrupt_file_is_backed_up_and_saves_are_atomic() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("settings.json");
        std::fs::write(&path, "{ not json").unwrap();
        let (s, persist) = Settings::read(&path);
        assert!(s.workspaces.is_empty() && persist);
        let backups: Vec<_> = std::fs::read_dir(dir.path())
            .unwrap()
            .filter_map(|e| e.ok()?.file_name().into_string().ok())
            .filter(|n| n.ends_with(".bak"))
            .collect();
        assert_eq!(backups.len(), 1);
        assert_eq!(std::fs::read_to_string(dir.path().join(&backups[0])).unwrap(), "{ not json");

        write_atomic(&path, b"{}").unwrap();
        assert_eq!(std::fs::read_to_string(&path).unwrap(), "{}");
        assert_eq!(std::fs::read_dir(dir.path()).unwrap().count(), 2, "no temp file left");
    }

    #[cfg(unix)]
    #[test]
    fn non_utf8_paths_do_not_break_saving() {
        use std::os::unix::ffi::OsStrExt;
        let bad = PathBuf::from(std::ffi::OsStr::from_bytes(b"/r/\xff"));
        let mut s = Settings { recent_repos: vec![bad.clone(), "/r/ok".into()], ..Default::default() };
        s.ref_filters.insert(bad, Default::default());
        let json = serde_json::to_value(&s).unwrap();
        assert_eq!(json["recent_repos"], serde_json::json!(["/r/ok"]));
        assert_eq!(json["ref_filters"], serde_json::json!({}));
    }

    #[test]
    fn workspace_add_dedupes() {
        let mut ws = Workspace::new("W");
        assert!(ws.add(PathBuf::from("/a")));
        // Path equality is component-wise, so a trailing slash is the same repo.
        assert!(!ws.add(PathBuf::from("/a/")));
        assert_eq!(ws.repos.len(), 1);
    }
}

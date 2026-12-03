//! Self-update from GitHub releases: `check` finds the latest one, `install` swaps the `.app` in place (macOS only).

use std::path::{Path, PathBuf};

use futures::Stream;
use serde::Deserialize;

use crate::runtime;

const LATEST: &str = "https://api.github.com/repos/neicureuil/squirken/releases/latest";
#[cfg(target_os = "macos")]
const BUNDLE_ID: &str = "fr.neicureuil.squirken";

/// The running app's version (the workspace's).
pub fn app_version() -> &'static str {
    env!("CARGO_PKG_VERSION")
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Release {
    /// Without the tag's leading `v`.
    pub version: String,
    pub notes: String,
    pub page_url: String,
    /// This platform's zip, when the release has one.
    pub archive: Option<Asset>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Asset {
    pub name: String,
    pub url: String,
    /// GitHub's `sha256:<hex>`, computed when the file was uploaded.
    pub digest: Option<String>,
}

#[derive(Deserialize)]
struct RawRelease {
    tag_name: String,
    #[serde(default)]
    body: Option<String>,
    html_url: String,
    #[serde(default)]
    assets: Vec<RawAsset>,
}

#[derive(Deserialize)]
struct RawAsset {
    name: String,
    browser_download_url: String,
    #[serde(default)]
    digest: Option<String>,
}

/// Whether `candidate` is a newer dotted version than `current` (leading `v`, `-pre` and `+build` ignored).
pub fn is_newer(candidate: &str, current: &str) -> bool {
    fn parts(v: &str) -> Vec<u64> {
        let v = v.strip_prefix('v').unwrap_or(v);
        let core = v.split(['-', '+']).next().unwrap_or_default();
        core.split('.').map(|p| p.parse().unwrap_or(0)).collect()
    }
    let (a, b) = (parts(candidate), parts(current));
    for i in 0..a.len().max(b.len()) {
        let (x, y) = (a.get(i).copied().unwrap_or(0), b.get(i).copied().unwrap_or(0));
        if x != y {
            return x > y;
        }
    }
    false
}

/// This platform's zip in a release, as `.github/workflows/release.yml` names it.
fn asset_name(version: &str) -> String {
    let system = std::env::consts::OS;
    let arch = match std::env::consts::ARCH {
        "aarch64" => "arm64",
        "x86_64" => "x64",
        other => other,
    };
    format!("Squirken-{version}-{system}-{arch}.zip")
}

fn parse_release(json: &str) -> Result<Release, String> {
    let raw: RawRelease = serde_json::from_str(json).map_err(|_| "Unexpected answer from GitHub".to_string())?;
    let version = raw.tag_name.strip_prefix('v').unwrap_or(&raw.tag_name).to_string();
    let wanted = asset_name(&version);
    let archive = raw.assets.into_iter().find(|a| a.name == wanted).map(|a| Asset {
        name: a.name,
        url: a.browser_download_url,
        digest: a.digest,
    });
    Ok(Release { version, notes: raw.body.unwrap_or_default(), page_url: raw.html_url, archive })
}

/// The latest published release (drafts are never returned).
pub async fn check() -> Result<Release, String> {
    use reqwest::header::{ACCEPT, HeaderMap, HeaderValue};
    let mut headers = HeaderMap::new();
    headers.insert(ACCEPT, HeaderValue::from_static("application/vnd.github+json"));
    let resp = crate::forge::http_client(headers)?
        .get(LATEST).send().await.map_err(|e| e.to_string())?;
    if !resp.status().is_success() {
        return Err(format!("GitHub returned {}", resp.status()));
    }
    parse_release(&resp.text().await.map_err(|e| e.to_string())?)
}

/// The `.app` this process runs from, if it can be replaced (macOS, not translocated, not a build output, writable).
pub fn installable_app() -> Option<PathBuf> {
    if !cfg!(target_os = "macos") {
        return None;
    }
    let exe = std::env::current_exe().ok()?;
    let app = exe.ancestors().find(|p| p.extension().is_some_and(|e| e == "app"))?.to_path_buf();
    let text = app.to_string_lossy();
    if text.contains("/AppTranslocation/") || text.contains("/Build/Products/") {
        return None;
    }
    let writable = |p: &Path| std::fs::metadata(p).is_ok_and(|m| !m.permissions().readonly());
    (writable(&app) && app.parent().is_some_and(writable)).then_some(app)
}

/// What an install reports while it runs.
#[derive(Debug, Clone)]
pub enum InstallEvent {
    /// Downloaded fraction, 0 to 1.
    Progress(f32),
    /// Downloaded: verifying and swapping the bundle.
    Installing,
    /// Finished; on success the app relaunches once this process exits.
    Done(Result<(), String>),
}

/// Download `asset` (release `version`) and replace `app` with it, on a thread of its own.
pub fn install(asset: Asset, version: String, app: PathBuf) -> impl Stream<Item = InstallEvent> {
    runtime::channel(16, move |mut output: futures::channel::mpsc::Sender<InstallEvent>| async move {
        use futures::SinkExt;
        let (tx, mut rx) = tokio::sync::mpsc::unbounded_channel::<InstallEvent>();
        std::thread::spawn(move || {
            let result = install_blocking(&asset, &version, &app, &|e| {
                let _ = tx.send(e);
            });
            let _ = tx.send(InstallEvent::Done(result));
        });
        while let Some(ev) = rx.recv().await {
            let _ = output.send(ev).await;
        }
    })
}

#[cfg(not(target_os = "macos"))]
fn install_blocking(_: &Asset, _: &str, _: &Path, _: &dyn Fn(InstallEvent)) -> Result<(), String> {
    Err("Updates install in place on macOS only".into())
}

#[cfg(target_os = "macos")]
fn install_blocking(asset: &Asset, version: &str, app: &Path, report: &dyn Fn(InstallEvent)) -> Result<(), String> {
    let parent = app.parent().unwrap_or(app);
    // Same volume as the app, so the swap is a rename; removed when dropped.
    let work = tempfile::Builder::new()
        .prefix(".squirken-update-")
        .tempdir_in(parent)
        .map_err(|e| format!("Can't write next to the app: {e}"))?;
    let zip = work.path().join(&asset.name);
    download(&asset.url, &zip, report)?;
    report(InstallEvent::Installing);
    verify_digest(&zip, asset.digest.as_deref())?;
    let extracted = work.path().join("extracted");
    run("/usr/bin/ditto", &["-x".as_ref(), "-k".as_ref(), zip.as_os_str(), extracted.as_os_str()])?;
    let new_app = extracted.join("Squirken.app");
    check_bundle(&new_app, version)?;
    run("/usr/bin/codesign", &["--verify".as_ref(), "--deep".as_ref(), "--strict".as_ref(), new_app.as_os_str()])?;
    // Outside `work`: the running app still needs it until it quits, the relaunch script removes it.
    let aside = parent.join(format!(".Squirken-old-{}.app", std::process::id()));
    swap(app, &new_app, &aside)?;
    // Already replaced: a failed relaunch only means reopening it by hand.
    let _ = relaunch(app, &aside);
    Ok(())
}

#[cfg(target_os = "macos")]
fn download(url: &str, dest: &Path, report: &dyn Fn(InstallEvent)) -> Result<(), String> {
    use std::io::{Read, Write};
    use std::time::Duration;
    let mut resp = reqwest::blocking::Client::builder()
        .user_agent("Squirken")
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(600))
        .build()
        .and_then(|c| c.get(url).send())
        .and_then(|r| r.error_for_status())
        .map_err(|e| format!("Download failed: {e}"))?;
    let total = resp.content_length().unwrap_or(0);
    let mut file = std::fs::File::create(dest).map_err(|e| e.to_string())?;
    let (mut done, mut last) = (0u64, -1i32);
    let mut buf = vec![0u8; 64 * 1024];
    loop {
        let n = resp.read(&mut buf).map_err(|e| format!("Download failed: {e}"))?;
        if n == 0 {
            break;
        }
        file.write_all(&buf[..n]).map_err(|e| e.to_string())?;
        done += n as u64;
        let percent = (done * 100).checked_div(total).unwrap_or(0) as i32;
        if percent != last {
            last = percent;
            report(InstallEvent::Progress(percent as f32 / 100.0));
        }
    }
    Ok(())
}

/// The zip must match GitHub's `sha256:<hex>`; a release without one is refused.
#[cfg(target_os = "macos")]
fn verify_digest(zip: &Path, digest: Option<&str>) -> Result<(), String> {
    use sha2::{Digest, Sha256};
    let expected = digest
        .and_then(|d| d.strip_prefix("sha256:"))
        .ok_or("The release publishes no checksum")?;
    let mut file = std::fs::File::open(zip).map_err(|e| e.to_string())?;
    let mut hasher = Sha256::new();
    std::io::copy(&mut file, &mut hasher).map_err(|e| e.to_string())?;
    let actual: String = hasher.finalize().iter().map(|b| format!("{b:02x}")).collect();
    if !actual.eq_ignore_ascii_case(expected) {
        return Err("The downloaded file is corrupt (checksum mismatch)".into());
    }
    Ok(())
}

/// The new bundle must be Squirken, at the version the release announces.
#[cfg(target_os = "macos")]
fn check_bundle(app: &Path, version: &str) -> Result<(), String> {
    let plist = app.join("Contents/Info.plist");
    let read = |key: &str| {
        std::process::Command::new("/usr/libexec/PlistBuddy")
            .args(["-c", &format!("Print :{key}")])
            .arg(&plist)
            .output()
            .ok()
            .filter(|o| o.status.success())
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
    };
    if read("CFBundleIdentifier").as_deref() != Some(BUNDLE_ID)
        || read("CFBundleShortVersionString").as_deref() != Some(version)
    {
        return Err("The downloaded archive is not the expected app".into());
    }
    Ok(())
}

#[cfg(target_os = "macos")]
fn run(program: &str, args: &[&std::ffi::OsStr]) -> Result<(), String> {
    let out = std::process::Command::new(program).args(args).output().map_err(|e| e.to_string())?;
    if !out.status.success() {
        let name = Path::new(program).file_name().unwrap_or_default().to_string_lossy();
        return Err(format!("{name} failed: {}", String::from_utf8_lossy(&out.stderr).trim()));
    }
    Ok(())
}

/// Move the running bundle aside, put the new one in its place; put the old one back if that fails.
#[cfg(target_os = "macos")]
fn swap(app: &Path, new_app: &Path, aside: &Path) -> Result<(), String> {
    std::fs::rename(app, aside).map_err(|e| format!("Can't replace the app: {e}"))?;
    if let Err(e) = std::fs::rename(new_app, app) {
        let _ = std::fs::rename(aside, app);
        return Err(format!("Can't replace the app: {e}"));
    }
    Ok(())
}

/// Once this process has exited (the front end quits next): remove the old bundle, open the new one.
#[cfg(target_os = "macos")]
fn relaunch(app: &Path, old: &Path) -> std::io::Result<std::process::Child> {
    let script = r#"while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; rm -rf "$3"; /usr/bin/open "$2""#;
    std::process::Command::new("/bin/sh")
        .args(["-c", script, "sh", &std::process::id().to_string()])
        .arg(app)
        .arg(old)
        .spawn()
}

/// Open a web page in the default browser.
pub fn open_page(url: &str) {
    let mut command = if cfg!(target_os = "macos") {
        std::process::Command::new("/usr/bin/open")
    } else if cfg!(target_os = "windows") {
        let mut c = std::process::Command::new("rundll32");
        c.arg("url.dll,FileProtocolHandler");
        c
    } else {
        std::process::Command::new("xdg-open")
    };
    let _ = command.arg(url).spawn();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn compares_versions() {
        assert!(is_newer("0.0.4", "0.0.3"));
        assert!(is_newer("v0.1.0", "0.0.9"));
        assert!(is_newer("1.0", "0.9.9"));
        assert!(!is_newer("0.0.3", "0.0.3"));
        assert!(!is_newer("0.0.3-beta", "0.0.3"));
        assert!(!is_newer("0.0.2", "0.0.3"));
        assert!(!is_newer("0.0.3", "0.0.3.0"));
    }

    #[test]
    fn names_this_systems_file() {
        let name = asset_name("1.2.3");
        assert!(name.starts_with("Squirken-1.2.3-") && name.ends_with(".zip"), "{name}");
        if cfg!(all(target_os = "macos", target_arch = "aarch64")) {
            assert_eq!(name, "Squirken-1.2.3-macos-arm64.zip");
        }
    }

    #[test]
    fn parses_a_release() {
        let mine = asset_name("0.0.4");
        let json = format!(
            r#"{{"tag_name":"v0.0.4","body":"Notes","html_url":"https://example.test/r",
               "assets":[{{"name":"other.zip","browser_download_url":"https://x/o"}},
                         {{"name":"{mine}","browser_download_url":"https://x/m","digest":"sha256:ab"}}]}}"#
        );
        let r = parse_release(&json).unwrap();
        assert_eq!(r.version, "0.0.4");
        assert_eq!(r.notes, "Notes");
        assert_eq!(r.page_url, "https://example.test/r");
        let a = r.archive.unwrap();
        assert_eq!((a.name.as_str(), a.url.as_str(), a.digest.as_deref()), (mine.as_str(), "https://x/m", Some("sha256:ab")));
    }

    #[test]
    fn a_release_without_this_systems_file_has_no_archive() {
        let json = r#"{"tag_name":"0.0.4","body":null,"html_url":"u","assets":[{"name":"x.zip","browser_download_url":"d"}]}"#;
        let r = parse_release(json).unwrap();
        assert_eq!((r.version.as_str(), r.notes.as_str(), r.archive), ("0.0.4", "", None));
    }
}

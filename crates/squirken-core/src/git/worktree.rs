//! Reading and writing working-tree files for in-app editing of unstaged
//! changes. Not libgit2 work, but it lives with the git layer because it's
//! keyed by repo-relative paths from `status` and is just as testable headless.

use std::path::{Component, Path, PathBuf};

use super::{GitError, Result};

/// Files larger than this aren't opened in the editor (huge buffers make every keystroke slow).
pub const MAX_EDIT_BYTES: u64 = 2 * 1024 * 1024;

/// A working-tree file opened for editing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EditableFile {
    /// Repo-relative path, as reported by status.
    pub path: String,
    /// The file's text exactly as read, to detect changes made elsewhere.
    pub on_disk: String,
}

impl EditableFile {
    /// Whether the file used Windows line endings (restored on save, since the
    /// editor works in `\n`).
    pub fn crlf(&self) -> bool {
        self.on_disk.contains("\r\n")
    }
}

/// Resolve a status path inside the working directory `root`, refusing
/// anything that would escape it.
fn resolve(root: &Path, rel: &str) -> Result<PathBuf> {
    let rel_path = Path::new(rel);
    let escapes = rel_path
        .components()
        .any(|c| !matches!(c, Component::Normal(_) | Component::CurDir));
    if rel.is_empty() || escapes {
        return Err(GitError::Message(format!("refusing to edit '{rel}': not inside the repository")));
    }
    Ok(root.join(rel_path))
}

/// The full path of the regular file `rel` inside `root`, and its size.
pub(super) fn regular_file(root: &Path, rel: &str) -> Result<(PathBuf, u64)> {
    let full = resolve(root, rel)?;
    let meta = std::fs::metadata(&full)?;
    if !meta.is_file() {
        return Err(GitError::Message(format!("'{rel}' isn't a regular file")));
    }
    Ok((full, meta.len()))
}

/// Read `rel` (relative to the working directory `root`) for editing.
pub fn read(root: &Path, rel: &str) -> Result<EditableFile> {
    let (full, size) = regular_file(root, rel)?;
    if size > MAX_EDIT_BYTES {
        return Err(GitError::Message(format!("'{rel}' is too large to edit here ({} KiB)", size / 1024)));
    }
    let bytes = std::fs::read(&full)?;
    if bytes.contains(&0) {
        return Err(GitError::Message(format!("'{rel}' looks binary — it can't be edited as text")));
    }
    let on_disk = String::from_utf8(bytes)
        .map_err(|_| GitError::Message(format!("'{rel}' isn't UTF-8 text")))?;
    Ok(EditableFile {
        path: rel.to_string(),
        on_disk,
    })
}

/// Save `text` (editor content, `\n` line endings) over `file`, restoring its
/// CRLF endings if it had them. Fails without writing if the file changed on
/// disk since it was read.
pub fn write(root: &Path, file: &EditableFile, text: &str) -> Result<()> {
    let full = resolve(root, &file.path)?;
    let current = std::fs::read(&full)?;
    if current != file.on_disk.as_bytes() {
        return Err(GitError::Message(format!(
            "'{}' changed on disk since you started editing — reopen it to see the new version",
            file.path
        )));
    }
    let out = if file.crlf() {
        text.replace("\r\n", "\n").replace('\n', "\r\n")
    } else {
        text.to_string()
    };
    std::fs::write(&full, out)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn read_then_write_roundtrip() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::create_dir_all(dir.path().join("src")).unwrap();
        std::fs::write(dir.path().join("src/a.txt"), "one\ntwo\n").unwrap();

        let f = read(dir.path(), "src/a.txt").unwrap();
        assert_eq!(f.on_disk, "one\ntwo\n");
        write(dir.path(), &f, "one\nTWO\n").unwrap();
        assert_eq!(std::fs::read_to_string(dir.path().join("src/a.txt")).unwrap(), "one\nTWO\n");
    }

    #[test]
    fn crlf_is_preserved() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("w.txt"), "a\r\nb\r\n").unwrap();
        let f = read(dir.path(), "w.txt").unwrap();
        assert!(f.crlf());
        write(dir.path(), &f, "a\nB\n").unwrap();
        assert_eq!(std::fs::read(dir.path().join("w.txt")).unwrap(), b"a\r\nB\r\n");
    }

    #[test]
    fn external_change_blocks_save() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("f.txt"), "v1").unwrap();
        let f = read(dir.path(), "f.txt").unwrap();
        std::fs::write(dir.path().join("f.txt"), "v2 from elsewhere").unwrap();
        assert!(write(dir.path(), &f, "mine").is_err());
        assert_eq!(std::fs::read_to_string(dir.path().join("f.txt")).unwrap(), "v2 from elsewhere");
    }

    #[test]
    fn refuses_escaping_binary_and_missing() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("bin"), [0u8, 1, 2]).unwrap();
        assert!(read(dir.path(), "../etc/passwd").is_err());
        assert!(read(dir.path(), "/etc/passwd").is_err());
        assert!(read(dir.path(), "bin").is_err());
        assert!(read(dir.path(), "missing.txt").is_err());
    }
}

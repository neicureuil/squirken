//! Tag create / delete. Reading tags (for graph decorations and the sidebar)
//! lives in `branch::decorations`; this module just mutates them.

use git2::Repository;

use super::{GitError, Result};

/// Create a lightweight tag `name` pointing at `rev` (any revspec — a hex oid
/// from the graph context menu, or `HEAD`).
pub fn create(repo: &Repository, name: &str, rev: &str) -> Result<()> {
    let name = name.trim();
    if name.is_empty() {
        return Err(GitError::Message("tag name is empty".into()));
    }
    let target = repo.revparse_single(rev)?;
    repo.tag_lightweight(name, &target, false)?;
    Ok(())
}

/// Delete the tag `name` (the short name, without `refs/tags/`).
pub fn delete(repo: &Repository, name: &str) -> Result<()> {
    repo.tag_delete(name)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn create_then_delete_tag() {
        let t = TestRepo::new();
        let oid = t.commit_file("a.txt", "1", "init");

        create(&t.repo, "v1.0", &oid.to_string()).unwrap();
        assert!(t.repo.find_reference("refs/tags/v1.0").is_ok());
        assert_eq!(
            t.repo
                .find_reference("refs/tags/v1.0")
                .unwrap()
                .target(),
            Some(oid),
            "tag points at the target commit",
        );

        delete(&t.repo, "v1.0").unwrap();
        assert!(t.repo.find_reference("refs/tags/v1.0").is_err());
    }

    #[test]
    fn empty_name_is_rejected() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        assert!(create(&t.repo, "   ", "HEAD").is_err());
    }
}

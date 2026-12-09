//! What the open repository shows: the diff and the file browser.

use std::sync::Arc;

use crate::git::tree::TreeSource;
use crate::git;

use super::command::Finished;
use super::state::DiffRequest;
use super::{Core, load};

impl Core {
    pub(super) fn load_diff(&mut self, request: DiffRequest) {
        let Some(path) = self.open_path() else { return };
        // Another file (or side): an editor still loading for the old one is stale.
        if self.state.diff_request.as_ref() != Some(&request) {
            self.internal.edit_gen += 1;
        }
        self.internal.diff_gen += 1;
        let generation = self.internal.diff_gen;
        self.state.diff_request = Some(request.clone());
        // A conflicted file opens the conflict resolver, not a diff.
        if let DiffRequest::Unstaged(rel) = &request
            && self.state.is_conflicted(rel)
        {
            let rel = rel.clone();
            // Another file's conflict goes now; the same one stays on screen until re-read.
            if self.state.conflict.as_ref().is_some_and(|c| c.path != rel) {
                self.state.conflict = None;
            }
            self.state.diff_file = None;
            self.state.diff_rows = Default::default();
            self.state.diff_image = None;
            self.state.diff_highlight = None;
            self.state.diff_rev += 1;
            self.blocking(move || {
                let result = git::repo::open(&path).and_then(|repo| git::merge::conflict_file(&repo, &rel));
                Finished::ConflictLoaded(generation, result)
            });
            return;
        }
        if self.state.conflict.take().is_some() {
            self.state.diff_rev += 1;
        }
        self.blocking(move || Finished::DiffLoaded(generation, load::diff(&path, request).map(|d| d.map(Box::new))));
    }

    pub(super) fn clear_diff(&mut self) {
        // Loads still in flight answer a request that no longer stands.
        self.internal.diff_gen += 1;
        self.internal.edit_gen += 1;
        let s = &mut self.state;
        s.diff_highlight = None;
        s.conflict = None;
        s.diff_image = None;
        s.edit = None;
        s.diff_request = None;
        s.diff_file = None;
        s.diff_rows = Default::default();
        s.diff_rev += 1;
    }

    /// List the file browser's files (its open file is re-read once they land).
    pub(super) fn list_files(&mut self) {
        let (Some(path), Some(files)) = (self.open_path(), &self.state.files) else { return };
        let source = files.source.clone();
        let status = self.state.status.clone();
        self.internal.files_gen += 1;
        let generation = self.internal.files_gen;
        self.blocking(move || {
            let result = git::repo::open(&path).and_then(|repo| git::tree::list(&repo, &source, &status));
            Finished::FilesListed(generation, result)
        });
    }

    /// Read `rel` from the file browser's source.
    pub(super) fn read_file(&mut self, rel: String) {
        let (Some(path), Some(files)) = (self.open_path(), &self.state.files) else { return };
        let source = files.source.clone();
        self.internal.file_gen += 1;
        let generation = self.internal.file_gen;
        self.blocking(move || Finished::FileRead(generation, load::open_file(&path, &source, rel)));
    }

    /// A new file list: the open file is re-read where it still exists, dropped where it doesn't.
    pub(super) fn files_listed(&mut self, paths: Vec<String>) {
        let Some(files) = self.state.files.as_mut() else { return };
        if *files.paths != paths {
            files.paths = Arc::new(paths);
            self.state.files_rev += 1;
        }
        let Some(rel) = files.open.as_ref().map(|o| o.path.clone()) else { return };
        if files.paths.binary_search(&rel).is_ok() {
            self.read_file(rel);
        } else {
            self.drop_open_file();
        }
    }

    pub(super) fn drop_open_file(&mut self) {
        let Some(files) = self.state.files.as_mut() else { return };
        if files.open.take().is_some() {
            self.internal.file_gen += 1;
            self.state.file_rev += 1;
        }
    }

    /// The working tree moved: a file browser showing it re-lists (`relist`), else re-reads its open file.
    pub(super) fn refresh_working_files(&mut self, relist: bool) {
        let Some(files) = self.state.files.as_ref().filter(|f| f.source == TreeSource::WorkingTree) else { return };
        let open = files.open.as_ref().map(|o| o.path.clone());
        if relist {
            self.list_files();
        } else if let Some(rel) = open {
            self.read_file(rel);
        }
    }

    pub(super) fn close_files(&mut self) {
        // Loads still in flight answer a browser that no longer stands.
        self.internal.files_gen += 1;
        self.internal.file_gen += 1;
        if self.state.files.take().is_some() {
            self.state.files_rev += 1;
            self.state.file_rev += 1;
        }
    }
}

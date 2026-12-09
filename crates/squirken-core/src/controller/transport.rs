//! Clone / fetch / pull / push transfers and the bulk operations over a workspace.

use std::path::PathBuf;

use crate::git::remote::{PullOutcome, PushOutcome, RemoteProgress};
use crate::git::{self, GitError};
use crate::transfer::{self, TransferDone, TransferEvent};

use super::command::{Command, Finished, Event, Prompt, PromptKind};
use super::state::{BulkKind, BulkOp, Transfer, View};
use super::{Core, Effect};

impl Core {
    /// A transport's event; `generation` is the repository's it started on.
    pub(super) fn handle_transfer(&mut self, generation: u64, event: TransferEvent) {
        match event {
            TransferEvent::Progress(progress) => {
                let Some(t) = &mut self.state.transfer else { return };
                match progress {
                    RemoteProgress::Sideband(text) => t.detail = text,
                    RemoteProgress::Transfer { received_objects, total_objects, indexed_objects, received_bytes } => {
                        t.indeterminate = total_objects == 0;
                        t.fraction = if total_objects > 0 {
                            received_objects as f32 / total_objects as f32
                        } else {
                            0.0
                        };
                        t.detail = format!(
                            "{received_objects}/{total_objects} objects · {indexed_objects} indexed · {} KiB",
                            received_bytes / 1024
                        );
                    }
                    RemoteProgress::Push { current, total, bytes } => {
                        t.indeterminate = total == 0;
                        t.fraction = if total > 0 { current as f32 / total as f32 } else { 0.0 };
                        t.detail = format!("{current}/{total} objects · {} KiB", bytes / 1024);
                    }
                }
            }
            TransferEvent::Credentials(ask) => {
                if let Some(t) = &mut self.state.transfer {
                    t.detail = "Waiting for credentials…".into();
                }
                let request = ask.request.clone();
                // A question left unanswered would block its transport forever.
                if let Some(stale) = self.internal.credential.replace(ask) {
                    stale.answer(None);
                    self.emit(Event::PromptClosed(PromptKind::Credentials));
                }
                self.emit(Event::Prompt(Prompt::Credentials(request)));
            }
            TransferEvent::Done(Ok(done)) => {
                self.state.transfer = None;
                self.close_credentials();
                let syncing = std::mem::take(&mut self.internal.syncing);
                // Another repository opened meanwhile: say how it went, chain nothing onto the one now open.
                let current = self.is_open_gen(generation);
                match done {
                    TransferDone::Cloned(path) => {
                        self.notify_success("Repository cloned".into());
                        self.emit(Event::Navigate(View::History));
                        self.open_repo(path);
                        self.state.busy = Some("Opening cloned repository…".into());
                        self.internal.busy_opening = true;
                    }
                    TransferDone::Pulled(outcome) => {
                        // Sync = pull, then push local commits. A fast-forward
                        // implies nothing was ahead; a merge pushes once it's clean.
                        let ahead = current && self.state.head_branch().is_some_and(|b| b.ahead > 0);
                        if syncing && outcome == PullOutcome::UpToDate && ahead {
                            self.command(Command::Push);
                            return;
                        }
                        match outcome {
                            PullOutcome::MergeRequired { upstream } if current => {
                                self.internal.push_after_merge = syncing;
                                self.command(Command::MergeInto(upstream));
                                return;
                            }
                            PullOutcome::MergeRequired { upstream } => {
                                self.notify_info(format!("Fetched — merging {upstream} is left to do"));
                            }
                            PullOutcome::FastForwarded { to } => {
                                self.notify_success(format!("Pulled — fast-forwarded to {to}"));
                            }
                            PullOutcome::UpToDate => self.notify_info("Already up to date".into()),
                        }
                        if current {
                            self.reload();
                        }
                    }
                    TransferDone::Fetched(outcome) => {
                        // One form per count (translations need them whole).
                        self.notify_success(match outcome.received_objects {
                            1 => format!("Fetched from {} · 1 object", outcome.remote),
                            n => format!("Fetched from {} · {n} objects", outcome.remote),
                        });
                        if current {
                            self.reload();
                        }
                    }
                    TransferDone::Pushed { outcome, branch } => {
                        let head = self.state.head_branch().filter(|_| current).map(|b| b.name.clone());
                        let branch = branch.or(head);
                        match outcome {
                            PushOutcome::Pushed => self.notify_success(match branch {
                                Some(branch) => format!("Pushed {branch}"),
                                None => "Pushed".into(),
                            }),
                            // Rewritten history: only a force push lands, so ask first.
                            PushOutcome::NeedsForce => self.prompt(generation, Prompt::ForcePush { branch }),
                        }
                        if current {
                            self.reload();
                        }
                    }
                    TransferDone::PushedTag { tag, remote } => {
                        // Nothing local moved: no reload.
                        self.notify_success(format!("Pushed tag {tag} to {remote}"));
                    }
                }
            }
            TransferEvent::Done(Err(e)) => {
                self.state.transfer = None;
                self.close_credentials();
                self.internal.syncing = false;
                self.notify_error(e.to_string());
            }
        }
    }

    /// The transport ended: a credentials question still open is moot, so
    /// the front end's sheet closes (`PromptKind::Credentials`).
    pub(super) fn close_credentials(&mut self) {
        if self.internal.credential.take().is_some() {
            self.emit(Event::PromptClosed(PromptKind::Credentials));
        }
    }

    // --- helpers ----------------------------------------------------------

    pub(super) fn start_transfer(&mut self, label: &str) {
        self.state.transfer = Some(Transfer {
            label: label.to_string(),
            detail: "Starting…".to_string(),
            fraction: 0.0,
            indeterminate: true,
        });
    }

    pub(super) fn transport(&mut self, events: impl futures::Stream<Item = TransferEvent> + Send + 'static) {
        use futures::StreamExt;
        let generation = self.internal.repo_gen;
        self.spawn(Effect::stream(events.map(move |e| Finished::Transfer(generation, e).into())));
    }

    pub(super) fn begin_clone(&mut self, url: String) {
        // Clone into ~/Documents/Squirken/<name> (or next to the cwd).
        let base = directories::UserDirs::new()
            .and_then(|d| d.document_dir().map(|p| p.to_path_buf()))
            .unwrap_or_else(|| std::env::current_dir().unwrap_or_default());
        // Last non-empty path segment, tolerating a trailing slash and `.git`.
        let name = url.trim_end_matches('/').rsplit('/').next().unwrap_or("").trim_end_matches(".git");
        let name = if name.is_empty() { "repository" } else { name };
        let dest = base.join("Squirken").join(name);
        self.start_transfer("Cloning");
        self.transport(transfer::clone_op(url, dest));
    }

    /// Fan a fetch or pull out over the active workspace's repositories. Pulls
    /// skip repos with local changes or commits (a fast-forward-only pull either
    /// can't apply or would touch a dirty tree) and repos with nothing to pull.
    pub(super) fn start_bulk(&mut self, kind: BulkKind) {
        if self.state.bulk.is_some() {
            return;
        }
        let Some(ws) = self.state.workspace() else { return };
        let targets: Vec<PathBuf> = ws
            .repos
            .iter()
            .filter(|p| match kind {
                BulkKind::Fetch => p.exists(),
                BulkKind::Pull => self.state.pullable(p),
            })
            .cloned()
            .collect();
        if targets.is_empty() {
            self.notify_info(match kind {
                BulkKind::Fetch => "No repositories to fetch".into(),
                BulkKind::Pull => "Nothing to pull".into(),
            });
            return;
        }
        // `bulk` drives its own activity line: `busy` may be another op's.
        self.state.bulk = Some(BulkOp { kind, pending: targets.len(), done: 0, failures: Vec::new() });
        let prune = self.state.settings.fetch.prune;
        for path in targets {
            self.blocking(move || {
                let quiet = |_| {};
                // Fanned-out ops never prompt: remembered credentials only.
                let prompt = transfer::stored_prompt();
                let result = match kind {
                    BulkKind::Fetch => git::remote::fetch(&path, None, prune, &quiet, &prompt).map(|_| ()),
                    BulkKind::Pull => git::remote::pull(&path, None, None, prune, &quiet, &prompt).and_then(|o| match o {
                        PullOutcome::MergeRequired { .. } => Err(GitError::Message("needs a merge".into())),
                        _ => Ok(()),
                    }),
                };
                Finished::BulkDone(path, result)
            });
        }
    }
}

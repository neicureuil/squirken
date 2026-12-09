//! The open repository's pull requests: the account they are read from, their listings, detail and actions.

use std::future::Future;
use std::sync::Arc;

use crate::forge::{ForgeAccount, Target};
use crate::git::branch::BranchKind;
use crate::pulls::{self, NewPull};

use super::command::{Command, Event, Finished};
use super::state::{Actions, Pulls, View};
use super::{Core, Effect};

impl Core {
    pub(super) fn pull_command(&mut self, command: Command) {
        match command {
            Command::RefreshPulls { closed } => {
                self.list_pulls(false);
                if closed {
                    self.list_pulls(true);
                }
            }
            Command::SelectPull(number) => self.select_pull(number),
            Command::CreatePull { source, target, title, body, draft } => {
                let Some(path) = self.open_path() else { return };
                if self.forge_target().is_none() {
                    return;
                }
                if title.trim().is_empty() {
                    self.notify_error("Give the pull request a title.".into());
                    return;
                }
                let generation = self.internal.forge_gen;
                let new = NewPull { source: source.clone(), target, title: title.trim().to_string(), body, draft };
                if self.is_forge_only_branch(&source) {
                    self.open_pull(new);
                    return;
                }
                self.blocking(move || {
                    let result = crate::git::repo::open(&path).and_then(|r| crate::git::branch::upstream_of(&r, &source));
                    Finished::PullUpstream { generation, new, result }
                });
            }
            Command::MergePull { number, method, delete_branch } => {
                let Some(pulls) = &self.state.pulls else { return };
                let detail = pulls.detail.as_ref().filter(|d| d.pull.number == number);
                let (Some(pull), Some(detail)) = (pulls.find(number).cloned(), detail) else { return };
                let head = detail.head.clone();
                self.pull_action(format!("Merged pull request #{number}"), format!("Couldn't merge #{number}"), |t| async move {
                    pulls::merge(t, pull, head, method, delete_branch).await.map(|()| None)
                });
            }
            Command::ClosePull(number) => {
                self.pull_action(format!("Closed pull request #{number}"), format!("Couldn't close #{number}"), |t| async move {
                    pulls::close(t, number).await.map(|()| None)
                });
            }
            Command::ReviewPull { number, verdict, body } => {
                if verdict != pulls::ReviewVerdict::Approve && body.trim().is_empty() {
                    self.notify_error("Write a comment first.".into());
                    return;
                }
                self.pull_action(format!("Review sent on #{number}"), "Couldn't send the review".into(), |t| async move {
                    pulls::review(t, number, verdict, body).await.map(|()| None)
                });
            }
            Command::CommentPull { number, body } => {
                if body.trim().is_empty() {
                    self.notify_error("Write a comment first.".into());
                    return;
                }
                self.pull_action(format!("Comment added on #{number}"), "Couldn't add the comment".into(), |t| async move {
                    pulls::comment(t, number, body).await.map(|()| None)
                });
            }
            Command::CheckoutPull(number) => {
                let Some(pulls) = &self.state.pulls else { return };
                let Some(source) = pulls.find(number).map(|p| p.source.clone()) else { return };
                let remote_branch = format!("{}/{source}", pulls.remote);
                if self.has_branch(&source, BranchKind::Local) {
                    self.command(Command::SwitchBranch(source));
                } else if self.has_branch(&remote_branch, BranchKind::Remote) {
                    self.command(Command::CheckoutRemote(remote_branch));
                } else {
                    self.notify_info(format!("Fetch first: {remote_branch} isn't here yet."));
                }
            }
            Command::OpenPullPage(number) => {
                if let Some(pull) = self.state.pulls.as_ref().and_then(|p| p.find(number)) {
                    crate::update::open_page(&pull.url);
                }
            }
            // A text's link can be anything: only web pages leave the app.
            Command::OpenLink(url) if url.starts_with("https://") || url.starts_with("http://") => {
                crate::update::open_page(&url)
            }
            Command::OpenLink(_) => {}
            _ => unreachable!("not a pull request command"),
        }
    }

    pub(super) fn pull_done(&mut self, done: Finished) {
        self.forget_refused_token(&done);
        match done {
            Finished::PullsListed { generation, .. }
            | Finished::PullLoaded { generation, .. }
            | Finished::PullUpstream { generation, .. }
            | Finished::PullActed { generation, .. }
                if generation != self.internal.forge_gen => {}
            Finished::PullsListed { closed, seq, result, .. } => {
                let Some(pulls) = self.state.pulls.as_mut() else { return };
                pulls.listings = pulls.listings.saturating_sub(1);
                self.state.pulls_rev += 1;
                // Overtaken by a listing asked since: it alone counts.
                if seq != self.internal.pulls_seq[usize::from(closed)] {
                    return;
                }
                match result {
                    Ok(list) if closed => pulls.closed = Some(Arc::new(list)),
                    Ok(list) => pulls.open = Arc::new(list),
                    Err(e) => self.notify_error(format!("Couldn't load the pull requests: {e}")),
                }
            }
            Finished::PullLoaded { number, result, .. } => {
                let Some(pulls) = self.state.pulls.as_mut().filter(|p| p.selected == Some(number)) else { return };
                match result {
                    Ok(detail) => pulls.detail = Some(Arc::new(*detail)),
                    Err(e) => self.notify_error(format!("Couldn't load pull request #{number}: {e}")),
                }
                self.state.pull_rev += 1;
            }
            Finished::PullUpstream { new, result, .. } => match result {
                Ok(Some(upstream)) => self.open_pull(NewPull { source: upstream, ..new }),
                Ok(None) if self.is_on_forge(&new.source) => self.open_pull(new),
                Ok(None) => self.notify_error(format!("Push {} first: it has no upstream branch.", new.source)),
                Err(e) => self.notify_error(e.to_string()),
            },
            Finished::PullActed { done, failed, result, .. } => {
                if let Some(pulls) = self.state.pulls.as_mut() {
                    pulls.acting = false;
                    self.state.pulls_rev += 1;
                }
                match result {
                    Ok(select) => {
                        self.notify_success(done);
                        self.command(Command::RefreshPulls { closed: self.state.pulls.as_ref().is_some_and(|p| p.closed.is_some()) });
                        if select.is_some() {
                            self.emit(Event::Navigate(View::PullRequests));
                        }
                        let shown = select.or(self.state.pulls.as_ref().and_then(|p| p.selected));
                        self.select_pull(shown);
                    }
                    Err(e) => {
                        self.notify_error(format!("{failed}: {e}"));
                        // Re-read it: a stale detail (e.g. a head pushed since) would fail every retry the same way.
                        let shown = self.state.pulls.as_ref().and_then(|p| p.selected);
                        self.select_pull(shown);
                    }
                }
            }
            _ => unreachable!("not a pull request completion"),
        }
    }

    /// Match the open repository's remote against the accounts; a new match drops what the previous one read.
    pub(super) fn sync_forge_link(&mut self) {
        let accounts: Vec<ForgeAccount> = self.state.forges.iter().map(|f| f.account.clone()).collect();
        let remote = self.state.repo_info.as_ref().and_then(|i| i.remote.clone());
        let link = remote.and_then(|(name, url)| {
            crate::forge::match_remote(&accounts, &url).map(|(account, slug)| (account.clone(), slug, name))
        });
        let current = self.state.pulls.as_ref().map(|p| (p.account.clone(), p.slug.clone(), p.remote.clone()));
        if link == current {
            return;
        }
        // Read the account's token off the UI thread now rather than on the first listing.
        if let Some((account, ..)) = &link
            && !self.internal.forge_tokens.contains_key(&account.id())
        {
            let account = account.clone();
            self.blocking(move || {
                let token = crate::auth::load_forge_token(&account);
                Finished::ForgeTokenLoaded { account: account.id(), token }
            });
        }
        self.internal.forge_gen += 1;
        self.state.pulls_rev += 1;
        self.state.pull_rev += 1;
        self.state.actions_rev += 1;
        self.state.run_rev += 1;
        self.state.actions = link.as_ref().map(|(account, ..)| Actions::new(account.kind));
        self.state.pulls = link.map(|(account, slug, remote)| Pulls {
            account,
            slug,
            remote,
            open: Default::default(),
            closed: None,
            listings: 0,
            selected: None,
            detail: None,
            acting: false,
        });
    }

    /// A branch of the forge's remote that has no local branch of that name: it is the pull request's source as is.
    fn is_forge_only_branch(&self, name: &str) -> bool {
        !self.has_branch(name, BranchKind::Local) && self.is_on_forge(name)
    }

    /// Whether the forge's remote has a branch of that name.
    fn is_on_forge(&self, name: &str) -> bool {
        let Some(pulls) = &self.state.pulls else { return false };
        self.has_branch(&format!("{}/{name}", pulls.remote), BranchKind::Remote)
    }

    /// Whether the repository has a branch of that name and kind.
    fn has_branch(&self, name: &str, kind: BranchKind) -> bool {
        self.state.branches.iter().any(|b| b.name == name && b.kind == kind)
    }

    /// Open the pull request on the forge as given.
    fn open_pull(&mut self, new: NewPull) {
        self.pull_action("Opened the pull request".into(), "Couldn't open the pull request".into(), |t| async move {
            pulls::create(t, new).await.map(Some)
        });
    }

    /// `account`'s token: remembered, else read from the keychain once.
    pub(super) fn forge_token(&mut self, account: &ForgeAccount) -> Option<String> {
        let id = account.id();
        if let Some(token) = self.internal.forge_tokens.get(&id) {
            return Some(token.clone());
        }
        let token = crate::auth::load_forge_token(account)?;
        self.internal.forge_tokens.insert(id, token.clone());
        Some(token)
    }

    /// A forge refused the linked account's token: read it again next time (it may have been replaced meanwhile).
    pub(super) fn forget_refused_token(&mut self, done: &Finished) {
        let error = match done {
            Finished::PullsListed { result: Err(e), .. }
            | Finished::PullLoaded { result: Err(e), .. }
            | Finished::PullActed { result: Err(e), .. }
            | Finished::WorkflowsListed { result: Err(e), .. }
            | Finished::RunsListed { result: Err(e), .. }
            | Finished::RunLoaded { result: Err(e), .. }
            | Finished::ActionsActed { result: Err(e), .. } => e,
            _ => return,
        };
        if error == crate::forge::TOKEN_REJECTED
            && let Some(pulls) = &self.state.pulls
        {
            self.internal.forge_tokens.remove(&pulls.account.id());
        }
    }

    /// Where the pull requests and actions are read, with the account's token; says why when it can't.
    pub(super) fn forge_target(&mut self) -> Option<Target> {
        let Some(pulls) = &self.state.pulls else {
            self.notify_error("This repository's remote is on no connected account.".into());
            return None;
        };
        let (account, slug) = (pulls.account.clone(), pulls.slug.clone());
        let Some(token) = self.forge_token(&account) else {
            self.notify_error(format!("No token for {} — reconnect it in Settings.", account.label()));
            return None;
        };
        Some(Target { account, token, slug })
    }

    /// List the open pull requests, or the merged and closed ones.
    fn list_pulls(&mut self, closed: bool) {
        // Unlinked: nothing to list, and nothing to say (forge_target would).
        if self.state.pulls.is_none() {
            return;
        }
        let Some(target) = self.forge_target() else { return };
        if let Some(pulls) = self.state.pulls.as_mut() {
            pulls.listings += 1;
        }
        self.state.pulls_rev += 1;
        let generation = self.internal.forge_gen;
        let seq = &mut self.internal.pulls_seq[usize::from(closed)];
        *seq += 1;
        let seq = *seq;
        let filter = if closed { pulls::PullFilter::Closed } else { pulls::PullFilter::Open };
        self.spawn(Effect::future(async move {
            let result = pulls::list(target, filter).await;
            Finished::PullsListed { generation, closed, seq, result }.into()
        }));
    }

    /// Show pull request `number`'s detail (re-read when it already is).
    fn select_pull(&mut self, number: Option<u64>) {
        let Some(pulls) = self.state.pulls.as_mut() else { return };
        if pulls.selected != number {
            pulls.selected = number;
            pulls.detail = None;
        }
        self.state.pull_rev += 1;
        let Some(number) = number else { return };
        let Some(target) = self.forge_target() else { return };
        let generation = self.internal.forge_gen;
        self.spawn(Effect::future(async move {
            let result = pulls::detail(target, number).await.map(Box::new);
            Finished::PullLoaded { generation, number, result }.into()
        }));
    }

    /// Run an action on the forge; `done` / `failed` are its notices (re-listed and re-read on success).
    fn pull_action<F, Fut>(&mut self, done: String, failed: String, act: F)
    where
        F: FnOnce(Target) -> Fut,
        Fut: Future<Output = Result<Option<u64>, String>> + Send + 'static,
    {
        let Some(target) = self.forge_target() else { return };
        if let Some(pulls) = self.state.pulls.as_mut() {
            pulls.acting = true;
        }
        self.state.pulls_rev += 1;
        let generation = self.internal.forge_gen;
        let work = act(target);
        self.spawn(Effect::future(async move {
            Finished::PullActed { generation, done, failed, result: work.await }.into()
        }));
    }
}

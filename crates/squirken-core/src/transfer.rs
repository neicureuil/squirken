//! Streaming transports (clone/fetch/pull/push): a libgit2 callback on an OS
//! thread feeds a `tokio::mpsc` channel, which a `runtime::channel` stream
//! drains for whichever UI runs it. Credential prompts ride the same channel:
//! the transport thread blocks until the UI answers. Dropping the stream
//! cancels the transport at its next callback.

use std::collections::HashSet;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use futures::{SinkExt, Stream};
use tokio::sync::mpsc::unbounded_channel;

use crate::auth;
use crate::git::GitError;
use crate::git::remote::{
    self, Credential, CredentialPrompt, CredentialRequest, FetchOutcome, PullOutcome, PushOutcome,
    RemoteProgress,
};
use crate::runtime;

/// The least time between two progress reports of a transfer (~15 Hz).
const PROGRESS_EVERY: Duration = Duration::from_millis(66);

/// What a finished transport produced.
#[derive(Debug, Clone)]
pub enum TransferDone {
    Cloned(PathBuf),
    Fetched(FetchOutcome),
    Pulled(PullOutcome),
    /// A push of `branch` (`None`: the current one).
    Pushed { outcome: PushOutcome, branch: Option<String> },
    /// A tag was pushed: (tag, remote).
    PushedTag { tag: String, remote: String },
}

/// A tick from a streaming transport.
#[derive(Debug, Clone)]
pub enum TransferEvent {
    Progress(RemoteProgress),
    /// The transport needs credentials; it is paused until `answer` is called.
    Credentials(CredentialAsk),
    Done(Result<TransferDone, GitError>),
}

/// The user's reply: the credential, and whether to remember it.
type CredentialReply = Option<(Credential, bool)>;

/// A credential question for the UI. The transport thread blocks until
/// `answer` is called; dropping every clone unanswered counts as a cancel.
#[derive(Clone)]
pub struct CredentialAsk {
    pub request: CredentialRequest,
    reply: Arc<Mutex<Option<std::sync::mpsc::Sender<CredentialReply>>>>,
}

impl CredentialAsk {
    /// Resume the transport. `None` cancels; only the first answer counts.
    pub fn answer(&self, reply: CredentialReply) {
        if let Some(tx) = self.reply.lock().ok().and_then(|mut r| r.take()) {
            let _ = tx.send(reply);
        }
    }

    #[cfg(test)]
    pub(crate) fn new_for_test(request: CredentialRequest, tx: std::sync::mpsc::Sender<CredentialReply>) -> Self {
        CredentialAsk { request, reply: Arc::new(Mutex::new(Some(tx))) }
    }
}

impl std::fmt::Debug for CredentialAsk {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("CredentialAsk").field("request", &self.request).finish()
    }
}

/// A remembered answer for `request` from the OS keychain.
fn stored_credential(request: &CredentialRequest) -> Option<Credential> {
    let key = request.key();
    match request {
        CredentialRequest::UserPass { username, .. } => {
            let (user, password) = auth::load_git_credentials(&key)?;
            // A URL that names a user only matches credentials for that user.
            if username.as_ref().is_some_and(|u| *u != user) {
                return None;
            }
            Some(Credential::UserPass { username: user, password })
        }
        CredentialRequest::SshPassphrase { .. } => {
            auth::load_passphrase(&key).map(Credential::Passphrase)
        }
    }
}

/// Drop a remembered answer that the server turned down.
fn forget(request: &CredentialRequest) {
    let key = request.key();
    let _ = match request {
        CredentialRequest::UserPass { .. } => auth::delete_git_credentials(&key),
        CredentialRequest::SshPassphrase { .. } => auth::delete_passphrase(&key),
    };
}

fn remember(request: &CredentialRequest, credential: &Credential) {
    let key = request.key();
    let _ = match credential {
        Credential::UserPass { username, password } => {
            auth::store_git_credentials(&key, username, password)
        }
        Credential::Passphrase(passphrase) => auth::store_passphrase(&key, passphrase),
    };
}

/// Non-interactive prompt for bulk operations (many repos at once can't each
/// pop a dialog): remembered credentials only, each tried once.
pub fn stored_prompt() -> CredentialPrompt {
    let tried = Mutex::new(HashSet::new());
    Arc::new(move |request| {
        if !tried.lock().ok()?.insert(request.key()) {
            return None;
        }
        stored_credential(&request)
    })
}

/// Lets progress reports through at most every `PROGRESS_EVERY`, and always the first of a newly finished phase.
#[derive(Default)]
struct Throttle {
    sent_at: Option<Instant>,
    phases: u8,
}

impl Throttle {
    fn admit(&mut self, p: &RemoteProgress, now: Instant) -> bool {
        let phases = finished_phases(p).unwrap_or(self.phases);
        if phases == self.phases && self.sent_at.is_some_and(|t| now.duration_since(t) < PROGRESS_EVERY) {
            return false;
        }
        self.sent_at = Some(now);
        self.phases = phases;
        true
    }
}

/// The phases `p` reports finished (bit 0: all received or pushed, bit 1: all indexed); `None` for sideband text.
fn finished_phases(p: &RemoteProgress) -> Option<u8> {
    Some(match *p {
        RemoteProgress::Sideband(_) => return None,
        RemoteProgress::Transfer { received_objects, indexed_objects, total_objects, .. } if total_objects > 0 => {
            u8::from(received_objects == total_objects) | (u8::from(indexed_objects == total_objects) << 1)
        }
        RemoteProgress::Push { current, total, .. } if total > 0 => u8::from(current == total),
        _ => 0,
    })
}

/// Bridge a blocking transport into an async event stream.
fn transfer<W>(work: W) -> impl Stream<Item = TransferEvent>
where
    W: FnOnce(&dyn Fn(RemoteProgress), &CredentialPrompt) -> Result<TransferDone, GitError>
        + Send
        + 'static,
{
    runtime::channel(64, move |mut output: futures::channel::mpsc::Sender<TransferEvent>| async move {
        let (tx, mut rx) = unbounded_channel::<TransferEvent>();

        std::thread::spawn(move || {
            // libgit2 reports per object and each report makes front ends re-read the state: see Throttle.
            let tx_progress = tx.clone();
            let throttle = Mutex::new(Throttle::default());
            let sink = move |p: RemoteProgress| {
                if throttle.lock().is_ok_and(|mut t| !t.admit(&p, Instant::now())) {
                    return;
                }
                let _ = tx_progress.send(TransferEvent::Progress(p));
            };

            // Remembered credentials are tried once per host/key; after that
            // (or when none are stored) the UI is asked. Answers marked
            // "remember" are only saved once the operation succeeds.
            let to_remember = Arc::new(Mutex::new(Vec::new()));
            let prompt: CredentialPrompt = {
                let tx = tx.clone();
                let tried = Mutex::new(HashSet::new());
                let served_stored = Mutex::new(HashSet::new());
                let to_remember = to_remember.clone();
                Arc::new(move |request: CredentialRequest| {
                    let key = request.key();
                    if tried.lock().ok()?.insert(key.clone()) {
                        if let Some(stored) = stored_credential(&request) {
                            served_stored.lock().ok()?.insert(key);
                            return Some(stored);
                        }
                    } else if served_stored.lock().ok()?.remove(&key) {
                        // Asked again for the same host/key: the remembered answer was rejected.
                        forget(&request);
                    }
                    let (reply_tx, reply_rx) = std::sync::mpsc::channel();
                    let ask = CredentialAsk {
                        request: request.clone(),
                        reply: Arc::new(Mutex::new(Some(reply_tx))),
                    };
                    tx.send(TransferEvent::Credentials(ask)).ok()?;
                    let (credential, keep) = reply_rx.recv().ok()??;
                    if keep && let Ok(mut pending) = to_remember.lock() {
                        pending.push((request, credential.clone()));
                    }
                    Some(credential)
                })
            };

            let closed = tx.clone();
            let result = remote::cancellable(move || closed.is_closed(), || work(&sink, &prompt));
            if result.is_ok()
                && let Ok(pending) = to_remember.lock()
            {
                for (request, credential) in pending.iter() {
                    remember(request, credential);
                }
            }
            // Dropping `tx` after this closes the channel and ends the stream.
            let _ = tx.send(TransferEvent::Done(result));
        });

        while let Some(ev) = rx.recv().await {
            let _ = output.send(ev).await;
        }
    })
}

/// Clone `url` into `dest`, streaming progress.
pub fn clone_op(url: String, dest: PathBuf) -> impl Stream<Item = TransferEvent> {
    transfer(move |sink, prompt| {
        remote::clone(&url, &dest, sink, prompt).map(TransferDone::Cloned)
    })
}

/// Fetch from a remote, streaming progress.
pub fn fetch_op(path: PathBuf, remote: Option<String>, prune: bool) -> impl Stream<Item = TransferEvent> {
    transfer(move |sink, prompt| {
        remote::fetch(&path, remote.as_deref(), prune, sink, prompt).map(TransferDone::Fetched)
    })
}

/// Fetch + fast-forward a branch (default: the current one), streaming progress.
pub fn pull_op(
    path: PathBuf,
    remote: Option<String>,
    branch: Option<String>,
    prune: bool,
) -> impl Stream<Item = TransferEvent> {
    transfer(move |sink, prompt| {
        remote::pull(&path, remote.as_deref(), branch.as_deref(), prune, sink, prompt).map(TransferDone::Pulled)
    })
}

/// Push a branch to a remote (`force`: overwrite what was last fetched), streaming progress.
pub fn push_op(
    path: PathBuf,
    remote: Option<String>,
    branch: Option<String>,
    force: bool,
) -> impl Stream<Item = TransferEvent> {
    transfer(move |sink, prompt| {
        remote::push(&path, remote.as_deref(), branch.as_deref(), force, sink, prompt)
            .map(|outcome| TransferDone::Pushed { outcome, branch })
    })
}

/// Push one tag to a remote, streaming progress.
pub fn push_tag_op(path: PathBuf, remote: Option<String>, tag: String) -> impl Stream<Item = TransferEvent> {
    transfer(move |sink, prompt| {
        remote::push_tag(&path, remote.as_deref(), &tag, sink, prompt)
            .map(|remote| TransferDone::PushedTag { tag, remote })
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn transfer(received: usize, indexed: usize) -> RemoteProgress {
        RemoteProgress::Transfer { received_objects: received, total_objects: 10, indexed_objects: indexed, received_bytes: 0 }
    }

    #[test]
    fn only_the_first_report_of_a_finished_phase_skips_the_throttle() {
        let mut throttle = Throttle::default();
        let now = Instant::now();
        assert!(throttle.admit(&transfer(1, 0), now));
        assert!(!throttle.admit(&transfer(2, 0), now));
        // Everything received: shown at once, then indexing is throttled again.
        assert!(throttle.admit(&transfer(10, 0), now));
        assert!(!throttle.admit(&transfer(10, 3), now));
        assert!(!throttle.admit(&RemoteProgress::Sideband("remote: hi".into()), now));
        assert!(!throttle.admit(&transfer(10, 4), now));
        assert!(throttle.admit(&transfer(10, 10), now));
        assert!(throttle.admit(&transfer(10, 10), now + PROGRESS_EVERY));
    }
}

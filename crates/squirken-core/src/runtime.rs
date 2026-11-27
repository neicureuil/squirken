//! Toolkit-neutral async plumbing. `git2` is blocking and must never run on a
//! UI thread, so every git call is wrapped in one of these:
//!
//!   * `try_blocking()` → a future resolved on tokio's blocking pool;
//!   * `channel()` → a stream fed by a producer future, used by the transport
//!     bridge (`crate::transfer`) and the filesystem watcher.
//!
//! Both need a tokio runtime to be polled on (the FFI driver's own).

use std::future::Future;

use futures::channel::mpsc;
use futures::{Stream, StreamExt, stream};

/// Run a blocking closure on tokio's blocking pool; a panic (or a runtime
/// shutting down) comes back as an error message.
pub async fn try_blocking<T, F>(f: F) -> Result<T, String>
where
    T: Send + 'static,
    F: FnOnce() -> T + Send + 'static,
{
    tokio::task::spawn_blocking(f).await.map_err(|e| {
        if !e.is_panic() {
            return format!("git worker task failed: {e}");
        }
        let payload = e.into_panic();
        let text = payload
            .downcast_ref::<&str>()
            .map(|s| s.to_string())
            .or_else(|| payload.downcast_ref::<String>().cloned())
            .unwrap_or_else(|| "unknown panic".into());
        format!("git worker panicked: {text}")
    })
}

/// A stream of whatever `producer` sends; it ends once the producer returns
/// and every sender is dropped. The producer only starts when the stream is
/// first polled.
pub fn channel<T, F, Fut>(size: usize, producer: F) -> impl Stream<Item = T> + Send + 'static
where
    T: Send + 'static,
    F: FnOnce(mpsc::Sender<T>) -> Fut,
    Fut: Future<Output = ()> + Send + 'static,
{
    let (sender, receiver) = mpsc::channel(size);
    let runner = stream::once(producer(sender)).filter_map(|()| async { None });
    stream::select(receiver, runner)
}

#[cfg(test)]
mod tests {
    use futures::SinkExt;

    use super::*;

    #[tokio::test]
    async fn channel_yields_everything_then_ends() {
        let items: Vec<u32> = channel(2, |mut tx| async move {
            for i in 0..5 {
                tx.send(i).await.unwrap();
            }
        })
        .collect()
        .await;
        assert_eq!(items, vec![0, 1, 2, 3, 4]);
    }

    #[tokio::test]
    async fn try_blocking_returns_the_value() {
        assert_eq!(try_blocking(|| 40 + 2).await, Ok(42));
    }

    #[tokio::test]
    async fn try_blocking_reports_a_panic() {
        let err = try_blocking(|| -> u32 { panic!("boom") }).await.unwrap_err();
        assert!(err.contains("boom"), "{err}");
    }
}

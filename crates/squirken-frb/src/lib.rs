//! flutter_rust_bridge bindings of the Squirken core, for the Flutter front
//! end (`apps/flutter`).
//!
//! The driver (`squirken_ffi::SquirkenCore`: the tokio runtime, effects, the
//! watcher, credential bookkeeping) and the records (`squirken_ffi::model`,
//! `squirken_ffi::command`) are reused as they are; `api` only adapts the
//! listener callbacks into a Dart stream. Regenerate the Dart side with
//! `flutter_rust_bridge_codegen generate` from `apps/flutter`.

pub mod api;
mod frb_generated;

use std::sync::Mutex;

use squirken_ffi::{CoreListener, FfiEvent};

use crate::api::CoreSignal;
use crate::frb_generated::StreamSink;

/// Where the driver's callbacks (on runtime threads, never while the core is
/// locked) go: buffered until Dart subscribes (`CoreHandle::signals`) — the
/// core starts working, and reporting, as soon as it is built — then
/// forwarded to the stream. Lives outside `api` so the codegen leaves it alone.
#[derive(Default)]
pub(crate) struct Forward(Mutex<Outlet>);

#[derive(Default)]
struct Outlet {
    sink: Option<StreamSink<CoreSignal>>,
    pending: Vec<CoreSignal>,
}

impl Forward {
    /// Attach (or replace) the Dart stream and flush what arrived before it.
    pub(crate) fn attach(&self, sink: StreamSink<CoreSignal>) {
        let mut outlet = self.0.lock().unwrap_or_else(|e| e.into_inner());
        for signal in std::mem::take(&mut outlet.pending) {
            let _ = sink.add(signal);
        }
        outlet.sink = Some(sink);
    }

    fn push(&self, signal: CoreSignal) {
        let mut outlet = self.0.lock().unwrap_or_else(|e| e.into_inner());
        match &outlet.sink {
            Some(sink) => {
                let _ = sink.add(signal);
            }
            None => outlet.pending.push(signal),
        }
    }
}

impl CoreListener for Forward {
    fn on_change(&self, revision: u64, graph_rev: u64, diff_rev: u64) {
        self.push(CoreSignal::Change { revision, graph_rev, diff_rev });
    }

    fn on_event(&self, event: FfiEvent) {
        self.push(CoreSignal::Event(event));
    }
}

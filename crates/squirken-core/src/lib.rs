//! Squirken core — everything that is not drawing pixels.
//!
//!   git/        blocking libgit2 wrappers, UI-agnostic and unit-tested
//!   controller  the headless controller (`Core`): domain state + orchestration
//!   runtime     toolkit-neutral async plumbing (blocking pool, channel streams)
//!   transfer    streaming transports (clone/fetch/pull/push) + credential prompts
//!   watcher     filesystem watcher for the open repository
//!   update      self-update from the GitHub releases
//!   settings    JSON config (workspaces, recents, identity, front-end prefs)
//!   auth        OS keychain for secrets
//!   forge       provider-agnostic hosting types (GitHub, Gitea, Azure DevOps)
//!   github      octocrab discovery (async)
//!   gitea       Gitea REST discovery (async)
//!   azure       Azure DevOps REST discovery (async)
//!   pulls       pull requests on the open repository's forge (async)
//!   actions     CI workflows and their runs on the open repository's forge (async)
//!   syntax      syntax token classes for the diff view (no colors)
//!   design      design tokens shared by every front end (lane colors…)
//!
//! Nothing here depends on a UI toolkit, so any front end (the iced app, a
//! native macOS app over FFI) drives the same code.

pub mod actions;
pub mod auth;
pub mod azure;
pub mod controller;
pub mod design;
pub mod forge;
pub mod git;
pub mod gitea;
pub mod github;
pub mod pulls;
pub mod runtime;
pub mod settings;
pub mod syntax;
pub mod transfer;
pub mod update;
pub mod watcher;

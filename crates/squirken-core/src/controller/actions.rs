//! The open repository's CI workflows: their listing, the latest runs and their jobs, and what can be done to them.

use std::future::Future;
use std::sync::Arc;

use crate::actions;
use crate::forge::Target;

use super::command::{Command, Finished};
use super::{Core, Effect};

impl Core {
    pub(super) fn actions_command(&mut self, command: Command) {
        match command {
            Command::RefreshActions { workflows } => self.list_actions(workflows),
            Command::SelectRun(id) => self.select_run(id),
            Command::DispatchWorkflow { workflow, reference, inputs } => {
                let workflows = self.state.actions.as_ref().map(|a| a.workflows.clone()).unwrap_or_default();
                let Some(found) = workflows.iter().find(|w| w.id == workflow) else { return };
                if !found.dispatchable {
                    self.notify_error(format!("{} can't be run by hand.", found.name));
                    return;
                }
                let value = |name: &str| inputs.iter().find(|(n, _)| n == name).map(|(_, v)| v.trim());
                let missing = found.inputs.iter().find(|i| i.required && value(&i.name).is_none_or(str::is_empty));
                if let Some(input) = missing {
                    self.notify_error(format!("Fill in {} first.", input.name));
                    return;
                }
                if reference.trim().is_empty() {
                    self.notify_error("Choose a branch or tag to run the workflow on.".into());
                    return;
                }
                let name = found.name.clone();
                let on = actions::ref_label(&reference);
                let (done, failed) = (format!("Started {name} on {on}"), format!("Couldn't start {name}"));
                self.ci_action(done, failed, |t| actions::dispatch(t, workflow, reference, inputs));
            }
            Command::RerunRun { id, failed_only } => {
                let run = self.run_label(id);
                self.ci_action(format!("Re-running {run}"), format!("Couldn't re-run {run}"), move |t| {
                    actions::rerun(t, id, failed_only)
                });
            }
            Command::CancelRun(id) => {
                let run = self.run_label(id);
                self.ci_action(format!("Cancelling {run}"), format!("Couldn't cancel {run}"), move |t| {
                    actions::cancel(t, id)
                });
            }
            _ => unreachable!("not an actions command"),
        }
    }

    pub(super) fn actions_done(&mut self, done: Finished) {
        self.forget_refused_token(&done);
        match done {
            Finished::WorkflowsListed { generation, .. }
            | Finished::RunsListed { generation, .. }
            | Finished::RunLoaded { generation, .. }
            | Finished::ActionsActed { generation, .. }
                if generation != self.internal.forge_gen => {}
            Finished::WorkflowsListed { seq, result, .. } => {
                let Some(actions) = self.state.actions.as_mut() else { return };
                actions.listings = actions.listings.saturating_sub(1);
                self.state.actions_rev += 1;
                // Overtaken by a listing asked since: it alone counts.
                if seq != self.internal.workflows_seq {
                    return;
                }
                match result {
                    Ok(list) => actions.workflows = Arc::new(list),
                    Err(e) => self.notify_error(format!("Couldn't load the workflows: {e}")),
                }
            }
            Finished::RunsListed { seq, result, .. } => {
                let Some(actions) = self.state.actions.as_mut() else { return };
                actions.listings = actions.listings.saturating_sub(1);
                self.state.actions_rev += 1;
                if seq != self.internal.runs_seq {
                    return;
                }
                match result {
                    Ok(list) => actions.runs = Arc::new(list),
                    Err(e) => self.notify_error(format!("Couldn't load the runs: {e}")),
                }
            }
            Finished::RunLoaded { id, result, .. } => {
                let Some(actions) = self.state.actions.as_mut().filter(|a| a.selected == Some(id)) else { return };
                match result {
                    Ok(detail) => actions.detail = Some(Arc::new(*detail)),
                    Err(e) => self.notify_error(format!("Couldn't load run {id}: {e}")),
                }
                self.state.run_rev += 1;
            }
            Finished::ActionsActed { done, failed, result, .. } => {
                if let Some(actions) = self.state.actions.as_mut() {
                    actions.acting = false;
                    self.state.actions_rev += 1;
                }
                match result {
                    Ok(()) => {
                        self.notify_success(done);
                        self.list_actions(false);
                    }
                    Err(e) => self.notify_error(format!("{failed}: {e}")),
                }
            }
            _ => unreachable!("not an actions completion"),
        }
    }

    /// List the latest runs (and the workflows when `workflows`), and re-read the run shown.
    fn list_actions(&mut self, workflows: bool) {
        // Unlinked: nothing to list, and nothing to say (forge_target would).
        if self.state.actions.is_none() {
            return;
        }
        let Some(target) = self.forge_target() else { return };
        let generation = self.internal.forge_gen;
        if let Some(actions) = self.state.actions.as_mut() {
            actions.listings += 1 + u32::from(workflows);
        }
        self.state.actions_rev += 1;
        if workflows {
            let target = target.clone();
            self.internal.workflows_seq += 1;
            let seq = self.internal.workflows_seq;
            self.spawn(Effect::future(async move {
                Finished::WorkflowsListed { generation, seq, result: actions::workflows(target).await }.into()
            }));
        }
        self.internal.runs_seq += 1;
        let seq = self.internal.runs_seq;
        self.spawn(Effect::future(async move {
            Finished::RunsListed { generation, seq, result: actions::runs(target).await }.into()
        }));
        let shown = self.state.actions.as_ref().and_then(|a| a.selected);
        if shown.is_some() {
            self.select_run(shown);
        }
    }

    /// Show run `id`'s jobs (re-read when it already is).
    fn select_run(&mut self, id: Option<u64>) {
        let Some(actions) = self.state.actions.as_mut() else { return };
        if actions.selected != id {
            actions.selected = id;
            actions.detail = None;
        }
        self.state.run_rev += 1;
        let Some(id) = id else { return };
        let Some(target) = self.forge_target() else { return };
        let generation = self.internal.forge_gen;
        self.spawn(Effect::future(async move {
            let result = actions::run_detail(target, id).await.map(Box::new);
            Finished::RunLoaded { generation, id, result }.into()
        }));
    }

    /// A run as a notice names it: `CI #12`.
    fn run_label(&self, id: u64) -> String {
        let run = self.state.actions.as_ref().and_then(|a| a.runs.iter().find(|r| r.id == id));
        run.map_or_else(|| format!("run {id}"), |r| format!("{} #{}", r.workflow, r.number))
    }

    /// Run an action on the forge; `done` / `failed` are its notices (re-listed on success).
    fn ci_action<F, Fut>(&mut self, done: String, failed: String, act: F)
    where
        F: FnOnce(Target) -> Fut,
        Fut: Future<Output = Result<(), String>> + Send + 'static,
    {
        let Some(target) = self.forge_target() else { return };
        if let Some(actions) = self.state.actions.as_mut() {
            actions.acting = true;
        }
        self.state.actions_rev += 1;
        let generation = self.internal.forge_gen;
        let work = act(target);
        self.spawn(Effect::future(async move {
            Finished::ActionsActed { generation, done, failed, result: work.await }.into()
        }));
    }
}

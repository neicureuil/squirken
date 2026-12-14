part of '../sheets.dart';

// MARK: - Confirmations

/// Dismiss the confirmation as "No" (a discard-edits question keeps editing).
void dismissConfirm(AppModel model) {
  if (model.confirm is DiscardEditsConfirm) model.keepEditing();
  model.openConfirm(null);
}

/// The button that abandons `op`.
String abortLabel(FfiOperation op) => switch (op) {
      FfiOperation_Merge() => tr('Abort merge'),
      FfiOperation_CherryPick() || FfiOperation_Rebase(picks: true) => tr('Abort cherry-pick'),
      FfiOperation_Revert() => tr('Abort revert'),
      FfiOperation_Rebase() => tr('Abort rebase'),
      FfiOperation_Conflicts() => tr('Abort'),
    };

/// What would conflict, for `ResolveConflictsConfirm`.
String _conflictCause(FfiConflictOp op) => switch (op) {
      FfiConflictOp_Merge(:final rev) => tr('Merging “%@” conflicts with your branch.', [rev]),
      FfiConflictOp_CherryPick(:final oid) => tr('Cherry-picking %@ conflicts with HEAD.', [shortSha(oid)]),
      FfiConflictOp_CherryPickCommits(:final oids) =>
        tr('Cherry-picking these %lld commits conflicts with HEAD.', [oids.length]),
      FfiConflictOp_Revert(:final oid) => tr('Reverting %@ conflicts with later changes.', [shortSha(oid)]),
      FfiConflictOp_Rebase() => tr('A commit of the rebase conflicts with the ones before it.'),
      FfiConflictOp_ApplyStash(:final index) => tr('stash@{%u} conflicts with the current commit.', [index]),
    };

/// Destructive actions and the core's questions, as an alert.
class ConfirmHost extends StatefulWidget {
  const ConfirmHost({super.key, required this.confirm});
  final Confirm confirm;

  @override
  State<ConfirmHost> createState() => _ConfirmHostState();
}

class _ConfirmHostState extends State<ConfirmHost> {
  final _focus = FocusNode(debugLabel: 'Confirm');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _run(AppModel model, Confirm confirm) {
    model.openConfirm(null);
    switch (confirm) {
      case DeleteBranchConfirm(:final name):
        model.send(FfiCommand.deleteBranch(name: name));
      case DeleteTagConfirm(:final name):
        model.send(FfiCommand.deleteTag(name: name));
      case DropStashConfirm(:final index, :final oid):
        model.send(FfiCommand.dropStash(index: index, oid: oid));
      case AbortConfirm():
        model.send(const FfiCommand.abort());
      case ResolveConflictsConfirm(:final op):
        model.send(FfiCommand.resolveConflicts(op: op));
      case DeleteWorkspaceConfirm(:final index):
        model.send(FfiCommand.deleteWorkspace(index: index));
      case DiscardFileConfirm(:final path):
        model.send(FfiCommand.discardFile(path: path));
      case DiscardFilesConfirm(:final paths):
        for (final path in paths) {
          model.send(FfiCommand.discardFile(path: path));
        }
      case DiscardHunkConfirm(:final index, :final header):
        model.send(FfiCommand.applyHunk(index: index, header: header, op: FfiHunkOp.discard));
      case DiscardEditsConfirm():
        model.discardEditsAndContinue();
      case AutoStashConfirm(:final target):
        model.send(FfiCommand.autoStash(target: target));
      case ForcePushConfirm(:final branch):
        model.send(FfiCommand.forcePush(branch: branch));
      case ClosePullConfirm(:final number):
        model.send(FfiCommand.closePull(number: number));
    }
  }

  static String _title(Confirm c) => switch (c) {
        DeleteBranchConfirm(:final name) => tr('Delete branch “%@”?', [name]),
        DeleteTagConfirm(:final name) => tr('Delete tag “%@”?', [name]),
        DropStashConfirm(:final index) => tr('Drop stash@{%u}?', [index]),
        AbortConfirm(op: FfiOperation_Merge()) => tr('Abort the merge?'),
        AbortConfirm(op: FfiOperation_CherryPick() || FfiOperation_Rebase(picks: true)) => tr('Abort the cherry-pick?'),
        AbortConfirm(op: FfiOperation_Revert()) => tr('Abort the revert?'),
        AbortConfirm(op: FfiOperation_Rebase()) => tr('Abort the rebase?'),
        AbortConfirm(op: FfiOperation_Conflicts()) => tr('Abort'),
        ResolveConflictsConfirm(:final files) =>
          files == 1 ? tr('Conflicts in 1 file') : tr('Conflicts in %lld files', [files]),
        DeleteWorkspaceConfirm(:final name) => tr('Delete workspace “%@”?', [name]),
        DiscardFileConfirm() || DiscardFilesConfirm() => tr('Discard changes?'),
        DiscardHunkConfirm() => tr('Discard this hunk?'),
        DiscardEditsConfirm() => tr('Discard unsaved edits?'),
        AutoStashConfirm(target: FfiAutoStashTarget_Branch(:final name)) => tr('Switch to “%@”?', [name]),
        AutoStashConfirm(target: FfiAutoStashTarget_Commit()) => tr('Check out this commit?'),
        ForcePushConfirm(:final branch?) => tr('Force push %@?', [branch]),
        ForcePushConfirm() => tr('Force push the branch?'),
        ClosePullConfirm(:final number) => tr('Close pull request #%@?', [number]),
      };

  static String _message(Confirm c) => switch (c) {
        DeleteBranchConfirm() =>
          tr('The branch is deleted locally. Its commits stay reachable from other refs (or the reflog).'),
        DeleteTagConfirm() => tr('The tag is deleted locally.'),
        DropStashConfirm() => tr("The stashed changes are deleted. This can't be undone."),
        AbortConfirm(op: FfiOperation_Merge()) =>
          tr('Your working tree goes back to how it was before the merge, and the prepared message is dropped.'),
        AbortConfirm(op: FfiOperation_Rebase(picks: true, :final branch)) =>
          tr('“%@” goes back to how it was before the cherry-pick, with your local changes.', [branch]),
        AbortConfirm(op: FfiOperation_Rebase(:final branch)) =>
          tr('“%@” goes back to how it was before the rebase, with your local changes.', [branch]),
        AbortConfirm() =>
          tr('Your working tree goes back to how it was before, and the prepared message is dropped.'),
        ResolveConflictsConfirm(:final op) => '${_conflictCause(op)} ${tr('Nothing has changed yet: stop on the conflicts to resolve them, or cancel.')}',
        DeleteWorkspaceConfirm() => tr('The workspace is removed from Squirken. Its repositories stay on disk.'),
        DiscardFileConfirm(:final path) =>
          tr("Your uncommitted changes to “%@” will be lost. This can't be undone.", [path]),
        DiscardFilesConfirm(:final paths) =>
          tr("Your uncommitted changes to %lld files will be lost. This can't be undone.", [paths.length]),
        DiscardHunkConfirm() =>
          tr("These unstaged lines go back to how they are in the index. This can't be undone."),
        DiscardEditsConfirm(:final path) => tr(
            "Your edits to “%@” haven't been saved. Keep editing to save them, or discard them and continue.", [path]),
        AutoStashConfirm() =>
          tr('It would overwrite your uncommitted changes. Squirken can stash them, check out, then restore them.'),
        ForcePushConfirm() => tr(
            'The remote has commits this branch no longer has (history was rewritten). Forcing replaces them — unless someone pushed since your last fetch.'),
        ClosePullConfirm() => tr('It is closed without being merged. It can be reopened on the forge.'),
      };

  static String _action(Confirm c) => switch (c) {
        DeleteBranchConfirm() || DeleteTagConfirm() || DeleteWorkspaceConfirm() => tr('Delete'),
        DropStashConfirm() => tr('Drop'),
        AbortConfirm(:final op) => abortLabel(op),
        ResolveConflictsConfirm() => tr('Resolve conflicts'),
        DiscardFileConfirm() || DiscardFilesConfirm() || DiscardHunkConfirm() || DiscardEditsConfirm() => tr('Discard'),
        AutoStashConfirm() => tr('Stash & continue'),
        ForcePushConfirm() => tr('Force push'),
        ClosePullConfirm() => tr('Close'),
      };

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final confirm = widget.confirm;
    final destructive = confirm is! AutoStashConfirm && confirm is! ResolveConflictsConfirm;
    final scheme = Theme.of(context).colorScheme;
    void cancel() => dismissConfirm(model);
    void run() => _run(model, confirm);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): cancel,
        // Return answers only a non-destructive question.
        if (!destructive) const SingleActivator(LogicalKeyboardKey.enter): run,
      },
      child: Focus(
        focusNode: _focus,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconTile(_icon(confirm), color: destructive ? Palette.remove : accent(context), size: 40),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_title(confirm),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3, color: scheme.onSurface)),
                      const SizedBox(height: 6),
                      Text(_message(confirm), style: TextStyle(fontSize: 13, height: 1.45, color: secondary(context))),
                    ]),
                  ),
                ]),
              ),
              ModalFooter(children: [
                ModalButton(confirm is DiscardEditsConfirm ? tr('Keep editing') : tr('Cancel'), onPressed: cancel),
                destructive
                    ? ModalButton.destructive(_action(confirm), onPressed: run)
                    : ModalButton.primary(_action(confirm), onPressed: run),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(Confirm c) => switch (c) {
        DeleteBranchConfirm() || DeleteTagConfirm() || DeleteWorkspaceConfirm() || DropStashConfirm() =>
          Icons.delete_outline,
        DiscardFileConfirm() || DiscardFilesConfirm() || DiscardHunkConfirm() || DiscardEditsConfirm() => Icons.undo,
        AbortConfirm() => Icons.merge,
        ResolveConflictsConfirm() => Icons.call_merge,
        AutoStashConfirm() => Icons.archive_outlined,
        ForcePushConfirm() => Icons.warning_amber_rounded,
        ClosePullConfirm() => Icons.block,
      };
}

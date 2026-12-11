/// UI-only state types (views, sheets, confirmations).
library;

import '../bridge.dart';
import '../l10n/l10n.dart';

enum OverviewFilter {
  all('All'),
  changed('Changed'),
  behind('Behind'),
  blocked('Conflicts');

  const OverviewFilter(this.key);
  final String key;

  String get label => tr(key);

  bool matches(FfiRepoSummary s) => switch (this) {
        all => true,
        changed => s.changes > 0,
        behind => s.behind > 0,
        blocked => s.blocked,
      };
}

/// What the overview shows: the repository table, or every repository's
/// changes in progress side by side.
enum OverviewMode {
  repositories('Repositories'),
  changes('Changes');

  const OverviewMode(this.key);
  final String key;

  String get label => tr(key);
}

/// The commit graph's optional columns (the graph and the message always
/// show).
enum GraphColumn {
  author,
  date,
  sha;

  String get label => switch (this) {
        author => tr('Author'),
        date => tr('When'),
        sha => 'SHA',
      };
}

enum DiffLayout {
  sideBySide('Split'),
  inline('Unified');

  const DiffLayout(this.key);
  final String key;
  String get label => tr(key);

  FfiDiffLayout get ffi =>
      this == sideBySide ? FfiDiffLayout.sideBySide : FfiDiffLayout.unified;
}

enum SettingsTab {
  general('General'),
  identity('Identity'),
  appearance('Appearance'),
  integrations('Integrations');

  const SettingsTab(this.key);
  final String key;
  String get label => tr(key);
}

/// Which sheet (dialog) is up: a form or the rebase editor.
sealed class Sheet {
  const Sheet();
}

class NewBranchSheet extends Sheet {
  const NewBranchSheet({this.target});
  final String? target;
}

class NewTagSheet extends Sheet {
  const NewTagSheet({this.target});
  final String? target;
}

class NewStashSheet extends Sheet {
  const NewStashSheet();
}

/// A worktree on `branch` (an existing one), or on a new branch from `from`.
class NewWorktreeSheet extends Sheet {
  const NewWorktreeSheet({this.branch, this.from});
  final String? branch;
  final String? from;
}

class RemoveWorktreeSheet extends Sheet {
  const RemoveWorktreeSheet(this.worktree);
  final FfiWorktree worktree;
}

class ResetSheet extends Sheet {
  const ResetSheet(this.oid);
  final String oid;
}

class NewWorkspaceSheet extends Sheet {
  const NewWorkspaceSheet();
}

class WorkspaceSettingsSheet extends Sheet {
  const WorkspaceSettingsSheet(this.index);
  final int index;
}

class CloneSheet extends Sheet {
  const CloneSheet();
}

class RebaseSheet extends Sheet {
  const RebaseSheet();
}

class CredentialsSheet extends Sheet {
  const CredentialsSheet({required this.target, required this.ssh, this.username});
  final String target;
  final bool ssh;
  final String? username;
}

/// Open a pull request from `source` (else the current branch).
class CreatePullSheet extends Sheet {
  const CreatePullSheet({this.source});
  final String? source;
}

class MergePullSheet extends Sheet {
  const MergePullSheet(this.pull);
  final FfiPullRequest pull;
}

class ReviewPullSheet extends Sheet {
  const ReviewPullSheet(this.pull);
  final FfiPullRequest pull;
}

/// Run a workflow by hand (`workflow`: its id, else the first that can be).
class RunWorkflowSheet extends Sheet {
  const RunWorkflowSheet({this.workflow});
  final String? workflow;
}

/// The Settings window (a sheet here: Flutter desktop has one window).
class SettingsSheet extends Sheet {
  const SettingsSheet();
}

/// A newer release is available (`snap.update.release`).
class UpdateSheet extends Sheet {
  const UpdateSheet();
}

/// A yes/no question before something destructive (or one the core asks).
sealed class Confirm {
  const Confirm();
}

class DeleteBranchConfirm extends Confirm {
  const DeleteBranchConfirm(this.name);
  final String name;
}

class DeleteTagConfirm extends Confirm {
  const DeleteTagConfirm(this.name);
  final String name;
}

class DropStashConfirm extends Confirm {
  const DropStashConfirm({required this.index, required this.oid});
  final int index;
  final String oid;
}

/// Abandon the operation in progress.
class AbortConfirm extends Confirm {
  const AbortConfirm(this.op);
  final FfiOperation op;
}

/// `op` would conflict in `files` files: stop on them to resolve, or leave everything as it is.
class ResolveConflictsConfirm extends Confirm {
  const ResolveConflictsConfirm(this.op, this.files);
  final FfiConflictOp op;
  final int files;
}

class DeleteWorkspaceConfirm extends Confirm {
  const DeleteWorkspaceConfirm(this.index, this.name);
  final int index;
  final String name;
}

class DiscardFileConfirm extends Confirm {
  const DiscardFileConfirm(this.path);
  final String path;
}

/// Discard the changes of several files at once (the picked files).
class DiscardFilesConfirm extends Confirm {
  const DiscardFilesConfirm(this.paths);
  final List<String> paths;
}

class DiscardHunkConfirm extends Confirm {
  const DiscardHunkConfirm({required this.index, required this.header});
  final int index;
  final String header;
}

class DiscardEditsConfirm extends Confirm {
  const DiscardEditsConfirm(this.path);
  final String path;
}

class AutoStashConfirm extends Confirm {
  const AutoStashConfirm(this.target);
  final FfiAutoStashTarget target;
}

class ClosePullConfirm extends Confirm {
  const ClosePullConfirm(this.number);
  final int number;
}

class ForcePushConfirm extends Confirm {
  const ForcePushConfirm(this.branch);
  final String? branch;
}

class Toast {
  const Toast({required this.id, required this.kind, required this.text});
  final int id;
  final FfiNoticeKind kind;
  final String text;
}

extension FfiDiffRequestPath on FfiDiffRequest {
  String get path => switch (this) {
        FfiDiffRequest_Unstaged(:final path) => path,
        FfiDiffRequest_Staged(:final path) => path,
        FfiDiffRequest_Commit(:final path) => path,
      };
}

/// Which list the navigation keys drive.
enum KeyPane { graph, files }

/// One file of the changes in progress, as the inspector's single list shows
/// it: its staged side, its unstaged side, or both (partly staged).
class ChangeItem {
  const ChangeItem(this.path, {this.staged, this.unstaged});
  final String path;
  final FfiStatusEntry? staged;
  final FfiStatusEntry? unstaged;

  FfiChangeKind get change => (unstaged ?? staged)!.change;

  bool get conflicted => unstaged?.change == FfiChangeKind.conflicted;

  /// The file's checkbox: ticked when all of it is staged, empty when none
  /// is, null (a dash) when only part of it is.
  bool? get checked => unstaged == null
      ? true
      : staged == null
          ? false
          : null;

  /// What a click opens, and what the keys and the selection hold: what is
  /// left to stage when there is some, else what is staged.
  FfiDiffRequest get request =>
      unstaged != null ? FfiDiffRequest.unstaged(path: path) : FfiDiffRequest.staged(path: path);
}

/// A branch dragged from the sidebar onto the current branch (merge it, or
/// rebase onto it).
class BranchDrag {
  const BranchDrag(this.branch);
  final FfiBranch branch;
}

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FfiAutoStashTarget {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiAutoStashTarget);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiAutoStashTarget()';
}


}

/// @nodoc
class $FfiAutoStashTargetCopyWith<$Res>  {
$FfiAutoStashTargetCopyWith(FfiAutoStashTarget _, $Res Function(FfiAutoStashTarget) __);
}


/// Adds pattern-matching-related methods to [FfiAutoStashTarget].
extension FfiAutoStashTargetPatterns on FfiAutoStashTarget {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiAutoStashTarget_Branch value)?  branch,TResult Function( FfiAutoStashTarget_Commit value)?  commit,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch() when branch != null:
return branch(_that);case FfiAutoStashTarget_Commit() when commit != null:
return commit(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiAutoStashTarget_Branch value)  branch,required TResult Function( FfiAutoStashTarget_Commit value)  commit,}){
final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch():
return branch(_that);case FfiAutoStashTarget_Commit():
return commit(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiAutoStashTarget_Branch value)?  branch,TResult? Function( FfiAutoStashTarget_Commit value)?  commit,}){
final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch() when branch != null:
return branch(_that);case FfiAutoStashTarget_Commit() when commit != null:
return commit(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String name)?  branch,TResult Function( String oid)?  commit,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch() when branch != null:
return branch(_that.name);case FfiAutoStashTarget_Commit() when commit != null:
return commit(_that.oid);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String name)  branch,required TResult Function( String oid)  commit,}) {final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch():
return branch(_that.name);case FfiAutoStashTarget_Commit():
return commit(_that.oid);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String name)?  branch,TResult? Function( String oid)?  commit,}) {final _that = this;
switch (_that) {
case FfiAutoStashTarget_Branch() when branch != null:
return branch(_that.name);case FfiAutoStashTarget_Commit() when commit != null:
return commit(_that.oid);case _:
  return null;

}
}

}

/// @nodoc


class FfiAutoStashTarget_Branch extends FfiAutoStashTarget {
  const FfiAutoStashTarget_Branch({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiAutoStashTarget
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiAutoStashTarget_BranchCopyWith<FfiAutoStashTarget_Branch> get copyWith => _$FfiAutoStashTarget_BranchCopyWithImpl<FfiAutoStashTarget_Branch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiAutoStashTarget_Branch&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiAutoStashTarget.branch(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiAutoStashTarget_BranchCopyWith<$Res> implements $FfiAutoStashTargetCopyWith<$Res> {
  factory $FfiAutoStashTarget_BranchCopyWith(FfiAutoStashTarget_Branch value, $Res Function(FfiAutoStashTarget_Branch) _then) = _$FfiAutoStashTarget_BranchCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiAutoStashTarget_BranchCopyWithImpl<$Res>
    implements $FfiAutoStashTarget_BranchCopyWith<$Res> {
  _$FfiAutoStashTarget_BranchCopyWithImpl(this._self, this._then);

  final FfiAutoStashTarget_Branch _self;
  final $Res Function(FfiAutoStashTarget_Branch) _then;

/// Create a copy of FfiAutoStashTarget
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiAutoStashTarget_Branch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiAutoStashTarget_Commit extends FfiAutoStashTarget {
  const FfiAutoStashTarget_Commit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiAutoStashTarget
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiAutoStashTarget_CommitCopyWith<FfiAutoStashTarget_Commit> get copyWith => _$FfiAutoStashTarget_CommitCopyWithImpl<FfiAutoStashTarget_Commit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiAutoStashTarget_Commit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiAutoStashTarget.commit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiAutoStashTarget_CommitCopyWith<$Res> implements $FfiAutoStashTargetCopyWith<$Res> {
  factory $FfiAutoStashTarget_CommitCopyWith(FfiAutoStashTarget_Commit value, $Res Function(FfiAutoStashTarget_Commit) _then) = _$FfiAutoStashTarget_CommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiAutoStashTarget_CommitCopyWithImpl<$Res>
    implements $FfiAutoStashTarget_CommitCopyWith<$Res> {
  _$FfiAutoStashTarget_CommitCopyWithImpl(this._self, this._then);

  final FfiAutoStashTarget_Commit _self;
  final $Res Function(FfiAutoStashTarget_Commit) _then;

/// Create a copy of FfiAutoStashTarget
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiAutoStashTarget_Commit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$FfiCommand {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand()';
}


}

/// @nodoc
class $FfiCommandCopyWith<$Res>  {
$FfiCommandCopyWith(FfiCommand _, $Res Function(FfiCommand) __);
}


/// Adds pattern-matching-related methods to [FfiCommand].
extension FfiCommandPatterns on FfiCommand {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiCommand_OpenRepo value)?  openRepo,TResult Function( FfiCommand_Refresh value)?  refresh,TResult Function( FfiCommand_WindowFocused value)?  windowFocused,TResult Function( FfiCommand_PollWorkingTree value)?  pollWorkingTree,TResult Function( FfiCommand_SelectWorkspace value)?  selectWorkspace,TResult Function( FfiCommand_EnterWorkspace value)?  enterWorkspace,TResult Function( FfiCommand_CreateWorkspace value)?  createWorkspace,TResult Function( FfiCommand_MoveWorkspace value)?  moveWorkspace,TResult Function( FfiCommand_UpdateWorkspace value)?  updateWorkspace,TResult Function( FfiCommand_DeleteWorkspace value)?  deleteWorkspace,TResult Function( FfiCommand_RemoveRepoFromWorkspace value)?  removeRepoFromWorkspace,TResult Function( FfiCommand_ScanFolder value)?  scanFolder,TResult Function( FfiCommand_RefreshSummaries value)?  refreshSummaries,TResult Function( FfiCommand_ShowWorkspaceChanges value)?  showWorkspaceChanges,TResult Function( FfiCommand_FetchAll value)?  fetchAll,TResult Function( FfiCommand_PullAll value)?  pullAll,TResult Function( FfiCommand_LoadMore value)?  loadMore,TResult Function( FfiCommand_SelectCommit value)?  selectCommit,TResult Function( FfiCommand_SelectWorkingTree value)?  selectWorkingTree,TResult Function( FfiCommand_CloseDrawer value)?  closeDrawer,TResult Function( FfiCommand_CheckoutCommit value)?  checkoutCommit,TResult Function( FfiCommand_SetBranchesHidden value)?  setBranchesHidden,TResult Function( FfiCommand_ToggleSolo value)?  toggleSolo,TResult Function( FfiCommand_ClearRefFilter value)?  clearRefFilter,TResult Function( FfiCommand_SwitchBranch value)?  switchBranch,TResult Function( FfiCommand_CheckoutRemote value)?  checkoutRemote,TResult Function( FfiCommand_AutoStash value)?  autoStash,TResult Function( FfiCommand_CreateBranch value)?  createBranch,TResult Function( FfiCommand_DeleteBranch value)?  deleteBranch,TResult Function( FfiCommand_CreateTag value)?  createTag,TResult Function( FfiCommand_DeleteTag value)?  deleteTag,TResult Function( FfiCommand_PushTag value)?  pushTag,TResult Function( FfiCommand_CherryPick value)?  cherryPick,TResult Function( FfiCommand_CherryPickCommits value)?  cherryPickCommits,TResult Function( FfiCommand_RevertCommit value)?  revertCommit,TResult Function( FfiCommand_ResetTo value)?  resetTo,TResult Function( FfiCommand_PlanRebase value)?  planRebase,TResult Function( FfiCommand_PlanSquash value)?  planSquash,TResult Function( FfiCommand_RebaseSetAction value)?  rebaseSetAction,TResult Function( FfiCommand_RebaseMove value)?  rebaseMove,TResult Function( FfiCommand_RunRebase value)?  runRebase,TResult Function( FfiCommand_CancelRebase value)?  cancelRebase,TResult Function( FfiCommand_SaveStash value)?  saveStash,TResult Function( FfiCommand_ApplyStash value)?  applyStash,TResult Function( FfiCommand_DropStash value)?  dropStash,TResult Function( FfiCommand_CreateWorktree value)?  createWorktree,TResult Function( FfiCommand_RemoveWorktree value)?  removeWorktree,TResult Function( FfiCommand_PruneWorktrees value)?  pruneWorktrees,TResult Function( FfiCommand_MergeInto value)?  mergeInto,TResult Function( FfiCommand_ResolveConflicts value)?  resolveConflicts,TResult Function( FfiCommand_Abort value)?  abort,TResult Function( FfiCommand_ShowConflict value)?  showConflict,TResult Function( FfiCommand_ResolveBlock value)?  resolveBlock,TResult Function( FfiCommand_ResolveFile value)?  resolveFile,TResult Function( FfiCommand_MarkResolved value)?  markResolved,TResult Function( FfiCommand_Fetch value)?  fetch,TResult Function( FfiCommand_Pull value)?  pull,TResult Function( FfiCommand_Push value)?  push,TResult Function( FfiCommand_ForcePush value)?  forcePush,TResult Function( FfiCommand_PullBranch value)?  pullBranch,TResult Function( FfiCommand_PushBranch value)?  pushBranch,TResult Function( FfiCommand_Sync value)?  sync_,TResult Function( FfiCommand_AnswerCredentials value)?  answerCredentials,TResult Function( FfiCommand_CloneRepo value)?  cloneRepo,TResult Function( FfiCommand_StageFile value)?  stageFile,TResult Function( FfiCommand_UnstageFile value)?  unstageFile,TResult Function( FfiCommand_DiscardFile value)?  discardFile,TResult Function( FfiCommand_StageAll value)?  stageAll,TResult Function( FfiCommand_UnstageAll value)?  unstageAll,TResult Function( FfiCommand_ApplyHunk value)?  applyHunk,TResult Function( FfiCommand_ShowDiff value)?  showDiff,TResult Function( FfiCommand_CloseDiff value)?  closeDiff,TResult Function( FfiCommand_StartEdit value)?  startEdit,TResult Function( FfiCommand_EditDirty value)?  editDirty,TResult Function( FfiCommand_SaveEdit value)?  saveEdit,TResult Function( FfiCommand_CancelEdit value)?  cancelEdit,TResult Function( FfiCommand_BrowseFiles value)?  browseFiles,TResult Function( FfiCommand_OpenFile value)?  openFile,TResult Function( FfiCommand_RefreshPulls value)?  refreshPulls,TResult Function( FfiCommand_SelectPull value)?  selectPull,TResult Function( FfiCommand_CreatePull value)?  createPull,TResult Function( FfiCommand_MergePull value)?  mergePull,TResult Function( FfiCommand_ClosePull value)?  closePull,TResult Function( FfiCommand_ReviewPull value)?  reviewPull,TResult Function( FfiCommand_CommentPull value)?  commentPull,TResult Function( FfiCommand_CheckoutPull value)?  checkoutPull,TResult Function( FfiCommand_OpenPullPage value)?  openPullPage,TResult Function( FfiCommand_OpenLink value)?  openLink,TResult Function( FfiCommand_RefreshActions value)?  refreshActions,TResult Function( FfiCommand_SelectRun value)?  selectRun,TResult Function( FfiCommand_DispatchWorkflow value)?  dispatchWorkflow,TResult Function( FfiCommand_RerunRun value)?  rerunRun,TResult Function( FfiCommand_CancelRun value)?  cancelRun,TResult Function( FfiCommand_Commit value)?  commit,TResult Function( FfiCommand_SetAmend value)?  setAmend,TResult Function( FfiCommand_SaveIdentity value)?  saveIdentity,TResult Function( FfiCommand_SetFetchPrune value)?  setFetchPrune,TResult Function( FfiCommand_ConnectForge value)?  connectForge,TResult Function( FfiCommand_ForgeSearch value)?  forgeSearch,TResult Function( FfiCommand_DisconnectForge value)?  disconnectForge,TResult Function( FfiCommand_CheckForUpdates value)?  checkForUpdates,TResult Function( FfiCommand_InstallUpdate value)?  installUpdate,TResult Function( FfiCommand_OpenReleasePage value)?  openReleasePage,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiCommand_OpenRepo() when openRepo != null:
return openRepo(_that);case FfiCommand_Refresh() when refresh != null:
return refresh(_that);case FfiCommand_WindowFocused() when windowFocused != null:
return windowFocused(_that);case FfiCommand_PollWorkingTree() when pollWorkingTree != null:
return pollWorkingTree(_that);case FfiCommand_SelectWorkspace() when selectWorkspace != null:
return selectWorkspace(_that);case FfiCommand_EnterWorkspace() when enterWorkspace != null:
return enterWorkspace(_that);case FfiCommand_CreateWorkspace() when createWorkspace != null:
return createWorkspace(_that);case FfiCommand_MoveWorkspace() when moveWorkspace != null:
return moveWorkspace(_that);case FfiCommand_UpdateWorkspace() when updateWorkspace != null:
return updateWorkspace(_that);case FfiCommand_DeleteWorkspace() when deleteWorkspace != null:
return deleteWorkspace(_that);case FfiCommand_RemoveRepoFromWorkspace() when removeRepoFromWorkspace != null:
return removeRepoFromWorkspace(_that);case FfiCommand_ScanFolder() when scanFolder != null:
return scanFolder(_that);case FfiCommand_RefreshSummaries() when refreshSummaries != null:
return refreshSummaries(_that);case FfiCommand_ShowWorkspaceChanges() when showWorkspaceChanges != null:
return showWorkspaceChanges(_that);case FfiCommand_FetchAll() when fetchAll != null:
return fetchAll(_that);case FfiCommand_PullAll() when pullAll != null:
return pullAll(_that);case FfiCommand_LoadMore() when loadMore != null:
return loadMore(_that);case FfiCommand_SelectCommit() when selectCommit != null:
return selectCommit(_that);case FfiCommand_SelectWorkingTree() when selectWorkingTree != null:
return selectWorkingTree(_that);case FfiCommand_CloseDrawer() when closeDrawer != null:
return closeDrawer(_that);case FfiCommand_CheckoutCommit() when checkoutCommit != null:
return checkoutCommit(_that);case FfiCommand_SetBranchesHidden() when setBranchesHidden != null:
return setBranchesHidden(_that);case FfiCommand_ToggleSolo() when toggleSolo != null:
return toggleSolo(_that);case FfiCommand_ClearRefFilter() when clearRefFilter != null:
return clearRefFilter(_that);case FfiCommand_SwitchBranch() when switchBranch != null:
return switchBranch(_that);case FfiCommand_CheckoutRemote() when checkoutRemote != null:
return checkoutRemote(_that);case FfiCommand_AutoStash() when autoStash != null:
return autoStash(_that);case FfiCommand_CreateBranch() when createBranch != null:
return createBranch(_that);case FfiCommand_DeleteBranch() when deleteBranch != null:
return deleteBranch(_that);case FfiCommand_CreateTag() when createTag != null:
return createTag(_that);case FfiCommand_DeleteTag() when deleteTag != null:
return deleteTag(_that);case FfiCommand_PushTag() when pushTag != null:
return pushTag(_that);case FfiCommand_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiCommand_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that);case FfiCommand_RevertCommit() when revertCommit != null:
return revertCommit(_that);case FfiCommand_ResetTo() when resetTo != null:
return resetTo(_that);case FfiCommand_PlanRebase() when planRebase != null:
return planRebase(_that);case FfiCommand_PlanSquash() when planSquash != null:
return planSquash(_that);case FfiCommand_RebaseSetAction() when rebaseSetAction != null:
return rebaseSetAction(_that);case FfiCommand_RebaseMove() when rebaseMove != null:
return rebaseMove(_that);case FfiCommand_RunRebase() when runRebase != null:
return runRebase(_that);case FfiCommand_CancelRebase() when cancelRebase != null:
return cancelRebase(_that);case FfiCommand_SaveStash() when saveStash != null:
return saveStash(_that);case FfiCommand_ApplyStash() when applyStash != null:
return applyStash(_that);case FfiCommand_DropStash() when dropStash != null:
return dropStash(_that);case FfiCommand_CreateWorktree() when createWorktree != null:
return createWorktree(_that);case FfiCommand_RemoveWorktree() when removeWorktree != null:
return removeWorktree(_that);case FfiCommand_PruneWorktrees() when pruneWorktrees != null:
return pruneWorktrees(_that);case FfiCommand_MergeInto() when mergeInto != null:
return mergeInto(_that);case FfiCommand_ResolveConflicts() when resolveConflicts != null:
return resolveConflicts(_that);case FfiCommand_Abort() when abort != null:
return abort(_that);case FfiCommand_ShowConflict() when showConflict != null:
return showConflict(_that);case FfiCommand_ResolveBlock() when resolveBlock != null:
return resolveBlock(_that);case FfiCommand_ResolveFile() when resolveFile != null:
return resolveFile(_that);case FfiCommand_MarkResolved() when markResolved != null:
return markResolved(_that);case FfiCommand_Fetch() when fetch != null:
return fetch(_that);case FfiCommand_Pull() when pull != null:
return pull(_that);case FfiCommand_Push() when push != null:
return push(_that);case FfiCommand_ForcePush() when forcePush != null:
return forcePush(_that);case FfiCommand_PullBranch() when pullBranch != null:
return pullBranch(_that);case FfiCommand_PushBranch() when pushBranch != null:
return pushBranch(_that);case FfiCommand_Sync() when sync_ != null:
return sync_(_that);case FfiCommand_AnswerCredentials() when answerCredentials != null:
return answerCredentials(_that);case FfiCommand_CloneRepo() when cloneRepo != null:
return cloneRepo(_that);case FfiCommand_StageFile() when stageFile != null:
return stageFile(_that);case FfiCommand_UnstageFile() when unstageFile != null:
return unstageFile(_that);case FfiCommand_DiscardFile() when discardFile != null:
return discardFile(_that);case FfiCommand_StageAll() when stageAll != null:
return stageAll(_that);case FfiCommand_UnstageAll() when unstageAll != null:
return unstageAll(_that);case FfiCommand_ApplyHunk() when applyHunk != null:
return applyHunk(_that);case FfiCommand_ShowDiff() when showDiff != null:
return showDiff(_that);case FfiCommand_CloseDiff() when closeDiff != null:
return closeDiff(_that);case FfiCommand_StartEdit() when startEdit != null:
return startEdit(_that);case FfiCommand_EditDirty() when editDirty != null:
return editDirty(_that);case FfiCommand_SaveEdit() when saveEdit != null:
return saveEdit(_that);case FfiCommand_CancelEdit() when cancelEdit != null:
return cancelEdit(_that);case FfiCommand_BrowseFiles() when browseFiles != null:
return browseFiles(_that);case FfiCommand_OpenFile() when openFile != null:
return openFile(_that);case FfiCommand_RefreshPulls() when refreshPulls != null:
return refreshPulls(_that);case FfiCommand_SelectPull() when selectPull != null:
return selectPull(_that);case FfiCommand_CreatePull() when createPull != null:
return createPull(_that);case FfiCommand_MergePull() when mergePull != null:
return mergePull(_that);case FfiCommand_ClosePull() when closePull != null:
return closePull(_that);case FfiCommand_ReviewPull() when reviewPull != null:
return reviewPull(_that);case FfiCommand_CommentPull() when commentPull != null:
return commentPull(_that);case FfiCommand_CheckoutPull() when checkoutPull != null:
return checkoutPull(_that);case FfiCommand_OpenPullPage() when openPullPage != null:
return openPullPage(_that);case FfiCommand_OpenLink() when openLink != null:
return openLink(_that);case FfiCommand_RefreshActions() when refreshActions != null:
return refreshActions(_that);case FfiCommand_SelectRun() when selectRun != null:
return selectRun(_that);case FfiCommand_DispatchWorkflow() when dispatchWorkflow != null:
return dispatchWorkflow(_that);case FfiCommand_RerunRun() when rerunRun != null:
return rerunRun(_that);case FfiCommand_CancelRun() when cancelRun != null:
return cancelRun(_that);case FfiCommand_Commit() when commit != null:
return commit(_that);case FfiCommand_SetAmend() when setAmend != null:
return setAmend(_that);case FfiCommand_SaveIdentity() when saveIdentity != null:
return saveIdentity(_that);case FfiCommand_SetFetchPrune() when setFetchPrune != null:
return setFetchPrune(_that);case FfiCommand_ConnectForge() when connectForge != null:
return connectForge(_that);case FfiCommand_ForgeSearch() when forgeSearch != null:
return forgeSearch(_that);case FfiCommand_DisconnectForge() when disconnectForge != null:
return disconnectForge(_that);case FfiCommand_CheckForUpdates() when checkForUpdates != null:
return checkForUpdates(_that);case FfiCommand_InstallUpdate() when installUpdate != null:
return installUpdate(_that);case FfiCommand_OpenReleasePage() when openReleasePage != null:
return openReleasePage(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiCommand_OpenRepo value)  openRepo,required TResult Function( FfiCommand_Refresh value)  refresh,required TResult Function( FfiCommand_WindowFocused value)  windowFocused,required TResult Function( FfiCommand_PollWorkingTree value)  pollWorkingTree,required TResult Function( FfiCommand_SelectWorkspace value)  selectWorkspace,required TResult Function( FfiCommand_EnterWorkspace value)  enterWorkspace,required TResult Function( FfiCommand_CreateWorkspace value)  createWorkspace,required TResult Function( FfiCommand_MoveWorkspace value)  moveWorkspace,required TResult Function( FfiCommand_UpdateWorkspace value)  updateWorkspace,required TResult Function( FfiCommand_DeleteWorkspace value)  deleteWorkspace,required TResult Function( FfiCommand_RemoveRepoFromWorkspace value)  removeRepoFromWorkspace,required TResult Function( FfiCommand_ScanFolder value)  scanFolder,required TResult Function( FfiCommand_RefreshSummaries value)  refreshSummaries,required TResult Function( FfiCommand_ShowWorkspaceChanges value)  showWorkspaceChanges,required TResult Function( FfiCommand_FetchAll value)  fetchAll,required TResult Function( FfiCommand_PullAll value)  pullAll,required TResult Function( FfiCommand_LoadMore value)  loadMore,required TResult Function( FfiCommand_SelectCommit value)  selectCommit,required TResult Function( FfiCommand_SelectWorkingTree value)  selectWorkingTree,required TResult Function( FfiCommand_CloseDrawer value)  closeDrawer,required TResult Function( FfiCommand_CheckoutCommit value)  checkoutCommit,required TResult Function( FfiCommand_SetBranchesHidden value)  setBranchesHidden,required TResult Function( FfiCommand_ToggleSolo value)  toggleSolo,required TResult Function( FfiCommand_ClearRefFilter value)  clearRefFilter,required TResult Function( FfiCommand_SwitchBranch value)  switchBranch,required TResult Function( FfiCommand_CheckoutRemote value)  checkoutRemote,required TResult Function( FfiCommand_AutoStash value)  autoStash,required TResult Function( FfiCommand_CreateBranch value)  createBranch,required TResult Function( FfiCommand_DeleteBranch value)  deleteBranch,required TResult Function( FfiCommand_CreateTag value)  createTag,required TResult Function( FfiCommand_DeleteTag value)  deleteTag,required TResult Function( FfiCommand_PushTag value)  pushTag,required TResult Function( FfiCommand_CherryPick value)  cherryPick,required TResult Function( FfiCommand_CherryPickCommits value)  cherryPickCommits,required TResult Function( FfiCommand_RevertCommit value)  revertCommit,required TResult Function( FfiCommand_ResetTo value)  resetTo,required TResult Function( FfiCommand_PlanRebase value)  planRebase,required TResult Function( FfiCommand_PlanSquash value)  planSquash,required TResult Function( FfiCommand_RebaseSetAction value)  rebaseSetAction,required TResult Function( FfiCommand_RebaseMove value)  rebaseMove,required TResult Function( FfiCommand_RunRebase value)  runRebase,required TResult Function( FfiCommand_CancelRebase value)  cancelRebase,required TResult Function( FfiCommand_SaveStash value)  saveStash,required TResult Function( FfiCommand_ApplyStash value)  applyStash,required TResult Function( FfiCommand_DropStash value)  dropStash,required TResult Function( FfiCommand_CreateWorktree value)  createWorktree,required TResult Function( FfiCommand_RemoveWorktree value)  removeWorktree,required TResult Function( FfiCommand_PruneWorktrees value)  pruneWorktrees,required TResult Function( FfiCommand_MergeInto value)  mergeInto,required TResult Function( FfiCommand_ResolveConflicts value)  resolveConflicts,required TResult Function( FfiCommand_Abort value)  abort,required TResult Function( FfiCommand_ShowConflict value)  showConflict,required TResult Function( FfiCommand_ResolveBlock value)  resolveBlock,required TResult Function( FfiCommand_ResolveFile value)  resolveFile,required TResult Function( FfiCommand_MarkResolved value)  markResolved,required TResult Function( FfiCommand_Fetch value)  fetch,required TResult Function( FfiCommand_Pull value)  pull,required TResult Function( FfiCommand_Push value)  push,required TResult Function( FfiCommand_ForcePush value)  forcePush,required TResult Function( FfiCommand_PullBranch value)  pullBranch,required TResult Function( FfiCommand_PushBranch value)  pushBranch,required TResult Function( FfiCommand_Sync value)  sync_,required TResult Function( FfiCommand_AnswerCredentials value)  answerCredentials,required TResult Function( FfiCommand_CloneRepo value)  cloneRepo,required TResult Function( FfiCommand_StageFile value)  stageFile,required TResult Function( FfiCommand_UnstageFile value)  unstageFile,required TResult Function( FfiCommand_DiscardFile value)  discardFile,required TResult Function( FfiCommand_StageAll value)  stageAll,required TResult Function( FfiCommand_UnstageAll value)  unstageAll,required TResult Function( FfiCommand_ApplyHunk value)  applyHunk,required TResult Function( FfiCommand_ShowDiff value)  showDiff,required TResult Function( FfiCommand_CloseDiff value)  closeDiff,required TResult Function( FfiCommand_StartEdit value)  startEdit,required TResult Function( FfiCommand_EditDirty value)  editDirty,required TResult Function( FfiCommand_SaveEdit value)  saveEdit,required TResult Function( FfiCommand_CancelEdit value)  cancelEdit,required TResult Function( FfiCommand_BrowseFiles value)  browseFiles,required TResult Function( FfiCommand_OpenFile value)  openFile,required TResult Function( FfiCommand_RefreshPulls value)  refreshPulls,required TResult Function( FfiCommand_SelectPull value)  selectPull,required TResult Function( FfiCommand_CreatePull value)  createPull,required TResult Function( FfiCommand_MergePull value)  mergePull,required TResult Function( FfiCommand_ClosePull value)  closePull,required TResult Function( FfiCommand_ReviewPull value)  reviewPull,required TResult Function( FfiCommand_CommentPull value)  commentPull,required TResult Function( FfiCommand_CheckoutPull value)  checkoutPull,required TResult Function( FfiCommand_OpenPullPage value)  openPullPage,required TResult Function( FfiCommand_OpenLink value)  openLink,required TResult Function( FfiCommand_RefreshActions value)  refreshActions,required TResult Function( FfiCommand_SelectRun value)  selectRun,required TResult Function( FfiCommand_DispatchWorkflow value)  dispatchWorkflow,required TResult Function( FfiCommand_RerunRun value)  rerunRun,required TResult Function( FfiCommand_CancelRun value)  cancelRun,required TResult Function( FfiCommand_Commit value)  commit,required TResult Function( FfiCommand_SetAmend value)  setAmend,required TResult Function( FfiCommand_SaveIdentity value)  saveIdentity,required TResult Function( FfiCommand_SetFetchPrune value)  setFetchPrune,required TResult Function( FfiCommand_ConnectForge value)  connectForge,required TResult Function( FfiCommand_ForgeSearch value)  forgeSearch,required TResult Function( FfiCommand_DisconnectForge value)  disconnectForge,required TResult Function( FfiCommand_CheckForUpdates value)  checkForUpdates,required TResult Function( FfiCommand_InstallUpdate value)  installUpdate,required TResult Function( FfiCommand_OpenReleasePage value)  openReleasePage,}){
final _that = this;
switch (_that) {
case FfiCommand_OpenRepo():
return openRepo(_that);case FfiCommand_Refresh():
return refresh(_that);case FfiCommand_WindowFocused():
return windowFocused(_that);case FfiCommand_PollWorkingTree():
return pollWorkingTree(_that);case FfiCommand_SelectWorkspace():
return selectWorkspace(_that);case FfiCommand_EnterWorkspace():
return enterWorkspace(_that);case FfiCommand_CreateWorkspace():
return createWorkspace(_that);case FfiCommand_MoveWorkspace():
return moveWorkspace(_that);case FfiCommand_UpdateWorkspace():
return updateWorkspace(_that);case FfiCommand_DeleteWorkspace():
return deleteWorkspace(_that);case FfiCommand_RemoveRepoFromWorkspace():
return removeRepoFromWorkspace(_that);case FfiCommand_ScanFolder():
return scanFolder(_that);case FfiCommand_RefreshSummaries():
return refreshSummaries(_that);case FfiCommand_ShowWorkspaceChanges():
return showWorkspaceChanges(_that);case FfiCommand_FetchAll():
return fetchAll(_that);case FfiCommand_PullAll():
return pullAll(_that);case FfiCommand_LoadMore():
return loadMore(_that);case FfiCommand_SelectCommit():
return selectCommit(_that);case FfiCommand_SelectWorkingTree():
return selectWorkingTree(_that);case FfiCommand_CloseDrawer():
return closeDrawer(_that);case FfiCommand_CheckoutCommit():
return checkoutCommit(_that);case FfiCommand_SetBranchesHidden():
return setBranchesHidden(_that);case FfiCommand_ToggleSolo():
return toggleSolo(_that);case FfiCommand_ClearRefFilter():
return clearRefFilter(_that);case FfiCommand_SwitchBranch():
return switchBranch(_that);case FfiCommand_CheckoutRemote():
return checkoutRemote(_that);case FfiCommand_AutoStash():
return autoStash(_that);case FfiCommand_CreateBranch():
return createBranch(_that);case FfiCommand_DeleteBranch():
return deleteBranch(_that);case FfiCommand_CreateTag():
return createTag(_that);case FfiCommand_DeleteTag():
return deleteTag(_that);case FfiCommand_PushTag():
return pushTag(_that);case FfiCommand_CherryPick():
return cherryPick(_that);case FfiCommand_CherryPickCommits():
return cherryPickCommits(_that);case FfiCommand_RevertCommit():
return revertCommit(_that);case FfiCommand_ResetTo():
return resetTo(_that);case FfiCommand_PlanRebase():
return planRebase(_that);case FfiCommand_PlanSquash():
return planSquash(_that);case FfiCommand_RebaseSetAction():
return rebaseSetAction(_that);case FfiCommand_RebaseMove():
return rebaseMove(_that);case FfiCommand_RunRebase():
return runRebase(_that);case FfiCommand_CancelRebase():
return cancelRebase(_that);case FfiCommand_SaveStash():
return saveStash(_that);case FfiCommand_ApplyStash():
return applyStash(_that);case FfiCommand_DropStash():
return dropStash(_that);case FfiCommand_CreateWorktree():
return createWorktree(_that);case FfiCommand_RemoveWorktree():
return removeWorktree(_that);case FfiCommand_PruneWorktrees():
return pruneWorktrees(_that);case FfiCommand_MergeInto():
return mergeInto(_that);case FfiCommand_ResolveConflicts():
return resolveConflicts(_that);case FfiCommand_Abort():
return abort(_that);case FfiCommand_ShowConflict():
return showConflict(_that);case FfiCommand_ResolveBlock():
return resolveBlock(_that);case FfiCommand_ResolveFile():
return resolveFile(_that);case FfiCommand_MarkResolved():
return markResolved(_that);case FfiCommand_Fetch():
return fetch(_that);case FfiCommand_Pull():
return pull(_that);case FfiCommand_Push():
return push(_that);case FfiCommand_ForcePush():
return forcePush(_that);case FfiCommand_PullBranch():
return pullBranch(_that);case FfiCommand_PushBranch():
return pushBranch(_that);case FfiCommand_Sync():
return sync_(_that);case FfiCommand_AnswerCredentials():
return answerCredentials(_that);case FfiCommand_CloneRepo():
return cloneRepo(_that);case FfiCommand_StageFile():
return stageFile(_that);case FfiCommand_UnstageFile():
return unstageFile(_that);case FfiCommand_DiscardFile():
return discardFile(_that);case FfiCommand_StageAll():
return stageAll(_that);case FfiCommand_UnstageAll():
return unstageAll(_that);case FfiCommand_ApplyHunk():
return applyHunk(_that);case FfiCommand_ShowDiff():
return showDiff(_that);case FfiCommand_CloseDiff():
return closeDiff(_that);case FfiCommand_StartEdit():
return startEdit(_that);case FfiCommand_EditDirty():
return editDirty(_that);case FfiCommand_SaveEdit():
return saveEdit(_that);case FfiCommand_CancelEdit():
return cancelEdit(_that);case FfiCommand_BrowseFiles():
return browseFiles(_that);case FfiCommand_OpenFile():
return openFile(_that);case FfiCommand_RefreshPulls():
return refreshPulls(_that);case FfiCommand_SelectPull():
return selectPull(_that);case FfiCommand_CreatePull():
return createPull(_that);case FfiCommand_MergePull():
return mergePull(_that);case FfiCommand_ClosePull():
return closePull(_that);case FfiCommand_ReviewPull():
return reviewPull(_that);case FfiCommand_CommentPull():
return commentPull(_that);case FfiCommand_CheckoutPull():
return checkoutPull(_that);case FfiCommand_OpenPullPage():
return openPullPage(_that);case FfiCommand_OpenLink():
return openLink(_that);case FfiCommand_RefreshActions():
return refreshActions(_that);case FfiCommand_SelectRun():
return selectRun(_that);case FfiCommand_DispatchWorkflow():
return dispatchWorkflow(_that);case FfiCommand_RerunRun():
return rerunRun(_that);case FfiCommand_CancelRun():
return cancelRun(_that);case FfiCommand_Commit():
return commit(_that);case FfiCommand_SetAmend():
return setAmend(_that);case FfiCommand_SaveIdentity():
return saveIdentity(_that);case FfiCommand_SetFetchPrune():
return setFetchPrune(_that);case FfiCommand_ConnectForge():
return connectForge(_that);case FfiCommand_ForgeSearch():
return forgeSearch(_that);case FfiCommand_DisconnectForge():
return disconnectForge(_that);case FfiCommand_CheckForUpdates():
return checkForUpdates(_that);case FfiCommand_InstallUpdate():
return installUpdate(_that);case FfiCommand_OpenReleasePage():
return openReleasePage(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiCommand_OpenRepo value)?  openRepo,TResult? Function( FfiCommand_Refresh value)?  refresh,TResult? Function( FfiCommand_WindowFocused value)?  windowFocused,TResult? Function( FfiCommand_PollWorkingTree value)?  pollWorkingTree,TResult? Function( FfiCommand_SelectWorkspace value)?  selectWorkspace,TResult? Function( FfiCommand_EnterWorkspace value)?  enterWorkspace,TResult? Function( FfiCommand_CreateWorkspace value)?  createWorkspace,TResult? Function( FfiCommand_MoveWorkspace value)?  moveWorkspace,TResult? Function( FfiCommand_UpdateWorkspace value)?  updateWorkspace,TResult? Function( FfiCommand_DeleteWorkspace value)?  deleteWorkspace,TResult? Function( FfiCommand_RemoveRepoFromWorkspace value)?  removeRepoFromWorkspace,TResult? Function( FfiCommand_ScanFolder value)?  scanFolder,TResult? Function( FfiCommand_RefreshSummaries value)?  refreshSummaries,TResult? Function( FfiCommand_ShowWorkspaceChanges value)?  showWorkspaceChanges,TResult? Function( FfiCommand_FetchAll value)?  fetchAll,TResult? Function( FfiCommand_PullAll value)?  pullAll,TResult? Function( FfiCommand_LoadMore value)?  loadMore,TResult? Function( FfiCommand_SelectCommit value)?  selectCommit,TResult? Function( FfiCommand_SelectWorkingTree value)?  selectWorkingTree,TResult? Function( FfiCommand_CloseDrawer value)?  closeDrawer,TResult? Function( FfiCommand_CheckoutCommit value)?  checkoutCommit,TResult? Function( FfiCommand_SetBranchesHidden value)?  setBranchesHidden,TResult? Function( FfiCommand_ToggleSolo value)?  toggleSolo,TResult? Function( FfiCommand_ClearRefFilter value)?  clearRefFilter,TResult? Function( FfiCommand_SwitchBranch value)?  switchBranch,TResult? Function( FfiCommand_CheckoutRemote value)?  checkoutRemote,TResult? Function( FfiCommand_AutoStash value)?  autoStash,TResult? Function( FfiCommand_CreateBranch value)?  createBranch,TResult? Function( FfiCommand_DeleteBranch value)?  deleteBranch,TResult? Function( FfiCommand_CreateTag value)?  createTag,TResult? Function( FfiCommand_DeleteTag value)?  deleteTag,TResult? Function( FfiCommand_PushTag value)?  pushTag,TResult? Function( FfiCommand_CherryPick value)?  cherryPick,TResult? Function( FfiCommand_CherryPickCommits value)?  cherryPickCommits,TResult? Function( FfiCommand_RevertCommit value)?  revertCommit,TResult? Function( FfiCommand_ResetTo value)?  resetTo,TResult? Function( FfiCommand_PlanRebase value)?  planRebase,TResult? Function( FfiCommand_PlanSquash value)?  planSquash,TResult? Function( FfiCommand_RebaseSetAction value)?  rebaseSetAction,TResult? Function( FfiCommand_RebaseMove value)?  rebaseMove,TResult? Function( FfiCommand_RunRebase value)?  runRebase,TResult? Function( FfiCommand_CancelRebase value)?  cancelRebase,TResult? Function( FfiCommand_SaveStash value)?  saveStash,TResult? Function( FfiCommand_ApplyStash value)?  applyStash,TResult? Function( FfiCommand_DropStash value)?  dropStash,TResult? Function( FfiCommand_CreateWorktree value)?  createWorktree,TResult? Function( FfiCommand_RemoveWorktree value)?  removeWorktree,TResult? Function( FfiCommand_PruneWorktrees value)?  pruneWorktrees,TResult? Function( FfiCommand_MergeInto value)?  mergeInto,TResult? Function( FfiCommand_ResolveConflicts value)?  resolveConflicts,TResult? Function( FfiCommand_Abort value)?  abort,TResult? Function( FfiCommand_ShowConflict value)?  showConflict,TResult? Function( FfiCommand_ResolveBlock value)?  resolveBlock,TResult? Function( FfiCommand_ResolveFile value)?  resolveFile,TResult? Function( FfiCommand_MarkResolved value)?  markResolved,TResult? Function( FfiCommand_Fetch value)?  fetch,TResult? Function( FfiCommand_Pull value)?  pull,TResult? Function( FfiCommand_Push value)?  push,TResult? Function( FfiCommand_ForcePush value)?  forcePush,TResult? Function( FfiCommand_PullBranch value)?  pullBranch,TResult? Function( FfiCommand_PushBranch value)?  pushBranch,TResult? Function( FfiCommand_Sync value)?  sync_,TResult? Function( FfiCommand_AnswerCredentials value)?  answerCredentials,TResult? Function( FfiCommand_CloneRepo value)?  cloneRepo,TResult? Function( FfiCommand_StageFile value)?  stageFile,TResult? Function( FfiCommand_UnstageFile value)?  unstageFile,TResult? Function( FfiCommand_DiscardFile value)?  discardFile,TResult? Function( FfiCommand_StageAll value)?  stageAll,TResult? Function( FfiCommand_UnstageAll value)?  unstageAll,TResult? Function( FfiCommand_ApplyHunk value)?  applyHunk,TResult? Function( FfiCommand_ShowDiff value)?  showDiff,TResult? Function( FfiCommand_CloseDiff value)?  closeDiff,TResult? Function( FfiCommand_StartEdit value)?  startEdit,TResult? Function( FfiCommand_EditDirty value)?  editDirty,TResult? Function( FfiCommand_SaveEdit value)?  saveEdit,TResult? Function( FfiCommand_CancelEdit value)?  cancelEdit,TResult? Function( FfiCommand_BrowseFiles value)?  browseFiles,TResult? Function( FfiCommand_OpenFile value)?  openFile,TResult? Function( FfiCommand_RefreshPulls value)?  refreshPulls,TResult? Function( FfiCommand_SelectPull value)?  selectPull,TResult? Function( FfiCommand_CreatePull value)?  createPull,TResult? Function( FfiCommand_MergePull value)?  mergePull,TResult? Function( FfiCommand_ClosePull value)?  closePull,TResult? Function( FfiCommand_ReviewPull value)?  reviewPull,TResult? Function( FfiCommand_CommentPull value)?  commentPull,TResult? Function( FfiCommand_CheckoutPull value)?  checkoutPull,TResult? Function( FfiCommand_OpenPullPage value)?  openPullPage,TResult? Function( FfiCommand_OpenLink value)?  openLink,TResult? Function( FfiCommand_RefreshActions value)?  refreshActions,TResult? Function( FfiCommand_SelectRun value)?  selectRun,TResult? Function( FfiCommand_DispatchWorkflow value)?  dispatchWorkflow,TResult? Function( FfiCommand_RerunRun value)?  rerunRun,TResult? Function( FfiCommand_CancelRun value)?  cancelRun,TResult? Function( FfiCommand_Commit value)?  commit,TResult? Function( FfiCommand_SetAmend value)?  setAmend,TResult? Function( FfiCommand_SaveIdentity value)?  saveIdentity,TResult? Function( FfiCommand_SetFetchPrune value)?  setFetchPrune,TResult? Function( FfiCommand_ConnectForge value)?  connectForge,TResult? Function( FfiCommand_ForgeSearch value)?  forgeSearch,TResult? Function( FfiCommand_DisconnectForge value)?  disconnectForge,TResult? Function( FfiCommand_CheckForUpdates value)?  checkForUpdates,TResult? Function( FfiCommand_InstallUpdate value)?  installUpdate,TResult? Function( FfiCommand_OpenReleasePage value)?  openReleasePage,}){
final _that = this;
switch (_that) {
case FfiCommand_OpenRepo() when openRepo != null:
return openRepo(_that);case FfiCommand_Refresh() when refresh != null:
return refresh(_that);case FfiCommand_WindowFocused() when windowFocused != null:
return windowFocused(_that);case FfiCommand_PollWorkingTree() when pollWorkingTree != null:
return pollWorkingTree(_that);case FfiCommand_SelectWorkspace() when selectWorkspace != null:
return selectWorkspace(_that);case FfiCommand_EnterWorkspace() when enterWorkspace != null:
return enterWorkspace(_that);case FfiCommand_CreateWorkspace() when createWorkspace != null:
return createWorkspace(_that);case FfiCommand_MoveWorkspace() when moveWorkspace != null:
return moveWorkspace(_that);case FfiCommand_UpdateWorkspace() when updateWorkspace != null:
return updateWorkspace(_that);case FfiCommand_DeleteWorkspace() when deleteWorkspace != null:
return deleteWorkspace(_that);case FfiCommand_RemoveRepoFromWorkspace() when removeRepoFromWorkspace != null:
return removeRepoFromWorkspace(_that);case FfiCommand_ScanFolder() when scanFolder != null:
return scanFolder(_that);case FfiCommand_RefreshSummaries() when refreshSummaries != null:
return refreshSummaries(_that);case FfiCommand_ShowWorkspaceChanges() when showWorkspaceChanges != null:
return showWorkspaceChanges(_that);case FfiCommand_FetchAll() when fetchAll != null:
return fetchAll(_that);case FfiCommand_PullAll() when pullAll != null:
return pullAll(_that);case FfiCommand_LoadMore() when loadMore != null:
return loadMore(_that);case FfiCommand_SelectCommit() when selectCommit != null:
return selectCommit(_that);case FfiCommand_SelectWorkingTree() when selectWorkingTree != null:
return selectWorkingTree(_that);case FfiCommand_CloseDrawer() when closeDrawer != null:
return closeDrawer(_that);case FfiCommand_CheckoutCommit() when checkoutCommit != null:
return checkoutCommit(_that);case FfiCommand_SetBranchesHidden() when setBranchesHidden != null:
return setBranchesHidden(_that);case FfiCommand_ToggleSolo() when toggleSolo != null:
return toggleSolo(_that);case FfiCommand_ClearRefFilter() when clearRefFilter != null:
return clearRefFilter(_that);case FfiCommand_SwitchBranch() when switchBranch != null:
return switchBranch(_that);case FfiCommand_CheckoutRemote() when checkoutRemote != null:
return checkoutRemote(_that);case FfiCommand_AutoStash() when autoStash != null:
return autoStash(_that);case FfiCommand_CreateBranch() when createBranch != null:
return createBranch(_that);case FfiCommand_DeleteBranch() when deleteBranch != null:
return deleteBranch(_that);case FfiCommand_CreateTag() when createTag != null:
return createTag(_that);case FfiCommand_DeleteTag() when deleteTag != null:
return deleteTag(_that);case FfiCommand_PushTag() when pushTag != null:
return pushTag(_that);case FfiCommand_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiCommand_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that);case FfiCommand_RevertCommit() when revertCommit != null:
return revertCommit(_that);case FfiCommand_ResetTo() when resetTo != null:
return resetTo(_that);case FfiCommand_PlanRebase() when planRebase != null:
return planRebase(_that);case FfiCommand_PlanSquash() when planSquash != null:
return planSquash(_that);case FfiCommand_RebaseSetAction() when rebaseSetAction != null:
return rebaseSetAction(_that);case FfiCommand_RebaseMove() when rebaseMove != null:
return rebaseMove(_that);case FfiCommand_RunRebase() when runRebase != null:
return runRebase(_that);case FfiCommand_CancelRebase() when cancelRebase != null:
return cancelRebase(_that);case FfiCommand_SaveStash() when saveStash != null:
return saveStash(_that);case FfiCommand_ApplyStash() when applyStash != null:
return applyStash(_that);case FfiCommand_DropStash() when dropStash != null:
return dropStash(_that);case FfiCommand_CreateWorktree() when createWorktree != null:
return createWorktree(_that);case FfiCommand_RemoveWorktree() when removeWorktree != null:
return removeWorktree(_that);case FfiCommand_PruneWorktrees() when pruneWorktrees != null:
return pruneWorktrees(_that);case FfiCommand_MergeInto() when mergeInto != null:
return mergeInto(_that);case FfiCommand_ResolveConflicts() when resolveConflicts != null:
return resolveConflicts(_that);case FfiCommand_Abort() when abort != null:
return abort(_that);case FfiCommand_ShowConflict() when showConflict != null:
return showConflict(_that);case FfiCommand_ResolveBlock() when resolveBlock != null:
return resolveBlock(_that);case FfiCommand_ResolveFile() when resolveFile != null:
return resolveFile(_that);case FfiCommand_MarkResolved() when markResolved != null:
return markResolved(_that);case FfiCommand_Fetch() when fetch != null:
return fetch(_that);case FfiCommand_Pull() when pull != null:
return pull(_that);case FfiCommand_Push() when push != null:
return push(_that);case FfiCommand_ForcePush() when forcePush != null:
return forcePush(_that);case FfiCommand_PullBranch() when pullBranch != null:
return pullBranch(_that);case FfiCommand_PushBranch() when pushBranch != null:
return pushBranch(_that);case FfiCommand_Sync() when sync_ != null:
return sync_(_that);case FfiCommand_AnswerCredentials() when answerCredentials != null:
return answerCredentials(_that);case FfiCommand_CloneRepo() when cloneRepo != null:
return cloneRepo(_that);case FfiCommand_StageFile() when stageFile != null:
return stageFile(_that);case FfiCommand_UnstageFile() when unstageFile != null:
return unstageFile(_that);case FfiCommand_DiscardFile() when discardFile != null:
return discardFile(_that);case FfiCommand_StageAll() when stageAll != null:
return stageAll(_that);case FfiCommand_UnstageAll() when unstageAll != null:
return unstageAll(_that);case FfiCommand_ApplyHunk() when applyHunk != null:
return applyHunk(_that);case FfiCommand_ShowDiff() when showDiff != null:
return showDiff(_that);case FfiCommand_CloseDiff() when closeDiff != null:
return closeDiff(_that);case FfiCommand_StartEdit() when startEdit != null:
return startEdit(_that);case FfiCommand_EditDirty() when editDirty != null:
return editDirty(_that);case FfiCommand_SaveEdit() when saveEdit != null:
return saveEdit(_that);case FfiCommand_CancelEdit() when cancelEdit != null:
return cancelEdit(_that);case FfiCommand_BrowseFiles() when browseFiles != null:
return browseFiles(_that);case FfiCommand_OpenFile() when openFile != null:
return openFile(_that);case FfiCommand_RefreshPulls() when refreshPulls != null:
return refreshPulls(_that);case FfiCommand_SelectPull() when selectPull != null:
return selectPull(_that);case FfiCommand_CreatePull() when createPull != null:
return createPull(_that);case FfiCommand_MergePull() when mergePull != null:
return mergePull(_that);case FfiCommand_ClosePull() when closePull != null:
return closePull(_that);case FfiCommand_ReviewPull() when reviewPull != null:
return reviewPull(_that);case FfiCommand_CommentPull() when commentPull != null:
return commentPull(_that);case FfiCommand_CheckoutPull() when checkoutPull != null:
return checkoutPull(_that);case FfiCommand_OpenPullPage() when openPullPage != null:
return openPullPage(_that);case FfiCommand_OpenLink() when openLink != null:
return openLink(_that);case FfiCommand_RefreshActions() when refreshActions != null:
return refreshActions(_that);case FfiCommand_SelectRun() when selectRun != null:
return selectRun(_that);case FfiCommand_DispatchWorkflow() when dispatchWorkflow != null:
return dispatchWorkflow(_that);case FfiCommand_RerunRun() when rerunRun != null:
return rerunRun(_that);case FfiCommand_CancelRun() when cancelRun != null:
return cancelRun(_that);case FfiCommand_Commit() when commit != null:
return commit(_that);case FfiCommand_SetAmend() when setAmend != null:
return setAmend(_that);case FfiCommand_SaveIdentity() when saveIdentity != null:
return saveIdentity(_that);case FfiCommand_SetFetchPrune() when setFetchPrune != null:
return setFetchPrune(_that);case FfiCommand_ConnectForge() when connectForge != null:
return connectForge(_that);case FfiCommand_ForgeSearch() when forgeSearch != null:
return forgeSearch(_that);case FfiCommand_DisconnectForge() when disconnectForge != null:
return disconnectForge(_that);case FfiCommand_CheckForUpdates() when checkForUpdates != null:
return checkForUpdates(_that);case FfiCommand_InstallUpdate() when installUpdate != null:
return installUpdate(_that);case FfiCommand_OpenReleasePage() when openReleasePage != null:
return openReleasePage(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String path)?  openRepo,TResult Function()?  refresh,TResult Function( bool focused)?  windowFocused,TResult Function()?  pollWorkingTree,TResult Function( int index)?  selectWorkspace,TResult Function( int index,  String? repo)?  enterWorkspace,TResult Function( String name)?  createWorkspace,TResult Function( int from,  int to)?  moveWorkspace,TResult Function( int index,  String name,  FfiIdentity? identity,  int? color,  FfiIconChoice? icon)?  updateWorkspace,TResult Function( int index)?  deleteWorkspace,TResult Function( String path)?  removeRepoFromWorkspace,TResult Function( String path,  bool deep)?  scanFolder,TResult Function()?  refreshSummaries,TResult Function( bool shown)?  showWorkspaceChanges,TResult Function()?  fetchAll,TResult Function()?  pullAll,TResult Function()?  loadMore,TResult Function( String oid)?  selectCommit,TResult Function()?  selectWorkingTree,TResult Function()?  closeDrawer,TResult Function( String oid)?  checkoutCommit,TResult Function( List<String> refs,  bool hidden)?  setBranchesHidden,TResult Function( String fullRef)?  toggleSolo,TResult Function()?  clearRefFilter,TResult Function( String name)?  switchBranch,TResult Function( String name)?  checkoutRemote,TResult Function( FfiAutoStashTarget target)?  autoStash,TResult Function( String name,  String? target,  bool checkout)?  createBranch,TResult Function( String name)?  deleteBranch,TResult Function( String name,  String? rev)?  createTag,TResult Function( String name)?  deleteTag,TResult Function( String name)?  pushTag,TResult Function( String oid)?  cherryPick,TResult Function( List<String> oids)?  cherryPickCommits,TResult Function( String oid)?  revertCommit,TResult Function( String oid,  FfiResetMode mode)?  resetTo,TResult Function( String onto)?  planRebase,TResult Function( List<String> oids)?  planSquash,TResult Function( int index,  FfiRebaseAction action)?  rebaseSetAction,TResult Function( int index,  int delta)?  rebaseMove,TResult Function( bool autostash)?  runRebase,TResult Function()?  cancelRebase,TResult Function( String message,  List<String> paths)?  saveStash,TResult Function( int index,  String oid,  bool pop)?  applyStash,TResult Function( int index,  String oid)?  dropStash,TResult Function( String path,  String branch,  String? newFrom,  bool open)?  createWorktree,TResult Function( String name,  bool force)?  removeWorktree,TResult Function()?  pruneWorktrees,TResult Function( String rev)?  mergeInto,TResult Function( FfiConflictOp op)?  resolveConflicts,TResult Function()?  abort,TResult Function( String path)?  showConflict,TResult Function( String path,  int block,  FfiPick pick)?  resolveBlock,TResult Function( String path,  FfiPick pick)?  resolveFile,TResult Function( String path)?  markResolved,TResult Function()?  fetch,TResult Function()?  pull,TResult Function()?  push,TResult Function( String? branch)?  forcePush,TResult Function( String name)?  pullBranch,TResult Function( String name)?  pushBranch,TResult Function()?  sync_,TResult Function( FfiCredentialAnswer? answer)?  answerCredentials,TResult Function( String url)?  cloneRepo,TResult Function( String path)?  stageFile,TResult Function( String path)?  unstageFile,TResult Function( String path)?  discardFile,TResult Function()?  stageAll,TResult Function()?  unstageAll,TResult Function( int index,  String header,  FfiHunkOp op)?  applyHunk,TResult Function( FfiDiffRequest request)?  showDiff,TResult Function()?  closeDiff,TResult Function()?  startEdit,TResult Function( bool dirty)?  editDirty,TResult Function( String text)?  saveEdit,TResult Function()?  cancelEdit,TResult Function( FfiTreeSource? source)?  browseFiles,TResult Function( String path)?  openFile,TResult Function( bool closed)?  refreshPulls,TResult Function( int? number)?  selectPull,TResult Function( String source,  String target,  String title,  String body,  bool draft)?  createPull,TResult Function( int number,  FfiMergeMethod method,  bool deleteBranch)?  mergePull,TResult Function( int number)?  closePull,TResult Function( int number,  FfiReviewVerdict verdict,  String body)?  reviewPull,TResult Function( int number,  String body)?  commentPull,TResult Function( int number)?  checkoutPull,TResult Function( int number)?  openPullPage,TResult Function( String url)?  openLink,TResult Function( bool workflows)?  refreshActions,TResult Function( PlatformInt64? id)?  selectRun,TResult Function( String workflow,  String reference,  List<FfiInputValue> inputs)?  dispatchWorkflow,TResult Function( PlatformInt64 id,  bool failedOnly)?  rerunRun,TResult Function( PlatformInt64 id)?  cancelRun,TResult Function( String message)?  commit,TResult Function( bool on_)?  setAmend,TResult Function( FfiIdentity identity)?  saveIdentity,TResult Function( bool on_)?  setFetchPrune,TResult Function( FfiForgeKind kind,  String? url,  String token)?  connectForge,TResult Function( String account,  String query)?  forgeSearch,TResult Function( String account)?  disconnectForge,TResult Function( bool interactive)?  checkForUpdates,TResult Function()?  installUpdate,TResult Function()?  openReleasePage,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiCommand_OpenRepo() when openRepo != null:
return openRepo(_that.path);case FfiCommand_Refresh() when refresh != null:
return refresh();case FfiCommand_WindowFocused() when windowFocused != null:
return windowFocused(_that.focused);case FfiCommand_PollWorkingTree() when pollWorkingTree != null:
return pollWorkingTree();case FfiCommand_SelectWorkspace() when selectWorkspace != null:
return selectWorkspace(_that.index);case FfiCommand_EnterWorkspace() when enterWorkspace != null:
return enterWorkspace(_that.index,_that.repo);case FfiCommand_CreateWorkspace() when createWorkspace != null:
return createWorkspace(_that.name);case FfiCommand_MoveWorkspace() when moveWorkspace != null:
return moveWorkspace(_that.from,_that.to);case FfiCommand_UpdateWorkspace() when updateWorkspace != null:
return updateWorkspace(_that.index,_that.name,_that.identity,_that.color,_that.icon);case FfiCommand_DeleteWorkspace() when deleteWorkspace != null:
return deleteWorkspace(_that.index);case FfiCommand_RemoveRepoFromWorkspace() when removeRepoFromWorkspace != null:
return removeRepoFromWorkspace(_that.path);case FfiCommand_ScanFolder() when scanFolder != null:
return scanFolder(_that.path,_that.deep);case FfiCommand_RefreshSummaries() when refreshSummaries != null:
return refreshSummaries();case FfiCommand_ShowWorkspaceChanges() when showWorkspaceChanges != null:
return showWorkspaceChanges(_that.shown);case FfiCommand_FetchAll() when fetchAll != null:
return fetchAll();case FfiCommand_PullAll() when pullAll != null:
return pullAll();case FfiCommand_LoadMore() when loadMore != null:
return loadMore();case FfiCommand_SelectCommit() when selectCommit != null:
return selectCommit(_that.oid);case FfiCommand_SelectWorkingTree() when selectWorkingTree != null:
return selectWorkingTree();case FfiCommand_CloseDrawer() when closeDrawer != null:
return closeDrawer();case FfiCommand_CheckoutCommit() when checkoutCommit != null:
return checkoutCommit(_that.oid);case FfiCommand_SetBranchesHidden() when setBranchesHidden != null:
return setBranchesHidden(_that.refs,_that.hidden);case FfiCommand_ToggleSolo() when toggleSolo != null:
return toggleSolo(_that.fullRef);case FfiCommand_ClearRefFilter() when clearRefFilter != null:
return clearRefFilter();case FfiCommand_SwitchBranch() when switchBranch != null:
return switchBranch(_that.name);case FfiCommand_CheckoutRemote() when checkoutRemote != null:
return checkoutRemote(_that.name);case FfiCommand_AutoStash() when autoStash != null:
return autoStash(_that.target);case FfiCommand_CreateBranch() when createBranch != null:
return createBranch(_that.name,_that.target,_that.checkout);case FfiCommand_DeleteBranch() when deleteBranch != null:
return deleteBranch(_that.name);case FfiCommand_CreateTag() when createTag != null:
return createTag(_that.name,_that.rev);case FfiCommand_DeleteTag() when deleteTag != null:
return deleteTag(_that.name);case FfiCommand_PushTag() when pushTag != null:
return pushTag(_that.name);case FfiCommand_CherryPick() when cherryPick != null:
return cherryPick(_that.oid);case FfiCommand_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that.oids);case FfiCommand_RevertCommit() when revertCommit != null:
return revertCommit(_that.oid);case FfiCommand_ResetTo() when resetTo != null:
return resetTo(_that.oid,_that.mode);case FfiCommand_PlanRebase() when planRebase != null:
return planRebase(_that.onto);case FfiCommand_PlanSquash() when planSquash != null:
return planSquash(_that.oids);case FfiCommand_RebaseSetAction() when rebaseSetAction != null:
return rebaseSetAction(_that.index,_that.action);case FfiCommand_RebaseMove() when rebaseMove != null:
return rebaseMove(_that.index,_that.delta);case FfiCommand_RunRebase() when runRebase != null:
return runRebase(_that.autostash);case FfiCommand_CancelRebase() when cancelRebase != null:
return cancelRebase();case FfiCommand_SaveStash() when saveStash != null:
return saveStash(_that.message,_that.paths);case FfiCommand_ApplyStash() when applyStash != null:
return applyStash(_that.index,_that.oid,_that.pop);case FfiCommand_DropStash() when dropStash != null:
return dropStash(_that.index,_that.oid);case FfiCommand_CreateWorktree() when createWorktree != null:
return createWorktree(_that.path,_that.branch,_that.newFrom,_that.open);case FfiCommand_RemoveWorktree() when removeWorktree != null:
return removeWorktree(_that.name,_that.force);case FfiCommand_PruneWorktrees() when pruneWorktrees != null:
return pruneWorktrees();case FfiCommand_MergeInto() when mergeInto != null:
return mergeInto(_that.rev);case FfiCommand_ResolveConflicts() when resolveConflicts != null:
return resolveConflicts(_that.op);case FfiCommand_Abort() when abort != null:
return abort();case FfiCommand_ShowConflict() when showConflict != null:
return showConflict(_that.path);case FfiCommand_ResolveBlock() when resolveBlock != null:
return resolveBlock(_that.path,_that.block,_that.pick);case FfiCommand_ResolveFile() when resolveFile != null:
return resolveFile(_that.path,_that.pick);case FfiCommand_MarkResolved() when markResolved != null:
return markResolved(_that.path);case FfiCommand_Fetch() when fetch != null:
return fetch();case FfiCommand_Pull() when pull != null:
return pull();case FfiCommand_Push() when push != null:
return push();case FfiCommand_ForcePush() when forcePush != null:
return forcePush(_that.branch);case FfiCommand_PullBranch() when pullBranch != null:
return pullBranch(_that.name);case FfiCommand_PushBranch() when pushBranch != null:
return pushBranch(_that.name);case FfiCommand_Sync() when sync_ != null:
return sync_();case FfiCommand_AnswerCredentials() when answerCredentials != null:
return answerCredentials(_that.answer);case FfiCommand_CloneRepo() when cloneRepo != null:
return cloneRepo(_that.url);case FfiCommand_StageFile() when stageFile != null:
return stageFile(_that.path);case FfiCommand_UnstageFile() when unstageFile != null:
return unstageFile(_that.path);case FfiCommand_DiscardFile() when discardFile != null:
return discardFile(_that.path);case FfiCommand_StageAll() when stageAll != null:
return stageAll();case FfiCommand_UnstageAll() when unstageAll != null:
return unstageAll();case FfiCommand_ApplyHunk() when applyHunk != null:
return applyHunk(_that.index,_that.header,_that.op);case FfiCommand_ShowDiff() when showDiff != null:
return showDiff(_that.request);case FfiCommand_CloseDiff() when closeDiff != null:
return closeDiff();case FfiCommand_StartEdit() when startEdit != null:
return startEdit();case FfiCommand_EditDirty() when editDirty != null:
return editDirty(_that.dirty);case FfiCommand_SaveEdit() when saveEdit != null:
return saveEdit(_that.text);case FfiCommand_CancelEdit() when cancelEdit != null:
return cancelEdit();case FfiCommand_BrowseFiles() when browseFiles != null:
return browseFiles(_that.source);case FfiCommand_OpenFile() when openFile != null:
return openFile(_that.path);case FfiCommand_RefreshPulls() when refreshPulls != null:
return refreshPulls(_that.closed);case FfiCommand_SelectPull() when selectPull != null:
return selectPull(_that.number);case FfiCommand_CreatePull() when createPull != null:
return createPull(_that.source,_that.target,_that.title,_that.body,_that.draft);case FfiCommand_MergePull() when mergePull != null:
return mergePull(_that.number,_that.method,_that.deleteBranch);case FfiCommand_ClosePull() when closePull != null:
return closePull(_that.number);case FfiCommand_ReviewPull() when reviewPull != null:
return reviewPull(_that.number,_that.verdict,_that.body);case FfiCommand_CommentPull() when commentPull != null:
return commentPull(_that.number,_that.body);case FfiCommand_CheckoutPull() when checkoutPull != null:
return checkoutPull(_that.number);case FfiCommand_OpenPullPage() when openPullPage != null:
return openPullPage(_that.number);case FfiCommand_OpenLink() when openLink != null:
return openLink(_that.url);case FfiCommand_RefreshActions() when refreshActions != null:
return refreshActions(_that.workflows);case FfiCommand_SelectRun() when selectRun != null:
return selectRun(_that.id);case FfiCommand_DispatchWorkflow() when dispatchWorkflow != null:
return dispatchWorkflow(_that.workflow,_that.reference,_that.inputs);case FfiCommand_RerunRun() when rerunRun != null:
return rerunRun(_that.id,_that.failedOnly);case FfiCommand_CancelRun() when cancelRun != null:
return cancelRun(_that.id);case FfiCommand_Commit() when commit != null:
return commit(_that.message);case FfiCommand_SetAmend() when setAmend != null:
return setAmend(_that.on_);case FfiCommand_SaveIdentity() when saveIdentity != null:
return saveIdentity(_that.identity);case FfiCommand_SetFetchPrune() when setFetchPrune != null:
return setFetchPrune(_that.on_);case FfiCommand_ConnectForge() when connectForge != null:
return connectForge(_that.kind,_that.url,_that.token);case FfiCommand_ForgeSearch() when forgeSearch != null:
return forgeSearch(_that.account,_that.query);case FfiCommand_DisconnectForge() when disconnectForge != null:
return disconnectForge(_that.account);case FfiCommand_CheckForUpdates() when checkForUpdates != null:
return checkForUpdates(_that.interactive);case FfiCommand_InstallUpdate() when installUpdate != null:
return installUpdate();case FfiCommand_OpenReleasePage() when openReleasePage != null:
return openReleasePage();case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String path)  openRepo,required TResult Function()  refresh,required TResult Function( bool focused)  windowFocused,required TResult Function()  pollWorkingTree,required TResult Function( int index)  selectWorkspace,required TResult Function( int index,  String? repo)  enterWorkspace,required TResult Function( String name)  createWorkspace,required TResult Function( int from,  int to)  moveWorkspace,required TResult Function( int index,  String name,  FfiIdentity? identity,  int? color,  FfiIconChoice? icon)  updateWorkspace,required TResult Function( int index)  deleteWorkspace,required TResult Function( String path)  removeRepoFromWorkspace,required TResult Function( String path,  bool deep)  scanFolder,required TResult Function()  refreshSummaries,required TResult Function( bool shown)  showWorkspaceChanges,required TResult Function()  fetchAll,required TResult Function()  pullAll,required TResult Function()  loadMore,required TResult Function( String oid)  selectCommit,required TResult Function()  selectWorkingTree,required TResult Function()  closeDrawer,required TResult Function( String oid)  checkoutCommit,required TResult Function( List<String> refs,  bool hidden)  setBranchesHidden,required TResult Function( String fullRef)  toggleSolo,required TResult Function()  clearRefFilter,required TResult Function( String name)  switchBranch,required TResult Function( String name)  checkoutRemote,required TResult Function( FfiAutoStashTarget target)  autoStash,required TResult Function( String name,  String? target,  bool checkout)  createBranch,required TResult Function( String name)  deleteBranch,required TResult Function( String name,  String? rev)  createTag,required TResult Function( String name)  deleteTag,required TResult Function( String name)  pushTag,required TResult Function( String oid)  cherryPick,required TResult Function( List<String> oids)  cherryPickCommits,required TResult Function( String oid)  revertCommit,required TResult Function( String oid,  FfiResetMode mode)  resetTo,required TResult Function( String onto)  planRebase,required TResult Function( List<String> oids)  planSquash,required TResult Function( int index,  FfiRebaseAction action)  rebaseSetAction,required TResult Function( int index,  int delta)  rebaseMove,required TResult Function( bool autostash)  runRebase,required TResult Function()  cancelRebase,required TResult Function( String message,  List<String> paths)  saveStash,required TResult Function( int index,  String oid,  bool pop)  applyStash,required TResult Function( int index,  String oid)  dropStash,required TResult Function( String path,  String branch,  String? newFrom,  bool open)  createWorktree,required TResult Function( String name,  bool force)  removeWorktree,required TResult Function()  pruneWorktrees,required TResult Function( String rev)  mergeInto,required TResult Function( FfiConflictOp op)  resolveConflicts,required TResult Function()  abort,required TResult Function( String path)  showConflict,required TResult Function( String path,  int block,  FfiPick pick)  resolveBlock,required TResult Function( String path,  FfiPick pick)  resolveFile,required TResult Function( String path)  markResolved,required TResult Function()  fetch,required TResult Function()  pull,required TResult Function()  push,required TResult Function( String? branch)  forcePush,required TResult Function( String name)  pullBranch,required TResult Function( String name)  pushBranch,required TResult Function()  sync_,required TResult Function( FfiCredentialAnswer? answer)  answerCredentials,required TResult Function( String url)  cloneRepo,required TResult Function( String path)  stageFile,required TResult Function( String path)  unstageFile,required TResult Function( String path)  discardFile,required TResult Function()  stageAll,required TResult Function()  unstageAll,required TResult Function( int index,  String header,  FfiHunkOp op)  applyHunk,required TResult Function( FfiDiffRequest request)  showDiff,required TResult Function()  closeDiff,required TResult Function()  startEdit,required TResult Function( bool dirty)  editDirty,required TResult Function( String text)  saveEdit,required TResult Function()  cancelEdit,required TResult Function( FfiTreeSource? source)  browseFiles,required TResult Function( String path)  openFile,required TResult Function( bool closed)  refreshPulls,required TResult Function( int? number)  selectPull,required TResult Function( String source,  String target,  String title,  String body,  bool draft)  createPull,required TResult Function( int number,  FfiMergeMethod method,  bool deleteBranch)  mergePull,required TResult Function( int number)  closePull,required TResult Function( int number,  FfiReviewVerdict verdict,  String body)  reviewPull,required TResult Function( int number,  String body)  commentPull,required TResult Function( int number)  checkoutPull,required TResult Function( int number)  openPullPage,required TResult Function( String url)  openLink,required TResult Function( bool workflows)  refreshActions,required TResult Function( PlatformInt64? id)  selectRun,required TResult Function( String workflow,  String reference,  List<FfiInputValue> inputs)  dispatchWorkflow,required TResult Function( PlatformInt64 id,  bool failedOnly)  rerunRun,required TResult Function( PlatformInt64 id)  cancelRun,required TResult Function( String message)  commit,required TResult Function( bool on_)  setAmend,required TResult Function( FfiIdentity identity)  saveIdentity,required TResult Function( bool on_)  setFetchPrune,required TResult Function( FfiForgeKind kind,  String? url,  String token)  connectForge,required TResult Function( String account,  String query)  forgeSearch,required TResult Function( String account)  disconnectForge,required TResult Function( bool interactive)  checkForUpdates,required TResult Function()  installUpdate,required TResult Function()  openReleasePage,}) {final _that = this;
switch (_that) {
case FfiCommand_OpenRepo():
return openRepo(_that.path);case FfiCommand_Refresh():
return refresh();case FfiCommand_WindowFocused():
return windowFocused(_that.focused);case FfiCommand_PollWorkingTree():
return pollWorkingTree();case FfiCommand_SelectWorkspace():
return selectWorkspace(_that.index);case FfiCommand_EnterWorkspace():
return enterWorkspace(_that.index,_that.repo);case FfiCommand_CreateWorkspace():
return createWorkspace(_that.name);case FfiCommand_MoveWorkspace():
return moveWorkspace(_that.from,_that.to);case FfiCommand_UpdateWorkspace():
return updateWorkspace(_that.index,_that.name,_that.identity,_that.color,_that.icon);case FfiCommand_DeleteWorkspace():
return deleteWorkspace(_that.index);case FfiCommand_RemoveRepoFromWorkspace():
return removeRepoFromWorkspace(_that.path);case FfiCommand_ScanFolder():
return scanFolder(_that.path,_that.deep);case FfiCommand_RefreshSummaries():
return refreshSummaries();case FfiCommand_ShowWorkspaceChanges():
return showWorkspaceChanges(_that.shown);case FfiCommand_FetchAll():
return fetchAll();case FfiCommand_PullAll():
return pullAll();case FfiCommand_LoadMore():
return loadMore();case FfiCommand_SelectCommit():
return selectCommit(_that.oid);case FfiCommand_SelectWorkingTree():
return selectWorkingTree();case FfiCommand_CloseDrawer():
return closeDrawer();case FfiCommand_CheckoutCommit():
return checkoutCommit(_that.oid);case FfiCommand_SetBranchesHidden():
return setBranchesHidden(_that.refs,_that.hidden);case FfiCommand_ToggleSolo():
return toggleSolo(_that.fullRef);case FfiCommand_ClearRefFilter():
return clearRefFilter();case FfiCommand_SwitchBranch():
return switchBranch(_that.name);case FfiCommand_CheckoutRemote():
return checkoutRemote(_that.name);case FfiCommand_AutoStash():
return autoStash(_that.target);case FfiCommand_CreateBranch():
return createBranch(_that.name,_that.target,_that.checkout);case FfiCommand_DeleteBranch():
return deleteBranch(_that.name);case FfiCommand_CreateTag():
return createTag(_that.name,_that.rev);case FfiCommand_DeleteTag():
return deleteTag(_that.name);case FfiCommand_PushTag():
return pushTag(_that.name);case FfiCommand_CherryPick():
return cherryPick(_that.oid);case FfiCommand_CherryPickCommits():
return cherryPickCommits(_that.oids);case FfiCommand_RevertCommit():
return revertCommit(_that.oid);case FfiCommand_ResetTo():
return resetTo(_that.oid,_that.mode);case FfiCommand_PlanRebase():
return planRebase(_that.onto);case FfiCommand_PlanSquash():
return planSquash(_that.oids);case FfiCommand_RebaseSetAction():
return rebaseSetAction(_that.index,_that.action);case FfiCommand_RebaseMove():
return rebaseMove(_that.index,_that.delta);case FfiCommand_RunRebase():
return runRebase(_that.autostash);case FfiCommand_CancelRebase():
return cancelRebase();case FfiCommand_SaveStash():
return saveStash(_that.message,_that.paths);case FfiCommand_ApplyStash():
return applyStash(_that.index,_that.oid,_that.pop);case FfiCommand_DropStash():
return dropStash(_that.index,_that.oid);case FfiCommand_CreateWorktree():
return createWorktree(_that.path,_that.branch,_that.newFrom,_that.open);case FfiCommand_RemoveWorktree():
return removeWorktree(_that.name,_that.force);case FfiCommand_PruneWorktrees():
return pruneWorktrees();case FfiCommand_MergeInto():
return mergeInto(_that.rev);case FfiCommand_ResolveConflicts():
return resolveConflicts(_that.op);case FfiCommand_Abort():
return abort();case FfiCommand_ShowConflict():
return showConflict(_that.path);case FfiCommand_ResolveBlock():
return resolveBlock(_that.path,_that.block,_that.pick);case FfiCommand_ResolveFile():
return resolveFile(_that.path,_that.pick);case FfiCommand_MarkResolved():
return markResolved(_that.path);case FfiCommand_Fetch():
return fetch();case FfiCommand_Pull():
return pull();case FfiCommand_Push():
return push();case FfiCommand_ForcePush():
return forcePush(_that.branch);case FfiCommand_PullBranch():
return pullBranch(_that.name);case FfiCommand_PushBranch():
return pushBranch(_that.name);case FfiCommand_Sync():
return sync_();case FfiCommand_AnswerCredentials():
return answerCredentials(_that.answer);case FfiCommand_CloneRepo():
return cloneRepo(_that.url);case FfiCommand_StageFile():
return stageFile(_that.path);case FfiCommand_UnstageFile():
return unstageFile(_that.path);case FfiCommand_DiscardFile():
return discardFile(_that.path);case FfiCommand_StageAll():
return stageAll();case FfiCommand_UnstageAll():
return unstageAll();case FfiCommand_ApplyHunk():
return applyHunk(_that.index,_that.header,_that.op);case FfiCommand_ShowDiff():
return showDiff(_that.request);case FfiCommand_CloseDiff():
return closeDiff();case FfiCommand_StartEdit():
return startEdit();case FfiCommand_EditDirty():
return editDirty(_that.dirty);case FfiCommand_SaveEdit():
return saveEdit(_that.text);case FfiCommand_CancelEdit():
return cancelEdit();case FfiCommand_BrowseFiles():
return browseFiles(_that.source);case FfiCommand_OpenFile():
return openFile(_that.path);case FfiCommand_RefreshPulls():
return refreshPulls(_that.closed);case FfiCommand_SelectPull():
return selectPull(_that.number);case FfiCommand_CreatePull():
return createPull(_that.source,_that.target,_that.title,_that.body,_that.draft);case FfiCommand_MergePull():
return mergePull(_that.number,_that.method,_that.deleteBranch);case FfiCommand_ClosePull():
return closePull(_that.number);case FfiCommand_ReviewPull():
return reviewPull(_that.number,_that.verdict,_that.body);case FfiCommand_CommentPull():
return commentPull(_that.number,_that.body);case FfiCommand_CheckoutPull():
return checkoutPull(_that.number);case FfiCommand_OpenPullPage():
return openPullPage(_that.number);case FfiCommand_OpenLink():
return openLink(_that.url);case FfiCommand_RefreshActions():
return refreshActions(_that.workflows);case FfiCommand_SelectRun():
return selectRun(_that.id);case FfiCommand_DispatchWorkflow():
return dispatchWorkflow(_that.workflow,_that.reference,_that.inputs);case FfiCommand_RerunRun():
return rerunRun(_that.id,_that.failedOnly);case FfiCommand_CancelRun():
return cancelRun(_that.id);case FfiCommand_Commit():
return commit(_that.message);case FfiCommand_SetAmend():
return setAmend(_that.on_);case FfiCommand_SaveIdentity():
return saveIdentity(_that.identity);case FfiCommand_SetFetchPrune():
return setFetchPrune(_that.on_);case FfiCommand_ConnectForge():
return connectForge(_that.kind,_that.url,_that.token);case FfiCommand_ForgeSearch():
return forgeSearch(_that.account,_that.query);case FfiCommand_DisconnectForge():
return disconnectForge(_that.account);case FfiCommand_CheckForUpdates():
return checkForUpdates(_that.interactive);case FfiCommand_InstallUpdate():
return installUpdate();case FfiCommand_OpenReleasePage():
return openReleasePage();}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String path)?  openRepo,TResult? Function()?  refresh,TResult? Function( bool focused)?  windowFocused,TResult? Function()?  pollWorkingTree,TResult? Function( int index)?  selectWorkspace,TResult? Function( int index,  String? repo)?  enterWorkspace,TResult? Function( String name)?  createWorkspace,TResult? Function( int from,  int to)?  moveWorkspace,TResult? Function( int index,  String name,  FfiIdentity? identity,  int? color,  FfiIconChoice? icon)?  updateWorkspace,TResult? Function( int index)?  deleteWorkspace,TResult? Function( String path)?  removeRepoFromWorkspace,TResult? Function( String path,  bool deep)?  scanFolder,TResult? Function()?  refreshSummaries,TResult? Function( bool shown)?  showWorkspaceChanges,TResult? Function()?  fetchAll,TResult? Function()?  pullAll,TResult? Function()?  loadMore,TResult? Function( String oid)?  selectCommit,TResult? Function()?  selectWorkingTree,TResult? Function()?  closeDrawer,TResult? Function( String oid)?  checkoutCommit,TResult? Function( List<String> refs,  bool hidden)?  setBranchesHidden,TResult? Function( String fullRef)?  toggleSolo,TResult? Function()?  clearRefFilter,TResult? Function( String name)?  switchBranch,TResult? Function( String name)?  checkoutRemote,TResult? Function( FfiAutoStashTarget target)?  autoStash,TResult? Function( String name,  String? target,  bool checkout)?  createBranch,TResult? Function( String name)?  deleteBranch,TResult? Function( String name,  String? rev)?  createTag,TResult? Function( String name)?  deleteTag,TResult? Function( String name)?  pushTag,TResult? Function( String oid)?  cherryPick,TResult? Function( List<String> oids)?  cherryPickCommits,TResult? Function( String oid)?  revertCommit,TResult? Function( String oid,  FfiResetMode mode)?  resetTo,TResult? Function( String onto)?  planRebase,TResult? Function( List<String> oids)?  planSquash,TResult? Function( int index,  FfiRebaseAction action)?  rebaseSetAction,TResult? Function( int index,  int delta)?  rebaseMove,TResult? Function( bool autostash)?  runRebase,TResult? Function()?  cancelRebase,TResult? Function( String message,  List<String> paths)?  saveStash,TResult? Function( int index,  String oid,  bool pop)?  applyStash,TResult? Function( int index,  String oid)?  dropStash,TResult? Function( String path,  String branch,  String? newFrom,  bool open)?  createWorktree,TResult? Function( String name,  bool force)?  removeWorktree,TResult? Function()?  pruneWorktrees,TResult? Function( String rev)?  mergeInto,TResult? Function( FfiConflictOp op)?  resolveConflicts,TResult? Function()?  abort,TResult? Function( String path)?  showConflict,TResult? Function( String path,  int block,  FfiPick pick)?  resolveBlock,TResult? Function( String path,  FfiPick pick)?  resolveFile,TResult? Function( String path)?  markResolved,TResult? Function()?  fetch,TResult? Function()?  pull,TResult? Function()?  push,TResult? Function( String? branch)?  forcePush,TResult? Function( String name)?  pullBranch,TResult? Function( String name)?  pushBranch,TResult? Function()?  sync_,TResult? Function( FfiCredentialAnswer? answer)?  answerCredentials,TResult? Function( String url)?  cloneRepo,TResult? Function( String path)?  stageFile,TResult? Function( String path)?  unstageFile,TResult? Function( String path)?  discardFile,TResult? Function()?  stageAll,TResult? Function()?  unstageAll,TResult? Function( int index,  String header,  FfiHunkOp op)?  applyHunk,TResult? Function( FfiDiffRequest request)?  showDiff,TResult? Function()?  closeDiff,TResult? Function()?  startEdit,TResult? Function( bool dirty)?  editDirty,TResult? Function( String text)?  saveEdit,TResult? Function()?  cancelEdit,TResult? Function( FfiTreeSource? source)?  browseFiles,TResult? Function( String path)?  openFile,TResult? Function( bool closed)?  refreshPulls,TResult? Function( int? number)?  selectPull,TResult? Function( String source,  String target,  String title,  String body,  bool draft)?  createPull,TResult? Function( int number,  FfiMergeMethod method,  bool deleteBranch)?  mergePull,TResult? Function( int number)?  closePull,TResult? Function( int number,  FfiReviewVerdict verdict,  String body)?  reviewPull,TResult? Function( int number,  String body)?  commentPull,TResult? Function( int number)?  checkoutPull,TResult? Function( int number)?  openPullPage,TResult? Function( String url)?  openLink,TResult? Function( bool workflows)?  refreshActions,TResult? Function( PlatformInt64? id)?  selectRun,TResult? Function( String workflow,  String reference,  List<FfiInputValue> inputs)?  dispatchWorkflow,TResult? Function( PlatformInt64 id,  bool failedOnly)?  rerunRun,TResult? Function( PlatformInt64 id)?  cancelRun,TResult? Function( String message)?  commit,TResult? Function( bool on_)?  setAmend,TResult? Function( FfiIdentity identity)?  saveIdentity,TResult? Function( bool on_)?  setFetchPrune,TResult? Function( FfiForgeKind kind,  String? url,  String token)?  connectForge,TResult? Function( String account,  String query)?  forgeSearch,TResult? Function( String account)?  disconnectForge,TResult? Function( bool interactive)?  checkForUpdates,TResult? Function()?  installUpdate,TResult? Function()?  openReleasePage,}) {final _that = this;
switch (_that) {
case FfiCommand_OpenRepo() when openRepo != null:
return openRepo(_that.path);case FfiCommand_Refresh() when refresh != null:
return refresh();case FfiCommand_WindowFocused() when windowFocused != null:
return windowFocused(_that.focused);case FfiCommand_PollWorkingTree() when pollWorkingTree != null:
return pollWorkingTree();case FfiCommand_SelectWorkspace() when selectWorkspace != null:
return selectWorkspace(_that.index);case FfiCommand_EnterWorkspace() when enterWorkspace != null:
return enterWorkspace(_that.index,_that.repo);case FfiCommand_CreateWorkspace() when createWorkspace != null:
return createWorkspace(_that.name);case FfiCommand_MoveWorkspace() when moveWorkspace != null:
return moveWorkspace(_that.from,_that.to);case FfiCommand_UpdateWorkspace() when updateWorkspace != null:
return updateWorkspace(_that.index,_that.name,_that.identity,_that.color,_that.icon);case FfiCommand_DeleteWorkspace() when deleteWorkspace != null:
return deleteWorkspace(_that.index);case FfiCommand_RemoveRepoFromWorkspace() when removeRepoFromWorkspace != null:
return removeRepoFromWorkspace(_that.path);case FfiCommand_ScanFolder() when scanFolder != null:
return scanFolder(_that.path,_that.deep);case FfiCommand_RefreshSummaries() when refreshSummaries != null:
return refreshSummaries();case FfiCommand_ShowWorkspaceChanges() when showWorkspaceChanges != null:
return showWorkspaceChanges(_that.shown);case FfiCommand_FetchAll() when fetchAll != null:
return fetchAll();case FfiCommand_PullAll() when pullAll != null:
return pullAll();case FfiCommand_LoadMore() when loadMore != null:
return loadMore();case FfiCommand_SelectCommit() when selectCommit != null:
return selectCommit(_that.oid);case FfiCommand_SelectWorkingTree() when selectWorkingTree != null:
return selectWorkingTree();case FfiCommand_CloseDrawer() when closeDrawer != null:
return closeDrawer();case FfiCommand_CheckoutCommit() when checkoutCommit != null:
return checkoutCommit(_that.oid);case FfiCommand_SetBranchesHidden() when setBranchesHidden != null:
return setBranchesHidden(_that.refs,_that.hidden);case FfiCommand_ToggleSolo() when toggleSolo != null:
return toggleSolo(_that.fullRef);case FfiCommand_ClearRefFilter() when clearRefFilter != null:
return clearRefFilter();case FfiCommand_SwitchBranch() when switchBranch != null:
return switchBranch(_that.name);case FfiCommand_CheckoutRemote() when checkoutRemote != null:
return checkoutRemote(_that.name);case FfiCommand_AutoStash() when autoStash != null:
return autoStash(_that.target);case FfiCommand_CreateBranch() when createBranch != null:
return createBranch(_that.name,_that.target,_that.checkout);case FfiCommand_DeleteBranch() when deleteBranch != null:
return deleteBranch(_that.name);case FfiCommand_CreateTag() when createTag != null:
return createTag(_that.name,_that.rev);case FfiCommand_DeleteTag() when deleteTag != null:
return deleteTag(_that.name);case FfiCommand_PushTag() when pushTag != null:
return pushTag(_that.name);case FfiCommand_CherryPick() when cherryPick != null:
return cherryPick(_that.oid);case FfiCommand_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that.oids);case FfiCommand_RevertCommit() when revertCommit != null:
return revertCommit(_that.oid);case FfiCommand_ResetTo() when resetTo != null:
return resetTo(_that.oid,_that.mode);case FfiCommand_PlanRebase() when planRebase != null:
return planRebase(_that.onto);case FfiCommand_PlanSquash() when planSquash != null:
return planSquash(_that.oids);case FfiCommand_RebaseSetAction() when rebaseSetAction != null:
return rebaseSetAction(_that.index,_that.action);case FfiCommand_RebaseMove() when rebaseMove != null:
return rebaseMove(_that.index,_that.delta);case FfiCommand_RunRebase() when runRebase != null:
return runRebase(_that.autostash);case FfiCommand_CancelRebase() when cancelRebase != null:
return cancelRebase();case FfiCommand_SaveStash() when saveStash != null:
return saveStash(_that.message,_that.paths);case FfiCommand_ApplyStash() when applyStash != null:
return applyStash(_that.index,_that.oid,_that.pop);case FfiCommand_DropStash() when dropStash != null:
return dropStash(_that.index,_that.oid);case FfiCommand_CreateWorktree() when createWorktree != null:
return createWorktree(_that.path,_that.branch,_that.newFrom,_that.open);case FfiCommand_RemoveWorktree() when removeWorktree != null:
return removeWorktree(_that.name,_that.force);case FfiCommand_PruneWorktrees() when pruneWorktrees != null:
return pruneWorktrees();case FfiCommand_MergeInto() when mergeInto != null:
return mergeInto(_that.rev);case FfiCommand_ResolveConflicts() when resolveConflicts != null:
return resolveConflicts(_that.op);case FfiCommand_Abort() when abort != null:
return abort();case FfiCommand_ShowConflict() when showConflict != null:
return showConflict(_that.path);case FfiCommand_ResolveBlock() when resolveBlock != null:
return resolveBlock(_that.path,_that.block,_that.pick);case FfiCommand_ResolveFile() when resolveFile != null:
return resolveFile(_that.path,_that.pick);case FfiCommand_MarkResolved() when markResolved != null:
return markResolved(_that.path);case FfiCommand_Fetch() when fetch != null:
return fetch();case FfiCommand_Pull() when pull != null:
return pull();case FfiCommand_Push() when push != null:
return push();case FfiCommand_ForcePush() when forcePush != null:
return forcePush(_that.branch);case FfiCommand_PullBranch() when pullBranch != null:
return pullBranch(_that.name);case FfiCommand_PushBranch() when pushBranch != null:
return pushBranch(_that.name);case FfiCommand_Sync() when sync_ != null:
return sync_();case FfiCommand_AnswerCredentials() when answerCredentials != null:
return answerCredentials(_that.answer);case FfiCommand_CloneRepo() when cloneRepo != null:
return cloneRepo(_that.url);case FfiCommand_StageFile() when stageFile != null:
return stageFile(_that.path);case FfiCommand_UnstageFile() when unstageFile != null:
return unstageFile(_that.path);case FfiCommand_DiscardFile() when discardFile != null:
return discardFile(_that.path);case FfiCommand_StageAll() when stageAll != null:
return stageAll();case FfiCommand_UnstageAll() when unstageAll != null:
return unstageAll();case FfiCommand_ApplyHunk() when applyHunk != null:
return applyHunk(_that.index,_that.header,_that.op);case FfiCommand_ShowDiff() when showDiff != null:
return showDiff(_that.request);case FfiCommand_CloseDiff() when closeDiff != null:
return closeDiff();case FfiCommand_StartEdit() when startEdit != null:
return startEdit();case FfiCommand_EditDirty() when editDirty != null:
return editDirty(_that.dirty);case FfiCommand_SaveEdit() when saveEdit != null:
return saveEdit(_that.text);case FfiCommand_CancelEdit() when cancelEdit != null:
return cancelEdit();case FfiCommand_BrowseFiles() when browseFiles != null:
return browseFiles(_that.source);case FfiCommand_OpenFile() when openFile != null:
return openFile(_that.path);case FfiCommand_RefreshPulls() when refreshPulls != null:
return refreshPulls(_that.closed);case FfiCommand_SelectPull() when selectPull != null:
return selectPull(_that.number);case FfiCommand_CreatePull() when createPull != null:
return createPull(_that.source,_that.target,_that.title,_that.body,_that.draft);case FfiCommand_MergePull() when mergePull != null:
return mergePull(_that.number,_that.method,_that.deleteBranch);case FfiCommand_ClosePull() when closePull != null:
return closePull(_that.number);case FfiCommand_ReviewPull() when reviewPull != null:
return reviewPull(_that.number,_that.verdict,_that.body);case FfiCommand_CommentPull() when commentPull != null:
return commentPull(_that.number,_that.body);case FfiCommand_CheckoutPull() when checkoutPull != null:
return checkoutPull(_that.number);case FfiCommand_OpenPullPage() when openPullPage != null:
return openPullPage(_that.number);case FfiCommand_OpenLink() when openLink != null:
return openLink(_that.url);case FfiCommand_RefreshActions() when refreshActions != null:
return refreshActions(_that.workflows);case FfiCommand_SelectRun() when selectRun != null:
return selectRun(_that.id);case FfiCommand_DispatchWorkflow() when dispatchWorkflow != null:
return dispatchWorkflow(_that.workflow,_that.reference,_that.inputs);case FfiCommand_RerunRun() when rerunRun != null:
return rerunRun(_that.id,_that.failedOnly);case FfiCommand_CancelRun() when cancelRun != null:
return cancelRun(_that.id);case FfiCommand_Commit() when commit != null:
return commit(_that.message);case FfiCommand_SetAmend() when setAmend != null:
return setAmend(_that.on_);case FfiCommand_SaveIdentity() when saveIdentity != null:
return saveIdentity(_that.identity);case FfiCommand_SetFetchPrune() when setFetchPrune != null:
return setFetchPrune(_that.on_);case FfiCommand_ConnectForge() when connectForge != null:
return connectForge(_that.kind,_that.url,_that.token);case FfiCommand_ForgeSearch() when forgeSearch != null:
return forgeSearch(_that.account,_that.query);case FfiCommand_DisconnectForge() when disconnectForge != null:
return disconnectForge(_that.account);case FfiCommand_CheckForUpdates() when checkForUpdates != null:
return checkForUpdates(_that.interactive);case FfiCommand_InstallUpdate() when installUpdate != null:
return installUpdate();case FfiCommand_OpenReleasePage() when openReleasePage != null:
return openReleasePage();case _:
  return null;

}
}

}

/// @nodoc


class FfiCommand_OpenRepo extends FfiCommand {
  const FfiCommand_OpenRepo({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_OpenRepoCopyWith<FfiCommand_OpenRepo> get copyWith => _$FfiCommand_OpenRepoCopyWithImpl<FfiCommand_OpenRepo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_OpenRepo&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.openRepo(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_OpenRepoCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_OpenRepoCopyWith(FfiCommand_OpenRepo value, $Res Function(FfiCommand_OpenRepo) _then) = _$FfiCommand_OpenRepoCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_OpenRepoCopyWithImpl<$Res>
    implements $FfiCommand_OpenRepoCopyWith<$Res> {
  _$FfiCommand_OpenRepoCopyWithImpl(this._self, this._then);

  final FfiCommand_OpenRepo _self;
  final $Res Function(FfiCommand_OpenRepo) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_OpenRepo(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_Refresh extends FfiCommand {
  const FfiCommand_Refresh(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Refresh);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.refresh()';
}


}




/// @nodoc


class FfiCommand_WindowFocused extends FfiCommand {
  const FfiCommand_WindowFocused({required this.focused}): super._();
  

 final  bool focused;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_WindowFocusedCopyWith<FfiCommand_WindowFocused> get copyWith => _$FfiCommand_WindowFocusedCopyWithImpl<FfiCommand_WindowFocused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_WindowFocused&&(identical(other.focused, focused) || other.focused == focused));
}


@override
int get hashCode {
    return Object.hash(runtimeType,focused);
}

@override
String toString() {
    return 'FfiCommand.windowFocused(focused: $focused)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_WindowFocusedCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_WindowFocusedCopyWith(FfiCommand_WindowFocused value, $Res Function(FfiCommand_WindowFocused) _then) = _$FfiCommand_WindowFocusedCopyWithImpl;
@useResult
$Res call({
 bool focused
});




}
/// @nodoc
class _$FfiCommand_WindowFocusedCopyWithImpl<$Res>
    implements $FfiCommand_WindowFocusedCopyWith<$Res> {
  _$FfiCommand_WindowFocusedCopyWithImpl(this._self, this._then);

  final FfiCommand_WindowFocused _self;
  final $Res Function(FfiCommand_WindowFocused) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? focused = null,}) {
  return _then(FfiCommand_WindowFocused(
focused: null == focused ? _self.focused : focused // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_PollWorkingTree extends FfiCommand {
  const FfiCommand_PollWorkingTree(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PollWorkingTree);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.pollWorkingTree()';
}


}




/// @nodoc


class FfiCommand_SelectWorkspace extends FfiCommand {
  const FfiCommand_SelectWorkspace({required this.index}): super._();
  

 final  int index;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SelectWorkspaceCopyWith<FfiCommand_SelectWorkspace> get copyWith => _$FfiCommand_SelectWorkspaceCopyWithImpl<FfiCommand_SelectWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SelectWorkspace&&(identical(other.index, index) || other.index == index));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index);
}

@override
String toString() {
    return 'FfiCommand.selectWorkspace(index: $index)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SelectWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SelectWorkspaceCopyWith(FfiCommand_SelectWorkspace value, $Res Function(FfiCommand_SelectWorkspace) _then) = _$FfiCommand_SelectWorkspaceCopyWithImpl;
@useResult
$Res call({
 int index
});




}
/// @nodoc
class _$FfiCommand_SelectWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_SelectWorkspaceCopyWith<$Res> {
  _$FfiCommand_SelectWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_SelectWorkspace _self;
  final $Res Function(FfiCommand_SelectWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,}) {
  return _then(FfiCommand_SelectWorkspace(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_EnterWorkspace extends FfiCommand {
  const FfiCommand_EnterWorkspace({required this.index, this.repo}): super._();
  

 final  int index;
 final  String? repo;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_EnterWorkspaceCopyWith<FfiCommand_EnterWorkspace> get copyWith => _$FfiCommand_EnterWorkspaceCopyWithImpl<FfiCommand_EnterWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_EnterWorkspace&&(identical(other.index, index) || other.index == index)&&(identical(other.repo, repo) || other.repo == repo));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,repo);
}

@override
String toString() {
    return 'FfiCommand.enterWorkspace(index: $index, repo: $repo)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_EnterWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_EnterWorkspaceCopyWith(FfiCommand_EnterWorkspace value, $Res Function(FfiCommand_EnterWorkspace) _then) = _$FfiCommand_EnterWorkspaceCopyWithImpl;
@useResult
$Res call({
 int index, String? repo
});




}
/// @nodoc
class _$FfiCommand_EnterWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_EnterWorkspaceCopyWith<$Res> {
  _$FfiCommand_EnterWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_EnterWorkspace _self;
  final $Res Function(FfiCommand_EnterWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? repo = freezed,}) {
  return _then(FfiCommand_EnterWorkspace(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,repo: freezed == repo ? _self.repo : repo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class FfiCommand_CreateWorkspace extends FfiCommand {
  const FfiCommand_CreateWorkspace({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CreateWorkspaceCopyWith<FfiCommand_CreateWorkspace> get copyWith => _$FfiCommand_CreateWorkspaceCopyWithImpl<FfiCommand_CreateWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CreateWorkspace&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.createWorkspace(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CreateWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CreateWorkspaceCopyWith(FfiCommand_CreateWorkspace value, $Res Function(FfiCommand_CreateWorkspace) _then) = _$FfiCommand_CreateWorkspaceCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_CreateWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_CreateWorkspaceCopyWith<$Res> {
  _$FfiCommand_CreateWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_CreateWorkspace _self;
  final $Res Function(FfiCommand_CreateWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_CreateWorkspace(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_MoveWorkspace extends FfiCommand {
  const FfiCommand_MoveWorkspace({required this.from, required this.to}): super._();
  

 final  int from;
 final  int to;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_MoveWorkspaceCopyWith<FfiCommand_MoveWorkspace> get copyWith => _$FfiCommand_MoveWorkspaceCopyWithImpl<FfiCommand_MoveWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_MoveWorkspace&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to));
}


@override
int get hashCode {
    return Object.hash(runtimeType,from,to);
}

@override
String toString() {
    return 'FfiCommand.moveWorkspace(from: $from, to: $to)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_MoveWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_MoveWorkspaceCopyWith(FfiCommand_MoveWorkspace value, $Res Function(FfiCommand_MoveWorkspace) _then) = _$FfiCommand_MoveWorkspaceCopyWithImpl;
@useResult
$Res call({
 int from, int to
});




}
/// @nodoc
class _$FfiCommand_MoveWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_MoveWorkspaceCopyWith<$Res> {
  _$FfiCommand_MoveWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_MoveWorkspace _self;
  final $Res Function(FfiCommand_MoveWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? from = null,Object? to = null,}) {
  return _then(FfiCommand_MoveWorkspace(
from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as int,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_UpdateWorkspace extends FfiCommand {
  const FfiCommand_UpdateWorkspace({required this.index, required this.name, this.identity, this.color, this.icon}): super._();
  

 final  int index;
 final  String name;
 final  FfiIdentity? identity;
 final  int? color;
 final  FfiIconChoice? icon;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_UpdateWorkspaceCopyWith<FfiCommand_UpdateWorkspace> get copyWith => _$FfiCommand_UpdateWorkspaceCopyWithImpl<FfiCommand_UpdateWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_UpdateWorkspace&&(identical(other.index, index) || other.index == index)&&(identical(other.name, name) || other.name == name)&&(identical(other.identity, identity) || other.identity == identity)&&(identical(other.color, color) || other.color == color)&&(identical(other.icon, icon) || other.icon == icon));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,name,identity,color,icon);
}

@override
String toString() {
    return 'FfiCommand.updateWorkspace(index: $index, name: $name, identity: $identity, color: $color, icon: $icon)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_UpdateWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_UpdateWorkspaceCopyWith(FfiCommand_UpdateWorkspace value, $Res Function(FfiCommand_UpdateWorkspace) _then) = _$FfiCommand_UpdateWorkspaceCopyWithImpl;
@useResult
$Res call({
 int index, String name, FfiIdentity? identity, int? color, FfiIconChoice? icon
});


$FfiIconChoiceCopyWith<$Res>? get icon;

}
/// @nodoc
class _$FfiCommand_UpdateWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_UpdateWorkspaceCopyWith<$Res> {
  _$FfiCommand_UpdateWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_UpdateWorkspace _self;
  final $Res Function(FfiCommand_UpdateWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? name = null,Object? identity = freezed,Object? color = freezed,Object? icon = freezed,}) {
  return _then(FfiCommand_UpdateWorkspace(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,identity: freezed == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as FfiIdentity?,color: freezed == color ? _self.color : color // ignore: cast_nullable_to_non_nullable
as int?,icon: freezed == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as FfiIconChoice?,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiIconChoiceCopyWith<$Res>? get icon {
    if (_self.icon == null) {
    return null;
  }

  return $FfiIconChoiceCopyWith<$Res>(_self.icon!, (value) {
    return _then(_self.copyWith(icon: value));
  });
}
}

/// @nodoc


class FfiCommand_DeleteWorkspace extends FfiCommand {
  const FfiCommand_DeleteWorkspace({required this.index}): super._();
  

 final  int index;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DeleteWorkspaceCopyWith<FfiCommand_DeleteWorkspace> get copyWith => _$FfiCommand_DeleteWorkspaceCopyWithImpl<FfiCommand_DeleteWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DeleteWorkspace&&(identical(other.index, index) || other.index == index));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index);
}

@override
String toString() {
    return 'FfiCommand.deleteWorkspace(index: $index)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DeleteWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DeleteWorkspaceCopyWith(FfiCommand_DeleteWorkspace value, $Res Function(FfiCommand_DeleteWorkspace) _then) = _$FfiCommand_DeleteWorkspaceCopyWithImpl;
@useResult
$Res call({
 int index
});




}
/// @nodoc
class _$FfiCommand_DeleteWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_DeleteWorkspaceCopyWith<$Res> {
  _$FfiCommand_DeleteWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_DeleteWorkspace _self;
  final $Res Function(FfiCommand_DeleteWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,}) {
  return _then(FfiCommand_DeleteWorkspace(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_RemoveRepoFromWorkspace extends FfiCommand {
  const FfiCommand_RemoveRepoFromWorkspace({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RemoveRepoFromWorkspaceCopyWith<FfiCommand_RemoveRepoFromWorkspace> get copyWith => _$FfiCommand_RemoveRepoFromWorkspaceCopyWithImpl<FfiCommand_RemoveRepoFromWorkspace>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RemoveRepoFromWorkspace&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.removeRepoFromWorkspace(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RemoveRepoFromWorkspaceCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RemoveRepoFromWorkspaceCopyWith(FfiCommand_RemoveRepoFromWorkspace value, $Res Function(FfiCommand_RemoveRepoFromWorkspace) _then) = _$FfiCommand_RemoveRepoFromWorkspaceCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_RemoveRepoFromWorkspaceCopyWithImpl<$Res>
    implements $FfiCommand_RemoveRepoFromWorkspaceCopyWith<$Res> {
  _$FfiCommand_RemoveRepoFromWorkspaceCopyWithImpl(this._self, this._then);

  final FfiCommand_RemoveRepoFromWorkspace _self;
  final $Res Function(FfiCommand_RemoveRepoFromWorkspace) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_RemoveRepoFromWorkspace(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ScanFolder extends FfiCommand {
  const FfiCommand_ScanFolder({required this.path, required this.deep}): super._();
  

 final  String path;
 final  bool deep;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ScanFolderCopyWith<FfiCommand_ScanFolder> get copyWith => _$FfiCommand_ScanFolderCopyWithImpl<FfiCommand_ScanFolder>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ScanFolder&&(identical(other.path, path) || other.path == path)&&(identical(other.deep, deep) || other.deep == deep));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,deep);
}

@override
String toString() {
    return 'FfiCommand.scanFolder(path: $path, deep: $deep)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ScanFolderCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ScanFolderCopyWith(FfiCommand_ScanFolder value, $Res Function(FfiCommand_ScanFolder) _then) = _$FfiCommand_ScanFolderCopyWithImpl;
@useResult
$Res call({
 String path, bool deep
});




}
/// @nodoc
class _$FfiCommand_ScanFolderCopyWithImpl<$Res>
    implements $FfiCommand_ScanFolderCopyWith<$Res> {
  _$FfiCommand_ScanFolderCopyWithImpl(this._self, this._then);

  final FfiCommand_ScanFolder _self;
  final $Res Function(FfiCommand_ScanFolder) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,Object? deep = null,}) {
  return _then(FfiCommand_ScanFolder(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,deep: null == deep ? _self.deep : deep // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_RefreshSummaries extends FfiCommand {
  const FfiCommand_RefreshSummaries(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RefreshSummaries);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.refreshSummaries()';
}


}




/// @nodoc


class FfiCommand_ShowWorkspaceChanges extends FfiCommand {
  const FfiCommand_ShowWorkspaceChanges({required this.shown}): super._();
  

 final  bool shown;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ShowWorkspaceChangesCopyWith<FfiCommand_ShowWorkspaceChanges> get copyWith => _$FfiCommand_ShowWorkspaceChangesCopyWithImpl<FfiCommand_ShowWorkspaceChanges>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ShowWorkspaceChanges&&(identical(other.shown, shown) || other.shown == shown));
}


@override
int get hashCode {
    return Object.hash(runtimeType,shown);
}

@override
String toString() {
    return 'FfiCommand.showWorkspaceChanges(shown: $shown)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ShowWorkspaceChangesCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ShowWorkspaceChangesCopyWith(FfiCommand_ShowWorkspaceChanges value, $Res Function(FfiCommand_ShowWorkspaceChanges) _then) = _$FfiCommand_ShowWorkspaceChangesCopyWithImpl;
@useResult
$Res call({
 bool shown
});




}
/// @nodoc
class _$FfiCommand_ShowWorkspaceChangesCopyWithImpl<$Res>
    implements $FfiCommand_ShowWorkspaceChangesCopyWith<$Res> {
  _$FfiCommand_ShowWorkspaceChangesCopyWithImpl(this._self, this._then);

  final FfiCommand_ShowWorkspaceChanges _self;
  final $Res Function(FfiCommand_ShowWorkspaceChanges) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? shown = null,}) {
  return _then(FfiCommand_ShowWorkspaceChanges(
shown: null == shown ? _self.shown : shown // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_FetchAll extends FfiCommand {
  const FfiCommand_FetchAll(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_FetchAll);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.fetchAll()';
}


}




/// @nodoc


class FfiCommand_PullAll extends FfiCommand {
  const FfiCommand_PullAll(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PullAll);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.pullAll()';
}


}




/// @nodoc


class FfiCommand_LoadMore extends FfiCommand {
  const FfiCommand_LoadMore(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_LoadMore);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.loadMore()';
}


}




/// @nodoc


class FfiCommand_SelectCommit extends FfiCommand {
  const FfiCommand_SelectCommit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SelectCommitCopyWith<FfiCommand_SelectCommit> get copyWith => _$FfiCommand_SelectCommitCopyWithImpl<FfiCommand_SelectCommit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SelectCommit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiCommand.selectCommit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SelectCommitCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SelectCommitCopyWith(FfiCommand_SelectCommit value, $Res Function(FfiCommand_SelectCommit) _then) = _$FfiCommand_SelectCommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiCommand_SelectCommitCopyWithImpl<$Res>
    implements $FfiCommand_SelectCommitCopyWith<$Res> {
  _$FfiCommand_SelectCommitCopyWithImpl(this._self, this._then);

  final FfiCommand_SelectCommit _self;
  final $Res Function(FfiCommand_SelectCommit) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiCommand_SelectCommit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_SelectWorkingTree extends FfiCommand {
  const FfiCommand_SelectWorkingTree(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SelectWorkingTree);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.selectWorkingTree()';
}


}




/// @nodoc


class FfiCommand_CloseDrawer extends FfiCommand {
  const FfiCommand_CloseDrawer(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CloseDrawer);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.closeDrawer()';
}


}




/// @nodoc


class FfiCommand_CheckoutCommit extends FfiCommand {
  const FfiCommand_CheckoutCommit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CheckoutCommitCopyWith<FfiCommand_CheckoutCommit> get copyWith => _$FfiCommand_CheckoutCommitCopyWithImpl<FfiCommand_CheckoutCommit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CheckoutCommit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiCommand.checkoutCommit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CheckoutCommitCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CheckoutCommitCopyWith(FfiCommand_CheckoutCommit value, $Res Function(FfiCommand_CheckoutCommit) _then) = _$FfiCommand_CheckoutCommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiCommand_CheckoutCommitCopyWithImpl<$Res>
    implements $FfiCommand_CheckoutCommitCopyWith<$Res> {
  _$FfiCommand_CheckoutCommitCopyWithImpl(this._self, this._then);

  final FfiCommand_CheckoutCommit _self;
  final $Res Function(FfiCommand_CheckoutCommit) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiCommand_CheckoutCommit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_SetBranchesHidden extends FfiCommand {
  const FfiCommand_SetBranchesHidden({required  List<String> refs, required this.hidden}): _refs = refs,super._();
  

 final  List<String> _refs;
 List<String> get refs {
  if (_refs is EqualUnmodifiableListView) return _refs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_refs);
}

 final  bool hidden;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SetBranchesHiddenCopyWith<FfiCommand_SetBranchesHidden> get copyWith => _$FfiCommand_SetBranchesHiddenCopyWithImpl<FfiCommand_SetBranchesHidden>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SetBranchesHidden&&const DeepCollectionEquality().equals(other.refs, _refs)&&(identical(other.hidden, hidden) || other.hidden == hidden));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_refs),hidden);
}

@override
String toString() {
    return 'FfiCommand.setBranchesHidden(refs: $refs, hidden: $hidden)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SetBranchesHiddenCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SetBranchesHiddenCopyWith(FfiCommand_SetBranchesHidden value, $Res Function(FfiCommand_SetBranchesHidden) _then) = _$FfiCommand_SetBranchesHiddenCopyWithImpl;
@useResult
$Res call({
 List<String> refs, bool hidden
});




}
/// @nodoc
class _$FfiCommand_SetBranchesHiddenCopyWithImpl<$Res>
    implements $FfiCommand_SetBranchesHiddenCopyWith<$Res> {
  _$FfiCommand_SetBranchesHiddenCopyWithImpl(this._self, this._then);

  final FfiCommand_SetBranchesHidden _self;
  final $Res Function(FfiCommand_SetBranchesHidden) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? refs = null,Object? hidden = null,}) {
  return _then(FfiCommand_SetBranchesHidden(
refs: null == refs ? _self._refs : refs // ignore: cast_nullable_to_non_nullable
as List<String>,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_ToggleSolo extends FfiCommand {
  const FfiCommand_ToggleSolo({required this.fullRef}): super._();
  

 final  String fullRef;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ToggleSoloCopyWith<FfiCommand_ToggleSolo> get copyWith => _$FfiCommand_ToggleSoloCopyWithImpl<FfiCommand_ToggleSolo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ToggleSolo&&(identical(other.fullRef, fullRef) || other.fullRef == fullRef));
}


@override
int get hashCode {
    return Object.hash(runtimeType,fullRef);
}

@override
String toString() {
    return 'FfiCommand.toggleSolo(fullRef: $fullRef)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ToggleSoloCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ToggleSoloCopyWith(FfiCommand_ToggleSolo value, $Res Function(FfiCommand_ToggleSolo) _then) = _$FfiCommand_ToggleSoloCopyWithImpl;
@useResult
$Res call({
 String fullRef
});




}
/// @nodoc
class _$FfiCommand_ToggleSoloCopyWithImpl<$Res>
    implements $FfiCommand_ToggleSoloCopyWith<$Res> {
  _$FfiCommand_ToggleSoloCopyWithImpl(this._self, this._then);

  final FfiCommand_ToggleSolo _self;
  final $Res Function(FfiCommand_ToggleSolo) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? fullRef = null,}) {
  return _then(FfiCommand_ToggleSolo(
fullRef: null == fullRef ? _self.fullRef : fullRef // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ClearRefFilter extends FfiCommand {
  const FfiCommand_ClearRefFilter(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ClearRefFilter);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.clearRefFilter()';
}


}




/// @nodoc


class FfiCommand_SwitchBranch extends FfiCommand {
  const FfiCommand_SwitchBranch({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SwitchBranchCopyWith<FfiCommand_SwitchBranch> get copyWith => _$FfiCommand_SwitchBranchCopyWithImpl<FfiCommand_SwitchBranch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SwitchBranch&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.switchBranch(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SwitchBranchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SwitchBranchCopyWith(FfiCommand_SwitchBranch value, $Res Function(FfiCommand_SwitchBranch) _then) = _$FfiCommand_SwitchBranchCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_SwitchBranchCopyWithImpl<$Res>
    implements $FfiCommand_SwitchBranchCopyWith<$Res> {
  _$FfiCommand_SwitchBranchCopyWithImpl(this._self, this._then);

  final FfiCommand_SwitchBranch _self;
  final $Res Function(FfiCommand_SwitchBranch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_SwitchBranch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CheckoutRemote extends FfiCommand {
  const FfiCommand_CheckoutRemote({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CheckoutRemoteCopyWith<FfiCommand_CheckoutRemote> get copyWith => _$FfiCommand_CheckoutRemoteCopyWithImpl<FfiCommand_CheckoutRemote>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CheckoutRemote&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.checkoutRemote(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CheckoutRemoteCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CheckoutRemoteCopyWith(FfiCommand_CheckoutRemote value, $Res Function(FfiCommand_CheckoutRemote) _then) = _$FfiCommand_CheckoutRemoteCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_CheckoutRemoteCopyWithImpl<$Res>
    implements $FfiCommand_CheckoutRemoteCopyWith<$Res> {
  _$FfiCommand_CheckoutRemoteCopyWithImpl(this._self, this._then);

  final FfiCommand_CheckoutRemote _self;
  final $Res Function(FfiCommand_CheckoutRemote) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_CheckoutRemote(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_AutoStash extends FfiCommand {
  const FfiCommand_AutoStash({required this.target}): super._();
  

 final  FfiAutoStashTarget target;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_AutoStashCopyWith<FfiCommand_AutoStash> get copyWith => _$FfiCommand_AutoStashCopyWithImpl<FfiCommand_AutoStash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_AutoStash&&(identical(other.target, target) || other.target == target));
}


@override
int get hashCode {
    return Object.hash(runtimeType,target);
}

@override
String toString() {
    return 'FfiCommand.autoStash(target: $target)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_AutoStashCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_AutoStashCopyWith(FfiCommand_AutoStash value, $Res Function(FfiCommand_AutoStash) _then) = _$FfiCommand_AutoStashCopyWithImpl;
@useResult
$Res call({
 FfiAutoStashTarget target
});


$FfiAutoStashTargetCopyWith<$Res> get target;

}
/// @nodoc
class _$FfiCommand_AutoStashCopyWithImpl<$Res>
    implements $FfiCommand_AutoStashCopyWith<$Res> {
  _$FfiCommand_AutoStashCopyWithImpl(this._self, this._then);

  final FfiCommand_AutoStash _self;
  final $Res Function(FfiCommand_AutoStash) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? target = null,}) {
  return _then(FfiCommand_AutoStash(
target: null == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as FfiAutoStashTarget,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiAutoStashTargetCopyWith<$Res> get target {
  
  return $FfiAutoStashTargetCopyWith<$Res>(_self.target, (value) {
    return _then(_self.copyWith(target: value));
  });
}
}

/// @nodoc


class FfiCommand_CreateBranch extends FfiCommand {
  const FfiCommand_CreateBranch({required this.name, this.target, required this.checkout}): super._();
  

 final  String name;
 final  String? target;
 final  bool checkout;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CreateBranchCopyWith<FfiCommand_CreateBranch> get copyWith => _$FfiCommand_CreateBranchCopyWithImpl<FfiCommand_CreateBranch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CreateBranch&&(identical(other.name, name) || other.name == name)&&(identical(other.target, target) || other.target == target)&&(identical(other.checkout, checkout) || other.checkout == checkout));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,target,checkout);
}

@override
String toString() {
    return 'FfiCommand.createBranch(name: $name, target: $target, checkout: $checkout)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CreateBranchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CreateBranchCopyWith(FfiCommand_CreateBranch value, $Res Function(FfiCommand_CreateBranch) _then) = _$FfiCommand_CreateBranchCopyWithImpl;
@useResult
$Res call({
 String name, String? target, bool checkout
});




}
/// @nodoc
class _$FfiCommand_CreateBranchCopyWithImpl<$Res>
    implements $FfiCommand_CreateBranchCopyWith<$Res> {
  _$FfiCommand_CreateBranchCopyWithImpl(this._self, this._then);

  final FfiCommand_CreateBranch _self;
  final $Res Function(FfiCommand_CreateBranch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? target = freezed,Object? checkout = null,}) {
  return _then(FfiCommand_CreateBranch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,checkout: null == checkout ? _self.checkout : checkout // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_DeleteBranch extends FfiCommand {
  const FfiCommand_DeleteBranch({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DeleteBranchCopyWith<FfiCommand_DeleteBranch> get copyWith => _$FfiCommand_DeleteBranchCopyWithImpl<FfiCommand_DeleteBranch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DeleteBranch&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.deleteBranch(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DeleteBranchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DeleteBranchCopyWith(FfiCommand_DeleteBranch value, $Res Function(FfiCommand_DeleteBranch) _then) = _$FfiCommand_DeleteBranchCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_DeleteBranchCopyWithImpl<$Res>
    implements $FfiCommand_DeleteBranchCopyWith<$Res> {
  _$FfiCommand_DeleteBranchCopyWithImpl(this._self, this._then);

  final FfiCommand_DeleteBranch _self;
  final $Res Function(FfiCommand_DeleteBranch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_DeleteBranch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CreateTag extends FfiCommand {
  const FfiCommand_CreateTag({required this.name, this.rev}): super._();
  

 final  String name;
 final  String? rev;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CreateTagCopyWith<FfiCommand_CreateTag> get copyWith => _$FfiCommand_CreateTagCopyWithImpl<FfiCommand_CreateTag>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CreateTag&&(identical(other.name, name) || other.name == name)&&(identical(other.rev, rev) || other.rev == rev));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,rev);
}

@override
String toString() {
    return 'FfiCommand.createTag(name: $name, rev: $rev)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CreateTagCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CreateTagCopyWith(FfiCommand_CreateTag value, $Res Function(FfiCommand_CreateTag) _then) = _$FfiCommand_CreateTagCopyWithImpl;
@useResult
$Res call({
 String name, String? rev
});




}
/// @nodoc
class _$FfiCommand_CreateTagCopyWithImpl<$Res>
    implements $FfiCommand_CreateTagCopyWith<$Res> {
  _$FfiCommand_CreateTagCopyWithImpl(this._self, this._then);

  final FfiCommand_CreateTag _self;
  final $Res Function(FfiCommand_CreateTag) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? rev = freezed,}) {
  return _then(FfiCommand_CreateTag(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,rev: freezed == rev ? _self.rev : rev // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class FfiCommand_DeleteTag extends FfiCommand {
  const FfiCommand_DeleteTag({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DeleteTagCopyWith<FfiCommand_DeleteTag> get copyWith => _$FfiCommand_DeleteTagCopyWithImpl<FfiCommand_DeleteTag>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DeleteTag&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.deleteTag(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DeleteTagCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DeleteTagCopyWith(FfiCommand_DeleteTag value, $Res Function(FfiCommand_DeleteTag) _then) = _$FfiCommand_DeleteTagCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_DeleteTagCopyWithImpl<$Res>
    implements $FfiCommand_DeleteTagCopyWith<$Res> {
  _$FfiCommand_DeleteTagCopyWithImpl(this._self, this._then);

  final FfiCommand_DeleteTag _self;
  final $Res Function(FfiCommand_DeleteTag) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_DeleteTag(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_PushTag extends FfiCommand {
  const FfiCommand_PushTag({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_PushTagCopyWith<FfiCommand_PushTag> get copyWith => _$FfiCommand_PushTagCopyWithImpl<FfiCommand_PushTag>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PushTag&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.pushTag(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_PushTagCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_PushTagCopyWith(FfiCommand_PushTag value, $Res Function(FfiCommand_PushTag) _then) = _$FfiCommand_PushTagCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_PushTagCopyWithImpl<$Res>
    implements $FfiCommand_PushTagCopyWith<$Res> {
  _$FfiCommand_PushTagCopyWithImpl(this._self, this._then);

  final FfiCommand_PushTag _self;
  final $Res Function(FfiCommand_PushTag) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_PushTag(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CherryPick extends FfiCommand {
  const FfiCommand_CherryPick({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CherryPickCopyWith<FfiCommand_CherryPick> get copyWith => _$FfiCommand_CherryPickCopyWithImpl<FfiCommand_CherryPick>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CherryPick&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiCommand.cherryPick(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CherryPickCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CherryPickCopyWith(FfiCommand_CherryPick value, $Res Function(FfiCommand_CherryPick) _then) = _$FfiCommand_CherryPickCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiCommand_CherryPickCopyWithImpl<$Res>
    implements $FfiCommand_CherryPickCopyWith<$Res> {
  _$FfiCommand_CherryPickCopyWithImpl(this._self, this._then);

  final FfiCommand_CherryPick _self;
  final $Res Function(FfiCommand_CherryPick) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiCommand_CherryPick(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CherryPickCommits extends FfiCommand {
  const FfiCommand_CherryPickCommits({required  List<String> oids}): _oids = oids,super._();
  

 final  List<String> _oids;
 List<String> get oids {
  if (_oids is EqualUnmodifiableListView) return _oids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_oids);
}


/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CherryPickCommitsCopyWith<FfiCommand_CherryPickCommits> get copyWith => _$FfiCommand_CherryPickCommitsCopyWithImpl<FfiCommand_CherryPickCommits>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CherryPickCommits&&const DeepCollectionEquality().equals(other.oids, _oids));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_oids));
}

@override
String toString() {
    return 'FfiCommand.cherryPickCommits(oids: $oids)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CherryPickCommitsCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CherryPickCommitsCopyWith(FfiCommand_CherryPickCommits value, $Res Function(FfiCommand_CherryPickCommits) _then) = _$FfiCommand_CherryPickCommitsCopyWithImpl;
@useResult
$Res call({
 List<String> oids
});




}
/// @nodoc
class _$FfiCommand_CherryPickCommitsCopyWithImpl<$Res>
    implements $FfiCommand_CherryPickCommitsCopyWith<$Res> {
  _$FfiCommand_CherryPickCommitsCopyWithImpl(this._self, this._then);

  final FfiCommand_CherryPickCommits _self;
  final $Res Function(FfiCommand_CherryPickCommits) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oids = null,}) {
  return _then(FfiCommand_CherryPickCommits(
oids: null == oids ? _self._oids : oids // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class FfiCommand_RevertCommit extends FfiCommand {
  const FfiCommand_RevertCommit({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RevertCommitCopyWith<FfiCommand_RevertCommit> get copyWith => _$FfiCommand_RevertCommitCopyWithImpl<FfiCommand_RevertCommit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RevertCommit&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiCommand.revertCommit(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RevertCommitCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RevertCommitCopyWith(FfiCommand_RevertCommit value, $Res Function(FfiCommand_RevertCommit) _then) = _$FfiCommand_RevertCommitCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiCommand_RevertCommitCopyWithImpl<$Res>
    implements $FfiCommand_RevertCommitCopyWith<$Res> {
  _$FfiCommand_RevertCommitCopyWithImpl(this._self, this._then);

  final FfiCommand_RevertCommit _self;
  final $Res Function(FfiCommand_RevertCommit) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiCommand_RevertCommit(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ResetTo extends FfiCommand {
  const FfiCommand_ResetTo({required this.oid, required this.mode}): super._();
  

 final  String oid;
 final  FfiResetMode mode;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ResetToCopyWith<FfiCommand_ResetTo> get copyWith => _$FfiCommand_ResetToCopyWithImpl<FfiCommand_ResetTo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ResetTo&&(identical(other.oid, oid) || other.oid == oid)&&(identical(other.mode, mode) || other.mode == mode));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid,mode);
}

@override
String toString() {
    return 'FfiCommand.resetTo(oid: $oid, mode: $mode)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ResetToCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ResetToCopyWith(FfiCommand_ResetTo value, $Res Function(FfiCommand_ResetTo) _then) = _$FfiCommand_ResetToCopyWithImpl;
@useResult
$Res call({
 String oid, FfiResetMode mode
});




}
/// @nodoc
class _$FfiCommand_ResetToCopyWithImpl<$Res>
    implements $FfiCommand_ResetToCopyWith<$Res> {
  _$FfiCommand_ResetToCopyWithImpl(this._self, this._then);

  final FfiCommand_ResetTo _self;
  final $Res Function(FfiCommand_ResetTo) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,Object? mode = null,}) {
  return _then(FfiCommand_ResetTo(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as FfiResetMode,
  ));
}


}

/// @nodoc


class FfiCommand_PlanRebase extends FfiCommand {
  const FfiCommand_PlanRebase({required this.onto}): super._();
  

 final  String onto;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_PlanRebaseCopyWith<FfiCommand_PlanRebase> get copyWith => _$FfiCommand_PlanRebaseCopyWithImpl<FfiCommand_PlanRebase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PlanRebase&&(identical(other.onto, onto) || other.onto == onto));
}


@override
int get hashCode {
    return Object.hash(runtimeType,onto);
}

@override
String toString() {
    return 'FfiCommand.planRebase(onto: $onto)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_PlanRebaseCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_PlanRebaseCopyWith(FfiCommand_PlanRebase value, $Res Function(FfiCommand_PlanRebase) _then) = _$FfiCommand_PlanRebaseCopyWithImpl;
@useResult
$Res call({
 String onto
});




}
/// @nodoc
class _$FfiCommand_PlanRebaseCopyWithImpl<$Res>
    implements $FfiCommand_PlanRebaseCopyWith<$Res> {
  _$FfiCommand_PlanRebaseCopyWithImpl(this._self, this._then);

  final FfiCommand_PlanRebase _self;
  final $Res Function(FfiCommand_PlanRebase) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? onto = null,}) {
  return _then(FfiCommand_PlanRebase(
onto: null == onto ? _self.onto : onto // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_PlanSquash extends FfiCommand {
  const FfiCommand_PlanSquash({required  List<String> oids}): _oids = oids,super._();
  

 final  List<String> _oids;
 List<String> get oids {
  if (_oids is EqualUnmodifiableListView) return _oids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_oids);
}


/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_PlanSquashCopyWith<FfiCommand_PlanSquash> get copyWith => _$FfiCommand_PlanSquashCopyWithImpl<FfiCommand_PlanSquash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PlanSquash&&const DeepCollectionEquality().equals(other.oids, _oids));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_oids));
}

@override
String toString() {
    return 'FfiCommand.planSquash(oids: $oids)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_PlanSquashCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_PlanSquashCopyWith(FfiCommand_PlanSquash value, $Res Function(FfiCommand_PlanSquash) _then) = _$FfiCommand_PlanSquashCopyWithImpl;
@useResult
$Res call({
 List<String> oids
});




}
/// @nodoc
class _$FfiCommand_PlanSquashCopyWithImpl<$Res>
    implements $FfiCommand_PlanSquashCopyWith<$Res> {
  _$FfiCommand_PlanSquashCopyWithImpl(this._self, this._then);

  final FfiCommand_PlanSquash _self;
  final $Res Function(FfiCommand_PlanSquash) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oids = null,}) {
  return _then(FfiCommand_PlanSquash(
oids: null == oids ? _self._oids : oids // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class FfiCommand_RebaseSetAction extends FfiCommand {
  const FfiCommand_RebaseSetAction({required this.index, required this.action}): super._();
  

 final  int index;
 final  FfiRebaseAction action;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RebaseSetActionCopyWith<FfiCommand_RebaseSetAction> get copyWith => _$FfiCommand_RebaseSetActionCopyWithImpl<FfiCommand_RebaseSetAction>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RebaseSetAction&&(identical(other.index, index) || other.index == index)&&(identical(other.action, action) || other.action == action));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,action);
}

@override
String toString() {
    return 'FfiCommand.rebaseSetAction(index: $index, action: $action)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RebaseSetActionCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RebaseSetActionCopyWith(FfiCommand_RebaseSetAction value, $Res Function(FfiCommand_RebaseSetAction) _then) = _$FfiCommand_RebaseSetActionCopyWithImpl;
@useResult
$Res call({
 int index, FfiRebaseAction action
});


$FfiRebaseActionCopyWith<$Res> get action;

}
/// @nodoc
class _$FfiCommand_RebaseSetActionCopyWithImpl<$Res>
    implements $FfiCommand_RebaseSetActionCopyWith<$Res> {
  _$FfiCommand_RebaseSetActionCopyWithImpl(this._self, this._then);

  final FfiCommand_RebaseSetAction _self;
  final $Res Function(FfiCommand_RebaseSetAction) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? action = null,}) {
  return _then(FfiCommand_RebaseSetAction(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as FfiRebaseAction,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiRebaseActionCopyWith<$Res> get action {
  
  return $FfiRebaseActionCopyWith<$Res>(_self.action, (value) {
    return _then(_self.copyWith(action: value));
  });
}
}

/// @nodoc


class FfiCommand_RebaseMove extends FfiCommand {
  const FfiCommand_RebaseMove({required this.index, required this.delta}): super._();
  

 final  int index;
 final  int delta;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RebaseMoveCopyWith<FfiCommand_RebaseMove> get copyWith => _$FfiCommand_RebaseMoveCopyWithImpl<FfiCommand_RebaseMove>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RebaseMove&&(identical(other.index, index) || other.index == index)&&(identical(other.delta, delta) || other.delta == delta));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,delta);
}

@override
String toString() {
    return 'FfiCommand.rebaseMove(index: $index, delta: $delta)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RebaseMoveCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RebaseMoveCopyWith(FfiCommand_RebaseMove value, $Res Function(FfiCommand_RebaseMove) _then) = _$FfiCommand_RebaseMoveCopyWithImpl;
@useResult
$Res call({
 int index, int delta
});




}
/// @nodoc
class _$FfiCommand_RebaseMoveCopyWithImpl<$Res>
    implements $FfiCommand_RebaseMoveCopyWith<$Res> {
  _$FfiCommand_RebaseMoveCopyWithImpl(this._self, this._then);

  final FfiCommand_RebaseMove _self;
  final $Res Function(FfiCommand_RebaseMove) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? delta = null,}) {
  return _then(FfiCommand_RebaseMove(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,delta: null == delta ? _self.delta : delta // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_RunRebase extends FfiCommand {
  const FfiCommand_RunRebase({required this.autostash}): super._();
  

 final  bool autostash;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RunRebaseCopyWith<FfiCommand_RunRebase> get copyWith => _$FfiCommand_RunRebaseCopyWithImpl<FfiCommand_RunRebase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RunRebase&&(identical(other.autostash, autostash) || other.autostash == autostash));
}


@override
int get hashCode {
    return Object.hash(runtimeType,autostash);
}

@override
String toString() {
    return 'FfiCommand.runRebase(autostash: $autostash)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RunRebaseCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RunRebaseCopyWith(FfiCommand_RunRebase value, $Res Function(FfiCommand_RunRebase) _then) = _$FfiCommand_RunRebaseCopyWithImpl;
@useResult
$Res call({
 bool autostash
});




}
/// @nodoc
class _$FfiCommand_RunRebaseCopyWithImpl<$Res>
    implements $FfiCommand_RunRebaseCopyWith<$Res> {
  _$FfiCommand_RunRebaseCopyWithImpl(this._self, this._then);

  final FfiCommand_RunRebase _self;
  final $Res Function(FfiCommand_RunRebase) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? autostash = null,}) {
  return _then(FfiCommand_RunRebase(
autostash: null == autostash ? _self.autostash : autostash // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_CancelRebase extends FfiCommand {
  const FfiCommand_CancelRebase(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CancelRebase);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.cancelRebase()';
}


}




/// @nodoc


class FfiCommand_SaveStash extends FfiCommand {
  const FfiCommand_SaveStash({required this.message, required  List<String> paths}): _paths = paths,super._();
  

 final  String message;
 final  List<String> _paths;
 List<String> get paths {
  if (_paths is EqualUnmodifiableListView) return _paths;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_paths);
}


/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SaveStashCopyWith<FfiCommand_SaveStash> get copyWith => _$FfiCommand_SaveStashCopyWithImpl<FfiCommand_SaveStash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SaveStash&&(identical(other.message, message) || other.message == message)&&const DeepCollectionEquality().equals(other.paths, _paths));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message,const DeepCollectionEquality().hash(_paths));
}

@override
String toString() {
    return 'FfiCommand.saveStash(message: $message, paths: $paths)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SaveStashCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SaveStashCopyWith(FfiCommand_SaveStash value, $Res Function(FfiCommand_SaveStash) _then) = _$FfiCommand_SaveStashCopyWithImpl;
@useResult
$Res call({
 String message, List<String> paths
});




}
/// @nodoc
class _$FfiCommand_SaveStashCopyWithImpl<$Res>
    implements $FfiCommand_SaveStashCopyWith<$Res> {
  _$FfiCommand_SaveStashCopyWithImpl(this._self, this._then);

  final FfiCommand_SaveStash _self;
  final $Res Function(FfiCommand_SaveStash) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,Object? paths = null,}) {
  return _then(FfiCommand_SaveStash(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,paths: null == paths ? _self._paths : paths // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class FfiCommand_ApplyStash extends FfiCommand {
  const FfiCommand_ApplyStash({required this.index, required this.oid, required this.pop}): super._();
  

 final  int index;
 final  String oid;
 final  bool pop;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ApplyStashCopyWith<FfiCommand_ApplyStash> get copyWith => _$FfiCommand_ApplyStashCopyWithImpl<FfiCommand_ApplyStash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ApplyStash&&(identical(other.index, index) || other.index == index)&&(identical(other.oid, oid) || other.oid == oid)&&(identical(other.pop, pop) || other.pop == pop));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,oid,pop);
}

@override
String toString() {
    return 'FfiCommand.applyStash(index: $index, oid: $oid, pop: $pop)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ApplyStashCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ApplyStashCopyWith(FfiCommand_ApplyStash value, $Res Function(FfiCommand_ApplyStash) _then) = _$FfiCommand_ApplyStashCopyWithImpl;
@useResult
$Res call({
 int index, String oid, bool pop
});




}
/// @nodoc
class _$FfiCommand_ApplyStashCopyWithImpl<$Res>
    implements $FfiCommand_ApplyStashCopyWith<$Res> {
  _$FfiCommand_ApplyStashCopyWithImpl(this._self, this._then);

  final FfiCommand_ApplyStash _self;
  final $Res Function(FfiCommand_ApplyStash) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? oid = null,Object? pop = null,}) {
  return _then(FfiCommand_ApplyStash(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,pop: null == pop ? _self.pop : pop // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_DropStash extends FfiCommand {
  const FfiCommand_DropStash({required this.index, required this.oid}): super._();
  

 final  int index;
 final  String oid;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DropStashCopyWith<FfiCommand_DropStash> get copyWith => _$FfiCommand_DropStashCopyWithImpl<FfiCommand_DropStash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DropStash&&(identical(other.index, index) || other.index == index)&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,oid);
}

@override
String toString() {
    return 'FfiCommand.dropStash(index: $index, oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DropStashCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DropStashCopyWith(FfiCommand_DropStash value, $Res Function(FfiCommand_DropStash) _then) = _$FfiCommand_DropStashCopyWithImpl;
@useResult
$Res call({
 int index, String oid
});




}
/// @nodoc
class _$FfiCommand_DropStashCopyWithImpl<$Res>
    implements $FfiCommand_DropStashCopyWith<$Res> {
  _$FfiCommand_DropStashCopyWithImpl(this._self, this._then);

  final FfiCommand_DropStash _self;
  final $Res Function(FfiCommand_DropStash) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? oid = null,}) {
  return _then(FfiCommand_DropStash(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CreateWorktree extends FfiCommand {
  const FfiCommand_CreateWorktree({required this.path, required this.branch, this.newFrom, required this.open}): super._();
  

 final  String path;
 final  String branch;
 final  String? newFrom;
 final  bool open;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CreateWorktreeCopyWith<FfiCommand_CreateWorktree> get copyWith => _$FfiCommand_CreateWorktreeCopyWithImpl<FfiCommand_CreateWorktree>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CreateWorktree&&(identical(other.path, path) || other.path == path)&&(identical(other.branch, branch) || other.branch == branch)&&(identical(other.newFrom, newFrom) || other.newFrom == newFrom)&&(identical(other.open, open) || other.open == open));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,branch,newFrom,open);
}

@override
String toString() {
    return 'FfiCommand.createWorktree(path: $path, branch: $branch, newFrom: $newFrom, open: $open)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CreateWorktreeCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CreateWorktreeCopyWith(FfiCommand_CreateWorktree value, $Res Function(FfiCommand_CreateWorktree) _then) = _$FfiCommand_CreateWorktreeCopyWithImpl;
@useResult
$Res call({
 String path, String branch, String? newFrom, bool open
});




}
/// @nodoc
class _$FfiCommand_CreateWorktreeCopyWithImpl<$Res>
    implements $FfiCommand_CreateWorktreeCopyWith<$Res> {
  _$FfiCommand_CreateWorktreeCopyWithImpl(this._self, this._then);

  final FfiCommand_CreateWorktree _self;
  final $Res Function(FfiCommand_CreateWorktree) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,Object? branch = null,Object? newFrom = freezed,Object? open = null,}) {
  return _then(FfiCommand_CreateWorktree(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,branch: null == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String,newFrom: freezed == newFrom ? _self.newFrom : newFrom // ignore: cast_nullable_to_non_nullable
as String?,open: null == open ? _self.open : open // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_RemoveWorktree extends FfiCommand {
  const FfiCommand_RemoveWorktree({required this.name, required this.force}): super._();
  

 final  String name;
 final  bool force;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RemoveWorktreeCopyWith<FfiCommand_RemoveWorktree> get copyWith => _$FfiCommand_RemoveWorktreeCopyWithImpl<FfiCommand_RemoveWorktree>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RemoveWorktree&&(identical(other.name, name) || other.name == name)&&(identical(other.force, force) || other.force == force));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,force);
}

@override
String toString() {
    return 'FfiCommand.removeWorktree(name: $name, force: $force)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RemoveWorktreeCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RemoveWorktreeCopyWith(FfiCommand_RemoveWorktree value, $Res Function(FfiCommand_RemoveWorktree) _then) = _$FfiCommand_RemoveWorktreeCopyWithImpl;
@useResult
$Res call({
 String name, bool force
});




}
/// @nodoc
class _$FfiCommand_RemoveWorktreeCopyWithImpl<$Res>
    implements $FfiCommand_RemoveWorktreeCopyWith<$Res> {
  _$FfiCommand_RemoveWorktreeCopyWithImpl(this._self, this._then);

  final FfiCommand_RemoveWorktree _self;
  final $Res Function(FfiCommand_RemoveWorktree) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? force = null,}) {
  return _then(FfiCommand_RemoveWorktree(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,force: null == force ? _self.force : force // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_PruneWorktrees extends FfiCommand {
  const FfiCommand_PruneWorktrees(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PruneWorktrees);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.pruneWorktrees()';
}


}




/// @nodoc


class FfiCommand_MergeInto extends FfiCommand {
  const FfiCommand_MergeInto({required this.rev}): super._();
  

 final  String rev;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_MergeIntoCopyWith<FfiCommand_MergeInto> get copyWith => _$FfiCommand_MergeIntoCopyWithImpl<FfiCommand_MergeInto>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_MergeInto&&(identical(other.rev, rev) || other.rev == rev));
}


@override
int get hashCode {
    return Object.hash(runtimeType,rev);
}

@override
String toString() {
    return 'FfiCommand.mergeInto(rev: $rev)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_MergeIntoCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_MergeIntoCopyWith(FfiCommand_MergeInto value, $Res Function(FfiCommand_MergeInto) _then) = _$FfiCommand_MergeIntoCopyWithImpl;
@useResult
$Res call({
 String rev
});




}
/// @nodoc
class _$FfiCommand_MergeIntoCopyWithImpl<$Res>
    implements $FfiCommand_MergeIntoCopyWith<$Res> {
  _$FfiCommand_MergeIntoCopyWithImpl(this._self, this._then);

  final FfiCommand_MergeInto _self;
  final $Res Function(FfiCommand_MergeInto) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? rev = null,}) {
  return _then(FfiCommand_MergeInto(
rev: null == rev ? _self.rev : rev // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ResolveConflicts extends FfiCommand {
  const FfiCommand_ResolveConflicts({required this.op}): super._();
  

 final  FfiConflictOp op;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ResolveConflictsCopyWith<FfiCommand_ResolveConflicts> get copyWith => _$FfiCommand_ResolveConflictsCopyWithImpl<FfiCommand_ResolveConflicts>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ResolveConflicts&&(identical(other.op, op) || other.op == op));
}


@override
int get hashCode {
    return Object.hash(runtimeType,op);
}

@override
String toString() {
    return 'FfiCommand.resolveConflicts(op: $op)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ResolveConflictsCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ResolveConflictsCopyWith(FfiCommand_ResolveConflicts value, $Res Function(FfiCommand_ResolveConflicts) _then) = _$FfiCommand_ResolveConflictsCopyWithImpl;
@useResult
$Res call({
 FfiConflictOp op
});


$FfiConflictOpCopyWith<$Res> get op;

}
/// @nodoc
class _$FfiCommand_ResolveConflictsCopyWithImpl<$Res>
    implements $FfiCommand_ResolveConflictsCopyWith<$Res> {
  _$FfiCommand_ResolveConflictsCopyWithImpl(this._self, this._then);

  final FfiCommand_ResolveConflicts _self;
  final $Res Function(FfiCommand_ResolveConflicts) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? op = null,}) {
  return _then(FfiCommand_ResolveConflicts(
op: null == op ? _self.op : op // ignore: cast_nullable_to_non_nullable
as FfiConflictOp,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiConflictOpCopyWith<$Res> get op {
  
  return $FfiConflictOpCopyWith<$Res>(_self.op, (value) {
    return _then(_self.copyWith(op: value));
  });
}
}

/// @nodoc


class FfiCommand_Abort extends FfiCommand {
  const FfiCommand_Abort(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Abort);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.abort()';
}


}




/// @nodoc


class FfiCommand_ShowConflict extends FfiCommand {
  const FfiCommand_ShowConflict({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ShowConflictCopyWith<FfiCommand_ShowConflict> get copyWith => _$FfiCommand_ShowConflictCopyWithImpl<FfiCommand_ShowConflict>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ShowConflict&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.showConflict(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ShowConflictCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ShowConflictCopyWith(FfiCommand_ShowConflict value, $Res Function(FfiCommand_ShowConflict) _then) = _$FfiCommand_ShowConflictCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_ShowConflictCopyWithImpl<$Res>
    implements $FfiCommand_ShowConflictCopyWith<$Res> {
  _$FfiCommand_ShowConflictCopyWithImpl(this._self, this._then);

  final FfiCommand_ShowConflict _self;
  final $Res Function(FfiCommand_ShowConflict) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_ShowConflict(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ResolveBlock extends FfiCommand {
  const FfiCommand_ResolveBlock({required this.path, required this.block, required this.pick}): super._();
  

 final  String path;
 final  int block;
 final  FfiPick pick;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ResolveBlockCopyWith<FfiCommand_ResolveBlock> get copyWith => _$FfiCommand_ResolveBlockCopyWithImpl<FfiCommand_ResolveBlock>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ResolveBlock&&(identical(other.path, path) || other.path == path)&&(identical(other.block, block) || other.block == block)&&(identical(other.pick, pick) || other.pick == pick));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,block,pick);
}

@override
String toString() {
    return 'FfiCommand.resolveBlock(path: $path, block: $block, pick: $pick)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ResolveBlockCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ResolveBlockCopyWith(FfiCommand_ResolveBlock value, $Res Function(FfiCommand_ResolveBlock) _then) = _$FfiCommand_ResolveBlockCopyWithImpl;
@useResult
$Res call({
 String path, int block, FfiPick pick
});




}
/// @nodoc
class _$FfiCommand_ResolveBlockCopyWithImpl<$Res>
    implements $FfiCommand_ResolveBlockCopyWith<$Res> {
  _$FfiCommand_ResolveBlockCopyWithImpl(this._self, this._then);

  final FfiCommand_ResolveBlock _self;
  final $Res Function(FfiCommand_ResolveBlock) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,Object? block = null,Object? pick = null,}) {
  return _then(FfiCommand_ResolveBlock(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,block: null == block ? _self.block : block // ignore: cast_nullable_to_non_nullable
as int,pick: null == pick ? _self.pick : pick // ignore: cast_nullable_to_non_nullable
as FfiPick,
  ));
}


}

/// @nodoc


class FfiCommand_ResolveFile extends FfiCommand {
  const FfiCommand_ResolveFile({required this.path, required this.pick}): super._();
  

 final  String path;
 final  FfiPick pick;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ResolveFileCopyWith<FfiCommand_ResolveFile> get copyWith => _$FfiCommand_ResolveFileCopyWithImpl<FfiCommand_ResolveFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ResolveFile&&(identical(other.path, path) || other.path == path)&&(identical(other.pick, pick) || other.pick == pick));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,pick);
}

@override
String toString() {
    return 'FfiCommand.resolveFile(path: $path, pick: $pick)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ResolveFileCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ResolveFileCopyWith(FfiCommand_ResolveFile value, $Res Function(FfiCommand_ResolveFile) _then) = _$FfiCommand_ResolveFileCopyWithImpl;
@useResult
$Res call({
 String path, FfiPick pick
});




}
/// @nodoc
class _$FfiCommand_ResolveFileCopyWithImpl<$Res>
    implements $FfiCommand_ResolveFileCopyWith<$Res> {
  _$FfiCommand_ResolveFileCopyWithImpl(this._self, this._then);

  final FfiCommand_ResolveFile _self;
  final $Res Function(FfiCommand_ResolveFile) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,Object? pick = null,}) {
  return _then(FfiCommand_ResolveFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,pick: null == pick ? _self.pick : pick // ignore: cast_nullable_to_non_nullable
as FfiPick,
  ));
}


}

/// @nodoc


class FfiCommand_MarkResolved extends FfiCommand {
  const FfiCommand_MarkResolved({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_MarkResolvedCopyWith<FfiCommand_MarkResolved> get copyWith => _$FfiCommand_MarkResolvedCopyWithImpl<FfiCommand_MarkResolved>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_MarkResolved&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.markResolved(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_MarkResolvedCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_MarkResolvedCopyWith(FfiCommand_MarkResolved value, $Res Function(FfiCommand_MarkResolved) _then) = _$FfiCommand_MarkResolvedCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_MarkResolvedCopyWithImpl<$Res>
    implements $FfiCommand_MarkResolvedCopyWith<$Res> {
  _$FfiCommand_MarkResolvedCopyWithImpl(this._self, this._then);

  final FfiCommand_MarkResolved _self;
  final $Res Function(FfiCommand_MarkResolved) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_MarkResolved(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_Fetch extends FfiCommand {
  const FfiCommand_Fetch(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Fetch);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.fetch()';
}


}




/// @nodoc


class FfiCommand_Pull extends FfiCommand {
  const FfiCommand_Pull(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Pull);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.pull()';
}


}




/// @nodoc


class FfiCommand_Push extends FfiCommand {
  const FfiCommand_Push(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Push);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.push()';
}


}




/// @nodoc


class FfiCommand_ForcePush extends FfiCommand {
  const FfiCommand_ForcePush({this.branch}): super._();
  

 final  String? branch;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ForcePushCopyWith<FfiCommand_ForcePush> get copyWith => _$FfiCommand_ForcePushCopyWithImpl<FfiCommand_ForcePush>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ForcePush&&(identical(other.branch, branch) || other.branch == branch));
}


@override
int get hashCode {
    return Object.hash(runtimeType,branch);
}

@override
String toString() {
    return 'FfiCommand.forcePush(branch: $branch)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ForcePushCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ForcePushCopyWith(FfiCommand_ForcePush value, $Res Function(FfiCommand_ForcePush) _then) = _$FfiCommand_ForcePushCopyWithImpl;
@useResult
$Res call({
 String? branch
});




}
/// @nodoc
class _$FfiCommand_ForcePushCopyWithImpl<$Res>
    implements $FfiCommand_ForcePushCopyWith<$Res> {
  _$FfiCommand_ForcePushCopyWithImpl(this._self, this._then);

  final FfiCommand_ForcePush _self;
  final $Res Function(FfiCommand_ForcePush) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? branch = freezed,}) {
  return _then(FfiCommand_ForcePush(
branch: freezed == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class FfiCommand_PullBranch extends FfiCommand {
  const FfiCommand_PullBranch({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_PullBranchCopyWith<FfiCommand_PullBranch> get copyWith => _$FfiCommand_PullBranchCopyWithImpl<FfiCommand_PullBranch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PullBranch&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.pullBranch(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_PullBranchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_PullBranchCopyWith(FfiCommand_PullBranch value, $Res Function(FfiCommand_PullBranch) _then) = _$FfiCommand_PullBranchCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_PullBranchCopyWithImpl<$Res>
    implements $FfiCommand_PullBranchCopyWith<$Res> {
  _$FfiCommand_PullBranchCopyWithImpl(this._self, this._then);

  final FfiCommand_PullBranch _self;
  final $Res Function(FfiCommand_PullBranch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_PullBranch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_PushBranch extends FfiCommand {
  const FfiCommand_PushBranch({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_PushBranchCopyWith<FfiCommand_PushBranch> get copyWith => _$FfiCommand_PushBranchCopyWithImpl<FfiCommand_PushBranch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_PushBranch&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiCommand.pushBranch(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_PushBranchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_PushBranchCopyWith(FfiCommand_PushBranch value, $Res Function(FfiCommand_PushBranch) _then) = _$FfiCommand_PushBranchCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiCommand_PushBranchCopyWithImpl<$Res>
    implements $FfiCommand_PushBranchCopyWith<$Res> {
  _$FfiCommand_PushBranchCopyWithImpl(this._self, this._then);

  final FfiCommand_PushBranch _self;
  final $Res Function(FfiCommand_PushBranch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiCommand_PushBranch(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_Sync extends FfiCommand {
  const FfiCommand_Sync(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Sync);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.sync_()';
}


}




/// @nodoc


class FfiCommand_AnswerCredentials extends FfiCommand {
  const FfiCommand_AnswerCredentials({this.answer}): super._();
  

 final  FfiCredentialAnswer? answer;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_AnswerCredentialsCopyWith<FfiCommand_AnswerCredentials> get copyWith => _$FfiCommand_AnswerCredentialsCopyWithImpl<FfiCommand_AnswerCredentials>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_AnswerCredentials&&(identical(other.answer, answer) || other.answer == answer));
}


@override
int get hashCode {
    return Object.hash(runtimeType,answer);
}

@override
String toString() {
    return 'FfiCommand.answerCredentials(answer: $answer)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_AnswerCredentialsCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_AnswerCredentialsCopyWith(FfiCommand_AnswerCredentials value, $Res Function(FfiCommand_AnswerCredentials) _then) = _$FfiCommand_AnswerCredentialsCopyWithImpl;
@useResult
$Res call({
 FfiCredentialAnswer? answer
});




}
/// @nodoc
class _$FfiCommand_AnswerCredentialsCopyWithImpl<$Res>
    implements $FfiCommand_AnswerCredentialsCopyWith<$Res> {
  _$FfiCommand_AnswerCredentialsCopyWithImpl(this._self, this._then);

  final FfiCommand_AnswerCredentials _self;
  final $Res Function(FfiCommand_AnswerCredentials) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? answer = freezed,}) {
  return _then(FfiCommand_AnswerCredentials(
answer: freezed == answer ? _self.answer : answer // ignore: cast_nullable_to_non_nullable
as FfiCredentialAnswer?,
  ));
}


}

/// @nodoc


class FfiCommand_CloneRepo extends FfiCommand {
  const FfiCommand_CloneRepo({required this.url}): super._();
  

 final  String url;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CloneRepoCopyWith<FfiCommand_CloneRepo> get copyWith => _$FfiCommand_CloneRepoCopyWithImpl<FfiCommand_CloneRepo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CloneRepo&&(identical(other.url, url) || other.url == url));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url);
}

@override
String toString() {
    return 'FfiCommand.cloneRepo(url: $url)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CloneRepoCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CloneRepoCopyWith(FfiCommand_CloneRepo value, $Res Function(FfiCommand_CloneRepo) _then) = _$FfiCommand_CloneRepoCopyWithImpl;
@useResult
$Res call({
 String url
});




}
/// @nodoc
class _$FfiCommand_CloneRepoCopyWithImpl<$Res>
    implements $FfiCommand_CloneRepoCopyWith<$Res> {
  _$FfiCommand_CloneRepoCopyWithImpl(this._self, this._then);

  final FfiCommand_CloneRepo _self;
  final $Res Function(FfiCommand_CloneRepo) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? url = null,}) {
  return _then(FfiCommand_CloneRepo(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_StageFile extends FfiCommand {
  const FfiCommand_StageFile({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_StageFileCopyWith<FfiCommand_StageFile> get copyWith => _$FfiCommand_StageFileCopyWithImpl<FfiCommand_StageFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_StageFile&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.stageFile(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_StageFileCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_StageFileCopyWith(FfiCommand_StageFile value, $Res Function(FfiCommand_StageFile) _then) = _$FfiCommand_StageFileCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_StageFileCopyWithImpl<$Res>
    implements $FfiCommand_StageFileCopyWith<$Res> {
  _$FfiCommand_StageFileCopyWithImpl(this._self, this._then);

  final FfiCommand_StageFile _self;
  final $Res Function(FfiCommand_StageFile) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_StageFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_UnstageFile extends FfiCommand {
  const FfiCommand_UnstageFile({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_UnstageFileCopyWith<FfiCommand_UnstageFile> get copyWith => _$FfiCommand_UnstageFileCopyWithImpl<FfiCommand_UnstageFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_UnstageFile&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.unstageFile(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_UnstageFileCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_UnstageFileCopyWith(FfiCommand_UnstageFile value, $Res Function(FfiCommand_UnstageFile) _then) = _$FfiCommand_UnstageFileCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_UnstageFileCopyWithImpl<$Res>
    implements $FfiCommand_UnstageFileCopyWith<$Res> {
  _$FfiCommand_UnstageFileCopyWithImpl(this._self, this._then);

  final FfiCommand_UnstageFile _self;
  final $Res Function(FfiCommand_UnstageFile) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_UnstageFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_DiscardFile extends FfiCommand {
  const FfiCommand_DiscardFile({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DiscardFileCopyWith<FfiCommand_DiscardFile> get copyWith => _$FfiCommand_DiscardFileCopyWithImpl<FfiCommand_DiscardFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DiscardFile&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.discardFile(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DiscardFileCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DiscardFileCopyWith(FfiCommand_DiscardFile value, $Res Function(FfiCommand_DiscardFile) _then) = _$FfiCommand_DiscardFileCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_DiscardFileCopyWithImpl<$Res>
    implements $FfiCommand_DiscardFileCopyWith<$Res> {
  _$FfiCommand_DiscardFileCopyWithImpl(this._self, this._then);

  final FfiCommand_DiscardFile _self;
  final $Res Function(FfiCommand_DiscardFile) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_DiscardFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_StageAll extends FfiCommand {
  const FfiCommand_StageAll(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_StageAll);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.stageAll()';
}


}




/// @nodoc


class FfiCommand_UnstageAll extends FfiCommand {
  const FfiCommand_UnstageAll(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_UnstageAll);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.unstageAll()';
}


}




/// @nodoc


class FfiCommand_ApplyHunk extends FfiCommand {
  const FfiCommand_ApplyHunk({required this.index, required this.header, required this.op}): super._();
  

 final  int index;
 final  String header;
 final  FfiHunkOp op;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ApplyHunkCopyWith<FfiCommand_ApplyHunk> get copyWith => _$FfiCommand_ApplyHunkCopyWithImpl<FfiCommand_ApplyHunk>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ApplyHunk&&(identical(other.index, index) || other.index == index)&&(identical(other.header, header) || other.header == header)&&(identical(other.op, op) || other.op == op));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,header,op);
}

@override
String toString() {
    return 'FfiCommand.applyHunk(index: $index, header: $header, op: $op)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ApplyHunkCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ApplyHunkCopyWith(FfiCommand_ApplyHunk value, $Res Function(FfiCommand_ApplyHunk) _then) = _$FfiCommand_ApplyHunkCopyWithImpl;
@useResult
$Res call({
 int index, String header, FfiHunkOp op
});




}
/// @nodoc
class _$FfiCommand_ApplyHunkCopyWithImpl<$Res>
    implements $FfiCommand_ApplyHunkCopyWith<$Res> {
  _$FfiCommand_ApplyHunkCopyWithImpl(this._self, this._then);

  final FfiCommand_ApplyHunk _self;
  final $Res Function(FfiCommand_ApplyHunk) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? header = null,Object? op = null,}) {
  return _then(FfiCommand_ApplyHunk(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as String,op: null == op ? _self.op : op // ignore: cast_nullable_to_non_nullable
as FfiHunkOp,
  ));
}


}

/// @nodoc


class FfiCommand_ShowDiff extends FfiCommand {
  const FfiCommand_ShowDiff({required this.request}): super._();
  

 final  FfiDiffRequest request;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ShowDiffCopyWith<FfiCommand_ShowDiff> get copyWith => _$FfiCommand_ShowDiffCopyWithImpl<FfiCommand_ShowDiff>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ShowDiff&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode {
    return Object.hash(runtimeType,request);
}

@override
String toString() {
    return 'FfiCommand.showDiff(request: $request)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ShowDiffCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ShowDiffCopyWith(FfiCommand_ShowDiff value, $Res Function(FfiCommand_ShowDiff) _then) = _$FfiCommand_ShowDiffCopyWithImpl;
@useResult
$Res call({
 FfiDiffRequest request
});


$FfiDiffRequestCopyWith<$Res> get request;

}
/// @nodoc
class _$FfiCommand_ShowDiffCopyWithImpl<$Res>
    implements $FfiCommand_ShowDiffCopyWith<$Res> {
  _$FfiCommand_ShowDiffCopyWithImpl(this._self, this._then);

  final FfiCommand_ShowDiff _self;
  final $Res Function(FfiCommand_ShowDiff) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FfiCommand_ShowDiff(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FfiDiffRequest,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiDiffRequestCopyWith<$Res> get request {
  
  return $FfiDiffRequestCopyWith<$Res>(_self.request, (value) {
    return _then(_self.copyWith(request: value));
  });
}
}

/// @nodoc


class FfiCommand_CloseDiff extends FfiCommand {
  const FfiCommand_CloseDiff(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CloseDiff);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.closeDiff()';
}


}




/// @nodoc


class FfiCommand_StartEdit extends FfiCommand {
  const FfiCommand_StartEdit(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_StartEdit);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.startEdit()';
}


}




/// @nodoc


class FfiCommand_EditDirty extends FfiCommand {
  const FfiCommand_EditDirty({required this.dirty}): super._();
  

 final  bool dirty;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_EditDirtyCopyWith<FfiCommand_EditDirty> get copyWith => _$FfiCommand_EditDirtyCopyWithImpl<FfiCommand_EditDirty>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_EditDirty&&(identical(other.dirty, dirty) || other.dirty == dirty));
}


@override
int get hashCode {
    return Object.hash(runtimeType,dirty);
}

@override
String toString() {
    return 'FfiCommand.editDirty(dirty: $dirty)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_EditDirtyCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_EditDirtyCopyWith(FfiCommand_EditDirty value, $Res Function(FfiCommand_EditDirty) _then) = _$FfiCommand_EditDirtyCopyWithImpl;
@useResult
$Res call({
 bool dirty
});




}
/// @nodoc
class _$FfiCommand_EditDirtyCopyWithImpl<$Res>
    implements $FfiCommand_EditDirtyCopyWith<$Res> {
  _$FfiCommand_EditDirtyCopyWithImpl(this._self, this._then);

  final FfiCommand_EditDirty _self;
  final $Res Function(FfiCommand_EditDirty) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? dirty = null,}) {
  return _then(FfiCommand_EditDirty(
dirty: null == dirty ? _self.dirty : dirty // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_SaveEdit extends FfiCommand {
  const FfiCommand_SaveEdit({required this.text}): super._();
  

 final  String text;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SaveEditCopyWith<FfiCommand_SaveEdit> get copyWith => _$FfiCommand_SaveEditCopyWithImpl<FfiCommand_SaveEdit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SaveEdit&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'FfiCommand.saveEdit(text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SaveEditCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SaveEditCopyWith(FfiCommand_SaveEdit value, $Res Function(FfiCommand_SaveEdit) _then) = _$FfiCommand_SaveEditCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$FfiCommand_SaveEditCopyWithImpl<$Res>
    implements $FfiCommand_SaveEditCopyWith<$Res> {
  _$FfiCommand_SaveEditCopyWithImpl(this._self, this._then);

  final FfiCommand_SaveEdit _self;
  final $Res Function(FfiCommand_SaveEdit) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(FfiCommand_SaveEdit(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CancelEdit extends FfiCommand {
  const FfiCommand_CancelEdit(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CancelEdit);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.cancelEdit()';
}


}




/// @nodoc


class FfiCommand_BrowseFiles extends FfiCommand {
  const FfiCommand_BrowseFiles({this.source}): super._();
  

 final  FfiTreeSource? source;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_BrowseFilesCopyWith<FfiCommand_BrowseFiles> get copyWith => _$FfiCommand_BrowseFilesCopyWithImpl<FfiCommand_BrowseFiles>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_BrowseFiles&&(identical(other.source, source) || other.source == source));
}


@override
int get hashCode {
    return Object.hash(runtimeType,source);
}

@override
String toString() {
    return 'FfiCommand.browseFiles(source: $source)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_BrowseFilesCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_BrowseFilesCopyWith(FfiCommand_BrowseFiles value, $Res Function(FfiCommand_BrowseFiles) _then) = _$FfiCommand_BrowseFilesCopyWithImpl;
@useResult
$Res call({
 FfiTreeSource? source
});


$FfiTreeSourceCopyWith<$Res>? get source;

}
/// @nodoc
class _$FfiCommand_BrowseFilesCopyWithImpl<$Res>
    implements $FfiCommand_BrowseFilesCopyWith<$Res> {
  _$FfiCommand_BrowseFilesCopyWithImpl(this._self, this._then);

  final FfiCommand_BrowseFiles _self;
  final $Res Function(FfiCommand_BrowseFiles) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? source = freezed,}) {
  return _then(FfiCommand_BrowseFiles(
source: freezed == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as FfiTreeSource?,
  ));
}

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiTreeSourceCopyWith<$Res>? get source {
    if (_self.source == null) {
    return null;
  }

  return $FfiTreeSourceCopyWith<$Res>(_self.source!, (value) {
    return _then(_self.copyWith(source: value));
  });
}
}

/// @nodoc


class FfiCommand_OpenFile extends FfiCommand {
  const FfiCommand_OpenFile({required this.path}): super._();
  

 final  String path;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_OpenFileCopyWith<FfiCommand_OpenFile> get copyWith => _$FfiCommand_OpenFileCopyWithImpl<FfiCommand_OpenFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_OpenFile&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'FfiCommand.openFile(path: $path)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_OpenFileCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_OpenFileCopyWith(FfiCommand_OpenFile value, $Res Function(FfiCommand_OpenFile) _then) = _$FfiCommand_OpenFileCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$FfiCommand_OpenFileCopyWithImpl<$Res>
    implements $FfiCommand_OpenFileCopyWith<$Res> {
  _$FfiCommand_OpenFileCopyWithImpl(this._self, this._then);

  final FfiCommand_OpenFile _self;
  final $Res Function(FfiCommand_OpenFile) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(FfiCommand_OpenFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_RefreshPulls extends FfiCommand {
  const FfiCommand_RefreshPulls({required this.closed}): super._();
  

 final  bool closed;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RefreshPullsCopyWith<FfiCommand_RefreshPulls> get copyWith => _$FfiCommand_RefreshPullsCopyWithImpl<FfiCommand_RefreshPulls>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RefreshPulls&&(identical(other.closed, closed) || other.closed == closed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,closed);
}

@override
String toString() {
    return 'FfiCommand.refreshPulls(closed: $closed)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RefreshPullsCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RefreshPullsCopyWith(FfiCommand_RefreshPulls value, $Res Function(FfiCommand_RefreshPulls) _then) = _$FfiCommand_RefreshPullsCopyWithImpl;
@useResult
$Res call({
 bool closed
});




}
/// @nodoc
class _$FfiCommand_RefreshPullsCopyWithImpl<$Res>
    implements $FfiCommand_RefreshPullsCopyWith<$Res> {
  _$FfiCommand_RefreshPullsCopyWithImpl(this._self, this._then);

  final FfiCommand_RefreshPulls _self;
  final $Res Function(FfiCommand_RefreshPulls) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? closed = null,}) {
  return _then(FfiCommand_RefreshPulls(
closed: null == closed ? _self.closed : closed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_SelectPull extends FfiCommand {
  const FfiCommand_SelectPull({this.number}): super._();
  

 final  int? number;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SelectPullCopyWith<FfiCommand_SelectPull> get copyWith => _$FfiCommand_SelectPullCopyWithImpl<FfiCommand_SelectPull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SelectPull&&(identical(other.number, number) || other.number == number));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number);
}

@override
String toString() {
    return 'FfiCommand.selectPull(number: $number)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SelectPullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SelectPullCopyWith(FfiCommand_SelectPull value, $Res Function(FfiCommand_SelectPull) _then) = _$FfiCommand_SelectPullCopyWithImpl;
@useResult
$Res call({
 int? number
});




}
/// @nodoc
class _$FfiCommand_SelectPullCopyWithImpl<$Res>
    implements $FfiCommand_SelectPullCopyWith<$Res> {
  _$FfiCommand_SelectPullCopyWithImpl(this._self, this._then);

  final FfiCommand_SelectPull _self;
  final $Res Function(FfiCommand_SelectPull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = freezed,}) {
  return _then(FfiCommand_SelectPull(
number: freezed == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class FfiCommand_CreatePull extends FfiCommand {
  const FfiCommand_CreatePull({required this.source, required this.target, required this.title, required this.body, required this.draft}): super._();
  

 final  String source;
 final  String target;
 final  String title;
 final  String body;
 final  bool draft;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CreatePullCopyWith<FfiCommand_CreatePull> get copyWith => _$FfiCommand_CreatePullCopyWithImpl<FfiCommand_CreatePull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CreatePull&&(identical(other.source, source) || other.source == source)&&(identical(other.target, target) || other.target == target)&&(identical(other.title, title) || other.title == title)&&(identical(other.body, body) || other.body == body)&&(identical(other.draft, draft) || other.draft == draft));
}


@override
int get hashCode {
    return Object.hash(runtimeType,source,target,title,body,draft);
}

@override
String toString() {
    return 'FfiCommand.createPull(source: $source, target: $target, title: $title, body: $body, draft: $draft)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CreatePullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CreatePullCopyWith(FfiCommand_CreatePull value, $Res Function(FfiCommand_CreatePull) _then) = _$FfiCommand_CreatePullCopyWithImpl;
@useResult
$Res call({
 String source, String target, String title, String body, bool draft
});




}
/// @nodoc
class _$FfiCommand_CreatePullCopyWithImpl<$Res>
    implements $FfiCommand_CreatePullCopyWith<$Res> {
  _$FfiCommand_CreatePullCopyWithImpl(this._self, this._then);

  final FfiCommand_CreatePull _self;
  final $Res Function(FfiCommand_CreatePull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? source = null,Object? target = null,Object? title = null,Object? body = null,Object? draft = null,}) {
  return _then(FfiCommand_CreatePull(
source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,target: null == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,draft: null == draft ? _self.draft : draft // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_MergePull extends FfiCommand {
  const FfiCommand_MergePull({required this.number, required this.method, required this.deleteBranch}): super._();
  

 final  int number;
 final  FfiMergeMethod method;
 final  bool deleteBranch;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_MergePullCopyWith<FfiCommand_MergePull> get copyWith => _$FfiCommand_MergePullCopyWithImpl<FfiCommand_MergePull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_MergePull&&(identical(other.number, number) || other.number == number)&&(identical(other.method, method) || other.method == method)&&(identical(other.deleteBranch, deleteBranch) || other.deleteBranch == deleteBranch));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,method,deleteBranch);
}

@override
String toString() {
    return 'FfiCommand.mergePull(number: $number, method: $method, deleteBranch: $deleteBranch)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_MergePullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_MergePullCopyWith(FfiCommand_MergePull value, $Res Function(FfiCommand_MergePull) _then) = _$FfiCommand_MergePullCopyWithImpl;
@useResult
$Res call({
 int number, FfiMergeMethod method, bool deleteBranch
});




}
/// @nodoc
class _$FfiCommand_MergePullCopyWithImpl<$Res>
    implements $FfiCommand_MergePullCopyWith<$Res> {
  _$FfiCommand_MergePullCopyWithImpl(this._self, this._then);

  final FfiCommand_MergePull _self;
  final $Res Function(FfiCommand_MergePull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,Object? method = null,Object? deleteBranch = null,}) {
  return _then(FfiCommand_MergePull(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as FfiMergeMethod,deleteBranch: null == deleteBranch ? _self.deleteBranch : deleteBranch // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_ClosePull extends FfiCommand {
  const FfiCommand_ClosePull({required this.number}): super._();
  

 final  int number;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ClosePullCopyWith<FfiCommand_ClosePull> get copyWith => _$FfiCommand_ClosePullCopyWithImpl<FfiCommand_ClosePull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ClosePull&&(identical(other.number, number) || other.number == number));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number);
}

@override
String toString() {
    return 'FfiCommand.closePull(number: $number)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ClosePullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ClosePullCopyWith(FfiCommand_ClosePull value, $Res Function(FfiCommand_ClosePull) _then) = _$FfiCommand_ClosePullCopyWithImpl;
@useResult
$Res call({
 int number
});




}
/// @nodoc
class _$FfiCommand_ClosePullCopyWithImpl<$Res>
    implements $FfiCommand_ClosePullCopyWith<$Res> {
  _$FfiCommand_ClosePullCopyWithImpl(this._self, this._then);

  final FfiCommand_ClosePull _self;
  final $Res Function(FfiCommand_ClosePull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,}) {
  return _then(FfiCommand_ClosePull(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_ReviewPull extends FfiCommand {
  const FfiCommand_ReviewPull({required this.number, required this.verdict, required this.body}): super._();
  

 final  int number;
 final  FfiReviewVerdict verdict;
 final  String body;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ReviewPullCopyWith<FfiCommand_ReviewPull> get copyWith => _$FfiCommand_ReviewPullCopyWithImpl<FfiCommand_ReviewPull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ReviewPull&&(identical(other.number, number) || other.number == number)&&(identical(other.verdict, verdict) || other.verdict == verdict)&&(identical(other.body, body) || other.body == body));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,verdict,body);
}

@override
String toString() {
    return 'FfiCommand.reviewPull(number: $number, verdict: $verdict, body: $body)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ReviewPullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ReviewPullCopyWith(FfiCommand_ReviewPull value, $Res Function(FfiCommand_ReviewPull) _then) = _$FfiCommand_ReviewPullCopyWithImpl;
@useResult
$Res call({
 int number, FfiReviewVerdict verdict, String body
});




}
/// @nodoc
class _$FfiCommand_ReviewPullCopyWithImpl<$Res>
    implements $FfiCommand_ReviewPullCopyWith<$Res> {
  _$FfiCommand_ReviewPullCopyWithImpl(this._self, this._then);

  final FfiCommand_ReviewPull _self;
  final $Res Function(FfiCommand_ReviewPull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,Object? verdict = null,Object? body = null,}) {
  return _then(FfiCommand_ReviewPull(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,verdict: null == verdict ? _self.verdict : verdict // ignore: cast_nullable_to_non_nullable
as FfiReviewVerdict,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CommentPull extends FfiCommand {
  const FfiCommand_CommentPull({required this.number, required this.body}): super._();
  

 final  int number;
 final  String body;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CommentPullCopyWith<FfiCommand_CommentPull> get copyWith => _$FfiCommand_CommentPullCopyWithImpl<FfiCommand_CommentPull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CommentPull&&(identical(other.number, number) || other.number == number)&&(identical(other.body, body) || other.body == body));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,body);
}

@override
String toString() {
    return 'FfiCommand.commentPull(number: $number, body: $body)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CommentPullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CommentPullCopyWith(FfiCommand_CommentPull value, $Res Function(FfiCommand_CommentPull) _then) = _$FfiCommand_CommentPullCopyWithImpl;
@useResult
$Res call({
 int number, String body
});




}
/// @nodoc
class _$FfiCommand_CommentPullCopyWithImpl<$Res>
    implements $FfiCommand_CommentPullCopyWith<$Res> {
  _$FfiCommand_CommentPullCopyWithImpl(this._self, this._then);

  final FfiCommand_CommentPull _self;
  final $Res Function(FfiCommand_CommentPull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,Object? body = null,}) {
  return _then(FfiCommand_CommentPull(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CheckoutPull extends FfiCommand {
  const FfiCommand_CheckoutPull({required this.number}): super._();
  

 final  int number;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CheckoutPullCopyWith<FfiCommand_CheckoutPull> get copyWith => _$FfiCommand_CheckoutPullCopyWithImpl<FfiCommand_CheckoutPull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CheckoutPull&&(identical(other.number, number) || other.number == number));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number);
}

@override
String toString() {
    return 'FfiCommand.checkoutPull(number: $number)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CheckoutPullCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CheckoutPullCopyWith(FfiCommand_CheckoutPull value, $Res Function(FfiCommand_CheckoutPull) _then) = _$FfiCommand_CheckoutPullCopyWithImpl;
@useResult
$Res call({
 int number
});




}
/// @nodoc
class _$FfiCommand_CheckoutPullCopyWithImpl<$Res>
    implements $FfiCommand_CheckoutPullCopyWith<$Res> {
  _$FfiCommand_CheckoutPullCopyWithImpl(this._self, this._then);

  final FfiCommand_CheckoutPull _self;
  final $Res Function(FfiCommand_CheckoutPull) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,}) {
  return _then(FfiCommand_CheckoutPull(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_OpenPullPage extends FfiCommand {
  const FfiCommand_OpenPullPage({required this.number}): super._();
  

 final  int number;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_OpenPullPageCopyWith<FfiCommand_OpenPullPage> get copyWith => _$FfiCommand_OpenPullPageCopyWithImpl<FfiCommand_OpenPullPage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_OpenPullPage&&(identical(other.number, number) || other.number == number));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number);
}

@override
String toString() {
    return 'FfiCommand.openPullPage(number: $number)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_OpenPullPageCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_OpenPullPageCopyWith(FfiCommand_OpenPullPage value, $Res Function(FfiCommand_OpenPullPage) _then) = _$FfiCommand_OpenPullPageCopyWithImpl;
@useResult
$Res call({
 int number
});




}
/// @nodoc
class _$FfiCommand_OpenPullPageCopyWithImpl<$Res>
    implements $FfiCommand_OpenPullPageCopyWith<$Res> {
  _$FfiCommand_OpenPullPageCopyWithImpl(this._self, this._then);

  final FfiCommand_OpenPullPage _self;
  final $Res Function(FfiCommand_OpenPullPage) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? number = null,}) {
  return _then(FfiCommand_OpenPullPage(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FfiCommand_OpenLink extends FfiCommand {
  const FfiCommand_OpenLink({required this.url}): super._();
  

 final  String url;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_OpenLinkCopyWith<FfiCommand_OpenLink> get copyWith => _$FfiCommand_OpenLinkCopyWithImpl<FfiCommand_OpenLink>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_OpenLink&&(identical(other.url, url) || other.url == url));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url);
}

@override
String toString() {
    return 'FfiCommand.openLink(url: $url)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_OpenLinkCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_OpenLinkCopyWith(FfiCommand_OpenLink value, $Res Function(FfiCommand_OpenLink) _then) = _$FfiCommand_OpenLinkCopyWithImpl;
@useResult
$Res call({
 String url
});




}
/// @nodoc
class _$FfiCommand_OpenLinkCopyWithImpl<$Res>
    implements $FfiCommand_OpenLinkCopyWith<$Res> {
  _$FfiCommand_OpenLinkCopyWithImpl(this._self, this._then);

  final FfiCommand_OpenLink _self;
  final $Res Function(FfiCommand_OpenLink) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? url = null,}) {
  return _then(FfiCommand_OpenLink(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_RefreshActions extends FfiCommand {
  const FfiCommand_RefreshActions({required this.workflows}): super._();
  

 final  bool workflows;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RefreshActionsCopyWith<FfiCommand_RefreshActions> get copyWith => _$FfiCommand_RefreshActionsCopyWithImpl<FfiCommand_RefreshActions>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RefreshActions&&(identical(other.workflows, workflows) || other.workflows == workflows));
}


@override
int get hashCode {
    return Object.hash(runtimeType,workflows);
}

@override
String toString() {
    return 'FfiCommand.refreshActions(workflows: $workflows)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RefreshActionsCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RefreshActionsCopyWith(FfiCommand_RefreshActions value, $Res Function(FfiCommand_RefreshActions) _then) = _$FfiCommand_RefreshActionsCopyWithImpl;
@useResult
$Res call({
 bool workflows
});




}
/// @nodoc
class _$FfiCommand_RefreshActionsCopyWithImpl<$Res>
    implements $FfiCommand_RefreshActionsCopyWith<$Res> {
  _$FfiCommand_RefreshActionsCopyWithImpl(this._self, this._then);

  final FfiCommand_RefreshActions _self;
  final $Res Function(FfiCommand_RefreshActions) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? workflows = null,}) {
  return _then(FfiCommand_RefreshActions(
workflows: null == workflows ? _self.workflows : workflows // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_SelectRun extends FfiCommand {
  const FfiCommand_SelectRun({this.id}): super._();
  

 final  PlatformInt64? id;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SelectRunCopyWith<FfiCommand_SelectRun> get copyWith => _$FfiCommand_SelectRunCopyWithImpl<FfiCommand_SelectRun>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SelectRun&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'FfiCommand.selectRun(id: $id)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SelectRunCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SelectRunCopyWith(FfiCommand_SelectRun value, $Res Function(FfiCommand_SelectRun) _then) = _$FfiCommand_SelectRunCopyWithImpl;
@useResult
$Res call({
 PlatformInt64? id
});




}
/// @nodoc
class _$FfiCommand_SelectRunCopyWithImpl<$Res>
    implements $FfiCommand_SelectRunCopyWith<$Res> {
  _$FfiCommand_SelectRunCopyWithImpl(this._self, this._then);

  final FfiCommand_SelectRun _self;
  final $Res Function(FfiCommand_SelectRun) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = freezed,}) {
  return _then(FfiCommand_SelectRun(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as PlatformInt64?,
  ));
}


}

/// @nodoc


class FfiCommand_DispatchWorkflow extends FfiCommand {
  const FfiCommand_DispatchWorkflow({required this.workflow, required this.reference, required  List<FfiInputValue> inputs}): _inputs = inputs,super._();
  

 final  String workflow;
 final  String reference;
 final  List<FfiInputValue> _inputs;
 List<FfiInputValue> get inputs {
  if (_inputs is EqualUnmodifiableListView) return _inputs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_inputs);
}


/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DispatchWorkflowCopyWith<FfiCommand_DispatchWorkflow> get copyWith => _$FfiCommand_DispatchWorkflowCopyWithImpl<FfiCommand_DispatchWorkflow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DispatchWorkflow&&(identical(other.workflow, workflow) || other.workflow == workflow)&&(identical(other.reference, reference) || other.reference == reference)&&const DeepCollectionEquality().equals(other.inputs, _inputs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,workflow,reference,const DeepCollectionEquality().hash(_inputs));
}

@override
String toString() {
    return 'FfiCommand.dispatchWorkflow(workflow: $workflow, reference: $reference, inputs: $inputs)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DispatchWorkflowCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DispatchWorkflowCopyWith(FfiCommand_DispatchWorkflow value, $Res Function(FfiCommand_DispatchWorkflow) _then) = _$FfiCommand_DispatchWorkflowCopyWithImpl;
@useResult
$Res call({
 String workflow, String reference, List<FfiInputValue> inputs
});




}
/// @nodoc
class _$FfiCommand_DispatchWorkflowCopyWithImpl<$Res>
    implements $FfiCommand_DispatchWorkflowCopyWith<$Res> {
  _$FfiCommand_DispatchWorkflowCopyWithImpl(this._self, this._then);

  final FfiCommand_DispatchWorkflow _self;
  final $Res Function(FfiCommand_DispatchWorkflow) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? workflow = null,Object? reference = null,Object? inputs = null,}) {
  return _then(FfiCommand_DispatchWorkflow(
workflow: null == workflow ? _self.workflow : workflow // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,inputs: null == inputs ? _self._inputs : inputs // ignore: cast_nullable_to_non_nullable
as List<FfiInputValue>,
  ));
}


}

/// @nodoc


class FfiCommand_RerunRun extends FfiCommand {
  const FfiCommand_RerunRun({required this.id, required this.failedOnly}): super._();
  

 final  PlatformInt64 id;
 final  bool failedOnly;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_RerunRunCopyWith<FfiCommand_RerunRun> get copyWith => _$FfiCommand_RerunRunCopyWithImpl<FfiCommand_RerunRun>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_RerunRun&&(identical(other.id, id) || other.id == id)&&(identical(other.failedOnly, failedOnly) || other.failedOnly == failedOnly));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,failedOnly);
}

@override
String toString() {
    return 'FfiCommand.rerunRun(id: $id, failedOnly: $failedOnly)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_RerunRunCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_RerunRunCopyWith(FfiCommand_RerunRun value, $Res Function(FfiCommand_RerunRun) _then) = _$FfiCommand_RerunRunCopyWithImpl;
@useResult
$Res call({
 PlatformInt64 id, bool failedOnly
});




}
/// @nodoc
class _$FfiCommand_RerunRunCopyWithImpl<$Res>
    implements $FfiCommand_RerunRunCopyWith<$Res> {
  _$FfiCommand_RerunRunCopyWithImpl(this._self, this._then);

  final FfiCommand_RerunRun _self;
  final $Res Function(FfiCommand_RerunRun) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,Object? failedOnly = null,}) {
  return _then(FfiCommand_RerunRun(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as PlatformInt64,failedOnly: null == failedOnly ? _self.failedOnly : failedOnly // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_CancelRun extends FfiCommand {
  const FfiCommand_CancelRun({required this.id}): super._();
  

 final  PlatformInt64 id;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CancelRunCopyWith<FfiCommand_CancelRun> get copyWith => _$FfiCommand_CancelRunCopyWithImpl<FfiCommand_CancelRun>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CancelRun&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'FfiCommand.cancelRun(id: $id)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CancelRunCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CancelRunCopyWith(FfiCommand_CancelRun value, $Res Function(FfiCommand_CancelRun) _then) = _$FfiCommand_CancelRunCopyWithImpl;
@useResult
$Res call({
 PlatformInt64 id
});




}
/// @nodoc
class _$FfiCommand_CancelRunCopyWithImpl<$Res>
    implements $FfiCommand_CancelRunCopyWith<$Res> {
  _$FfiCommand_CancelRunCopyWithImpl(this._self, this._then);

  final FfiCommand_CancelRun _self;
  final $Res Function(FfiCommand_CancelRun) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(FfiCommand_CancelRun(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as PlatformInt64,
  ));
}


}

/// @nodoc


class FfiCommand_Commit extends FfiCommand {
  const FfiCommand_Commit({required this.message}): super._();
  

 final  String message;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CommitCopyWith<FfiCommand_Commit> get copyWith => _$FfiCommand_CommitCopyWithImpl<FfiCommand_Commit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_Commit&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'FfiCommand.commit(message: $message)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CommitCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CommitCopyWith(FfiCommand_Commit value, $Res Function(FfiCommand_Commit) _then) = _$FfiCommand_CommitCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$FfiCommand_CommitCopyWithImpl<$Res>
    implements $FfiCommand_CommitCopyWith<$Res> {
  _$FfiCommand_CommitCopyWithImpl(this._self, this._then);

  final FfiCommand_Commit _self;
  final $Res Function(FfiCommand_Commit) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(FfiCommand_Commit(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_SetAmend extends FfiCommand {
  const FfiCommand_SetAmend({required this.on_}): super._();
  

 final  bool on_;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SetAmendCopyWith<FfiCommand_SetAmend> get copyWith => _$FfiCommand_SetAmendCopyWithImpl<FfiCommand_SetAmend>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SetAmend&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,on_);
}

@override
String toString() {
    return 'FfiCommand.setAmend(on_: $on_)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SetAmendCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SetAmendCopyWith(FfiCommand_SetAmend value, $Res Function(FfiCommand_SetAmend) _then) = _$FfiCommand_SetAmendCopyWithImpl;
@useResult
$Res call({
 bool on_
});




}
/// @nodoc
class _$FfiCommand_SetAmendCopyWithImpl<$Res>
    implements $FfiCommand_SetAmendCopyWith<$Res> {
  _$FfiCommand_SetAmendCopyWithImpl(this._self, this._then);

  final FfiCommand_SetAmend _self;
  final $Res Function(FfiCommand_SetAmend) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? on_ = null,}) {
  return _then(FfiCommand_SetAmend(
on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_SaveIdentity extends FfiCommand {
  const FfiCommand_SaveIdentity({required this.identity}): super._();
  

 final  FfiIdentity identity;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SaveIdentityCopyWith<FfiCommand_SaveIdentity> get copyWith => _$FfiCommand_SaveIdentityCopyWithImpl<FfiCommand_SaveIdentity>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SaveIdentity&&(identical(other.identity, identity) || other.identity == identity));
}


@override
int get hashCode {
    return Object.hash(runtimeType,identity);
}

@override
String toString() {
    return 'FfiCommand.saveIdentity(identity: $identity)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SaveIdentityCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SaveIdentityCopyWith(FfiCommand_SaveIdentity value, $Res Function(FfiCommand_SaveIdentity) _then) = _$FfiCommand_SaveIdentityCopyWithImpl;
@useResult
$Res call({
 FfiIdentity identity
});




}
/// @nodoc
class _$FfiCommand_SaveIdentityCopyWithImpl<$Res>
    implements $FfiCommand_SaveIdentityCopyWith<$Res> {
  _$FfiCommand_SaveIdentityCopyWithImpl(this._self, this._then);

  final FfiCommand_SaveIdentity _self;
  final $Res Function(FfiCommand_SaveIdentity) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? identity = null,}) {
  return _then(FfiCommand_SaveIdentity(
identity: null == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as FfiIdentity,
  ));
}


}

/// @nodoc


class FfiCommand_SetFetchPrune extends FfiCommand {
  const FfiCommand_SetFetchPrune({required this.on_}): super._();
  

 final  bool on_;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_SetFetchPruneCopyWith<FfiCommand_SetFetchPrune> get copyWith => _$FfiCommand_SetFetchPruneCopyWithImpl<FfiCommand_SetFetchPrune>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_SetFetchPrune&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,on_);
}

@override
String toString() {
    return 'FfiCommand.setFetchPrune(on_: $on_)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_SetFetchPruneCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_SetFetchPruneCopyWith(FfiCommand_SetFetchPrune value, $Res Function(FfiCommand_SetFetchPrune) _then) = _$FfiCommand_SetFetchPruneCopyWithImpl;
@useResult
$Res call({
 bool on_
});




}
/// @nodoc
class _$FfiCommand_SetFetchPruneCopyWithImpl<$Res>
    implements $FfiCommand_SetFetchPruneCopyWith<$Res> {
  _$FfiCommand_SetFetchPruneCopyWithImpl(this._self, this._then);

  final FfiCommand_SetFetchPrune _self;
  final $Res Function(FfiCommand_SetFetchPrune) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? on_ = null,}) {
  return _then(FfiCommand_SetFetchPrune(
on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_ConnectForge extends FfiCommand {
  const FfiCommand_ConnectForge({required this.kind, this.url, required this.token}): super._();
  

 final  FfiForgeKind kind;
 final  String? url;
 final  String token;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ConnectForgeCopyWith<FfiCommand_ConnectForge> get copyWith => _$FfiCommand_ConnectForgeCopyWithImpl<FfiCommand_ConnectForge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ConnectForge&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.url, url) || other.url == url)&&(identical(other.token, token) || other.token == token));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,url,token);
}

@override
String toString() {
    return 'FfiCommand.connectForge(kind: $kind, url: $url, token: $token)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ConnectForgeCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ConnectForgeCopyWith(FfiCommand_ConnectForge value, $Res Function(FfiCommand_ConnectForge) _then) = _$FfiCommand_ConnectForgeCopyWithImpl;
@useResult
$Res call({
 FfiForgeKind kind, String? url, String token
});




}
/// @nodoc
class _$FfiCommand_ConnectForgeCopyWithImpl<$Res>
    implements $FfiCommand_ConnectForgeCopyWith<$Res> {
  _$FfiCommand_ConnectForgeCopyWithImpl(this._self, this._then);

  final FfiCommand_ConnectForge _self;
  final $Res Function(FfiCommand_ConnectForge) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? url = freezed,Object? token = null,}) {
  return _then(FfiCommand_ConnectForge(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as FfiForgeKind,url: freezed == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String?,token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_ForgeSearch extends FfiCommand {
  const FfiCommand_ForgeSearch({required this.account, required this.query}): super._();
  

 final  String account;
 final  String query;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_ForgeSearchCopyWith<FfiCommand_ForgeSearch> get copyWith => _$FfiCommand_ForgeSearchCopyWithImpl<FfiCommand_ForgeSearch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_ForgeSearch&&(identical(other.account, account) || other.account == account)&&(identical(other.query, query) || other.query == query));
}


@override
int get hashCode {
    return Object.hash(runtimeType,account,query);
}

@override
String toString() {
    return 'FfiCommand.forgeSearch(account: $account, query: $query)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_ForgeSearchCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_ForgeSearchCopyWith(FfiCommand_ForgeSearch value, $Res Function(FfiCommand_ForgeSearch) _then) = _$FfiCommand_ForgeSearchCopyWithImpl;
@useResult
$Res call({
 String account, String query
});




}
/// @nodoc
class _$FfiCommand_ForgeSearchCopyWithImpl<$Res>
    implements $FfiCommand_ForgeSearchCopyWith<$Res> {
  _$FfiCommand_ForgeSearchCopyWithImpl(this._self, this._then);

  final FfiCommand_ForgeSearch _self;
  final $Res Function(FfiCommand_ForgeSearch) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? query = null,}) {
  return _then(FfiCommand_ForgeSearch(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_DisconnectForge extends FfiCommand {
  const FfiCommand_DisconnectForge({required this.account}): super._();
  

 final  String account;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_DisconnectForgeCopyWith<FfiCommand_DisconnectForge> get copyWith => _$FfiCommand_DisconnectForgeCopyWithImpl<FfiCommand_DisconnectForge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_DisconnectForge&&(identical(other.account, account) || other.account == account));
}


@override
int get hashCode {
    return Object.hash(runtimeType,account);
}

@override
String toString() {
    return 'FfiCommand.disconnectForge(account: $account)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_DisconnectForgeCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_DisconnectForgeCopyWith(FfiCommand_DisconnectForge value, $Res Function(FfiCommand_DisconnectForge) _then) = _$FfiCommand_DisconnectForgeCopyWithImpl;
@useResult
$Res call({
 String account
});




}
/// @nodoc
class _$FfiCommand_DisconnectForgeCopyWithImpl<$Res>
    implements $FfiCommand_DisconnectForgeCopyWith<$Res> {
  _$FfiCommand_DisconnectForgeCopyWithImpl(this._self, this._then);

  final FfiCommand_DisconnectForge _self;
  final $Res Function(FfiCommand_DisconnectForge) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,}) {
  return _then(FfiCommand_DisconnectForge(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiCommand_CheckForUpdates extends FfiCommand {
  const FfiCommand_CheckForUpdates({required this.interactive}): super._();
  

 final  bool interactive;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiCommand_CheckForUpdatesCopyWith<FfiCommand_CheckForUpdates> get copyWith => _$FfiCommand_CheckForUpdatesCopyWithImpl<FfiCommand_CheckForUpdates>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_CheckForUpdates&&(identical(other.interactive, interactive) || other.interactive == interactive));
}


@override
int get hashCode {
    return Object.hash(runtimeType,interactive);
}

@override
String toString() {
    return 'FfiCommand.checkForUpdates(interactive: $interactive)';
}


}

/// @nodoc
abstract mixin class $FfiCommand_CheckForUpdatesCopyWith<$Res> implements $FfiCommandCopyWith<$Res> {
  factory $FfiCommand_CheckForUpdatesCopyWith(FfiCommand_CheckForUpdates value, $Res Function(FfiCommand_CheckForUpdates) _then) = _$FfiCommand_CheckForUpdatesCopyWithImpl;
@useResult
$Res call({
 bool interactive
});




}
/// @nodoc
class _$FfiCommand_CheckForUpdatesCopyWithImpl<$Res>
    implements $FfiCommand_CheckForUpdatesCopyWith<$Res> {
  _$FfiCommand_CheckForUpdatesCopyWithImpl(this._self, this._then);

  final FfiCommand_CheckForUpdates _self;
  final $Res Function(FfiCommand_CheckForUpdates) _then;

/// Create a copy of FfiCommand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? interactive = null,}) {
  return _then(FfiCommand_CheckForUpdates(
interactive: null == interactive ? _self.interactive : interactive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiCommand_InstallUpdate extends FfiCommand {
  const FfiCommand_InstallUpdate(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_InstallUpdate);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.installUpdate()';
}


}




/// @nodoc


class FfiCommand_OpenReleasePage extends FfiCommand {
  const FfiCommand_OpenReleasePage(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiCommand_OpenReleasePage);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiCommand.openReleasePage()';
}


}




/// @nodoc
mixin _$FfiConflictOp {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiConflictOp()';
}


}

/// @nodoc
class $FfiConflictOpCopyWith<$Res>  {
$FfiConflictOpCopyWith(FfiConflictOp _, $Res Function(FfiConflictOp) __);
}


/// Adds pattern-matching-related methods to [FfiConflictOp].
extension FfiConflictOpPatterns on FfiConflictOp {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiConflictOp_Merge value)?  merge,TResult Function( FfiConflictOp_CherryPick value)?  cherryPick,TResult Function( FfiConflictOp_CherryPickCommits value)?  cherryPickCommits,TResult Function( FfiConflictOp_Revert value)?  revert,TResult Function( FfiConflictOp_Rebase value)?  rebase,TResult Function( FfiConflictOp_ApplyStash value)?  applyStash,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiConflictOp_Merge() when merge != null:
return merge(_that);case FfiConflictOp_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiConflictOp_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that);case FfiConflictOp_Revert() when revert != null:
return revert(_that);case FfiConflictOp_Rebase() when rebase != null:
return rebase(_that);case FfiConflictOp_ApplyStash() when applyStash != null:
return applyStash(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiConflictOp_Merge value)  merge,required TResult Function( FfiConflictOp_CherryPick value)  cherryPick,required TResult Function( FfiConflictOp_CherryPickCommits value)  cherryPickCommits,required TResult Function( FfiConflictOp_Revert value)  revert,required TResult Function( FfiConflictOp_Rebase value)  rebase,required TResult Function( FfiConflictOp_ApplyStash value)  applyStash,}){
final _that = this;
switch (_that) {
case FfiConflictOp_Merge():
return merge(_that);case FfiConflictOp_CherryPick():
return cherryPick(_that);case FfiConflictOp_CherryPickCommits():
return cherryPickCommits(_that);case FfiConflictOp_Revert():
return revert(_that);case FfiConflictOp_Rebase():
return rebase(_that);case FfiConflictOp_ApplyStash():
return applyStash(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiConflictOp_Merge value)?  merge,TResult? Function( FfiConflictOp_CherryPick value)?  cherryPick,TResult? Function( FfiConflictOp_CherryPickCommits value)?  cherryPickCommits,TResult? Function( FfiConflictOp_Revert value)?  revert,TResult? Function( FfiConflictOp_Rebase value)?  rebase,TResult? Function( FfiConflictOp_ApplyStash value)?  applyStash,}){
final _that = this;
switch (_that) {
case FfiConflictOp_Merge() when merge != null:
return merge(_that);case FfiConflictOp_CherryPick() when cherryPick != null:
return cherryPick(_that);case FfiConflictOp_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that);case FfiConflictOp_Revert() when revert != null:
return revert(_that);case FfiConflictOp_Rebase() when rebase != null:
return rebase(_that);case FfiConflictOp_ApplyStash() when applyStash != null:
return applyStash(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String rev)?  merge,TResult Function( String oid)?  cherryPick,TResult Function( List<String> oids)?  cherryPickCommits,TResult Function( String oid)?  revert,TResult Function( bool autostash)?  rebase,TResult Function( int index,  String oid,  bool pop)?  applyStash,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiConflictOp_Merge() when merge != null:
return merge(_that.rev);case FfiConflictOp_CherryPick() when cherryPick != null:
return cherryPick(_that.oid);case FfiConflictOp_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that.oids);case FfiConflictOp_Revert() when revert != null:
return revert(_that.oid);case FfiConflictOp_Rebase() when rebase != null:
return rebase(_that.autostash);case FfiConflictOp_ApplyStash() when applyStash != null:
return applyStash(_that.index,_that.oid,_that.pop);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String rev)  merge,required TResult Function( String oid)  cherryPick,required TResult Function( List<String> oids)  cherryPickCommits,required TResult Function( String oid)  revert,required TResult Function( bool autostash)  rebase,required TResult Function( int index,  String oid,  bool pop)  applyStash,}) {final _that = this;
switch (_that) {
case FfiConflictOp_Merge():
return merge(_that.rev);case FfiConflictOp_CherryPick():
return cherryPick(_that.oid);case FfiConflictOp_CherryPickCommits():
return cherryPickCommits(_that.oids);case FfiConflictOp_Revert():
return revert(_that.oid);case FfiConflictOp_Rebase():
return rebase(_that.autostash);case FfiConflictOp_ApplyStash():
return applyStash(_that.index,_that.oid,_that.pop);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String rev)?  merge,TResult? Function( String oid)?  cherryPick,TResult? Function( List<String> oids)?  cherryPickCommits,TResult? Function( String oid)?  revert,TResult? Function( bool autostash)?  rebase,TResult? Function( int index,  String oid,  bool pop)?  applyStash,}) {final _that = this;
switch (_that) {
case FfiConflictOp_Merge() when merge != null:
return merge(_that.rev);case FfiConflictOp_CherryPick() when cherryPick != null:
return cherryPick(_that.oid);case FfiConflictOp_CherryPickCommits() when cherryPickCommits != null:
return cherryPickCommits(_that.oids);case FfiConflictOp_Revert() when revert != null:
return revert(_that.oid);case FfiConflictOp_Rebase() when rebase != null:
return rebase(_that.autostash);case FfiConflictOp_ApplyStash() when applyStash != null:
return applyStash(_that.index,_that.oid,_that.pop);case _:
  return null;

}
}

}

/// @nodoc


class FfiConflictOp_Merge extends FfiConflictOp {
  const FfiConflictOp_Merge({required this.rev}): super._();
  

 final  String rev;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_MergeCopyWith<FfiConflictOp_Merge> get copyWith => _$FfiConflictOp_MergeCopyWithImpl<FfiConflictOp_Merge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_Merge&&(identical(other.rev, rev) || other.rev == rev));
}


@override
int get hashCode {
    return Object.hash(runtimeType,rev);
}

@override
String toString() {
    return 'FfiConflictOp.merge(rev: $rev)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_MergeCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_MergeCopyWith(FfiConflictOp_Merge value, $Res Function(FfiConflictOp_Merge) _then) = _$FfiConflictOp_MergeCopyWithImpl;
@useResult
$Res call({
 String rev
});




}
/// @nodoc
class _$FfiConflictOp_MergeCopyWithImpl<$Res>
    implements $FfiConflictOp_MergeCopyWith<$Res> {
  _$FfiConflictOp_MergeCopyWithImpl(this._self, this._then);

  final FfiConflictOp_Merge _self;
  final $Res Function(FfiConflictOp_Merge) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? rev = null,}) {
  return _then(FfiConflictOp_Merge(
rev: null == rev ? _self.rev : rev // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiConflictOp_CherryPick extends FfiConflictOp {
  const FfiConflictOp_CherryPick({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_CherryPickCopyWith<FfiConflictOp_CherryPick> get copyWith => _$FfiConflictOp_CherryPickCopyWithImpl<FfiConflictOp_CherryPick>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_CherryPick&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiConflictOp.cherryPick(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_CherryPickCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_CherryPickCopyWith(FfiConflictOp_CherryPick value, $Res Function(FfiConflictOp_CherryPick) _then) = _$FfiConflictOp_CherryPickCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiConflictOp_CherryPickCopyWithImpl<$Res>
    implements $FfiConflictOp_CherryPickCopyWith<$Res> {
  _$FfiConflictOp_CherryPickCopyWithImpl(this._self, this._then);

  final FfiConflictOp_CherryPick _self;
  final $Res Function(FfiConflictOp_CherryPick) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiConflictOp_CherryPick(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiConflictOp_CherryPickCommits extends FfiConflictOp {
  const FfiConflictOp_CherryPickCommits({required  List<String> oids}): _oids = oids,super._();
  

 final  List<String> _oids;
 List<String> get oids {
  if (_oids is EqualUnmodifiableListView) return _oids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_oids);
}


/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_CherryPickCommitsCopyWith<FfiConflictOp_CherryPickCommits> get copyWith => _$FfiConflictOp_CherryPickCommitsCopyWithImpl<FfiConflictOp_CherryPickCommits>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_CherryPickCommits&&const DeepCollectionEquality().equals(other.oids, _oids));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_oids));
}

@override
String toString() {
    return 'FfiConflictOp.cherryPickCommits(oids: $oids)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_CherryPickCommitsCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_CherryPickCommitsCopyWith(FfiConflictOp_CherryPickCommits value, $Res Function(FfiConflictOp_CherryPickCommits) _then) = _$FfiConflictOp_CherryPickCommitsCopyWithImpl;
@useResult
$Res call({
 List<String> oids
});




}
/// @nodoc
class _$FfiConflictOp_CherryPickCommitsCopyWithImpl<$Res>
    implements $FfiConflictOp_CherryPickCommitsCopyWith<$Res> {
  _$FfiConflictOp_CherryPickCommitsCopyWithImpl(this._self, this._then);

  final FfiConflictOp_CherryPickCommits _self;
  final $Res Function(FfiConflictOp_CherryPickCommits) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oids = null,}) {
  return _then(FfiConflictOp_CherryPickCommits(
oids: null == oids ? _self._oids : oids // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class FfiConflictOp_Revert extends FfiConflictOp {
  const FfiConflictOp_Revert({required this.oid}): super._();
  

 final  String oid;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_RevertCopyWith<FfiConflictOp_Revert> get copyWith => _$FfiConflictOp_RevertCopyWithImpl<FfiConflictOp_Revert>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_Revert&&(identical(other.oid, oid) || other.oid == oid));
}


@override
int get hashCode {
    return Object.hash(runtimeType,oid);
}

@override
String toString() {
    return 'FfiConflictOp.revert(oid: $oid)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_RevertCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_RevertCopyWith(FfiConflictOp_Revert value, $Res Function(FfiConflictOp_Revert) _then) = _$FfiConflictOp_RevertCopyWithImpl;
@useResult
$Res call({
 String oid
});




}
/// @nodoc
class _$FfiConflictOp_RevertCopyWithImpl<$Res>
    implements $FfiConflictOp_RevertCopyWith<$Res> {
  _$FfiConflictOp_RevertCopyWithImpl(this._self, this._then);

  final FfiConflictOp_Revert _self;
  final $Res Function(FfiConflictOp_Revert) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? oid = null,}) {
  return _then(FfiConflictOp_Revert(
oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiConflictOp_Rebase extends FfiConflictOp {
  const FfiConflictOp_Rebase({required this.autostash}): super._();
  

 final  bool autostash;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_RebaseCopyWith<FfiConflictOp_Rebase> get copyWith => _$FfiConflictOp_RebaseCopyWithImpl<FfiConflictOp_Rebase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_Rebase&&(identical(other.autostash, autostash) || other.autostash == autostash));
}


@override
int get hashCode {
    return Object.hash(runtimeType,autostash);
}

@override
String toString() {
    return 'FfiConflictOp.rebase(autostash: $autostash)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_RebaseCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_RebaseCopyWith(FfiConflictOp_Rebase value, $Res Function(FfiConflictOp_Rebase) _then) = _$FfiConflictOp_RebaseCopyWithImpl;
@useResult
$Res call({
 bool autostash
});




}
/// @nodoc
class _$FfiConflictOp_RebaseCopyWithImpl<$Res>
    implements $FfiConflictOp_RebaseCopyWith<$Res> {
  _$FfiConflictOp_RebaseCopyWithImpl(this._self, this._then);

  final FfiConflictOp_Rebase _self;
  final $Res Function(FfiConflictOp_Rebase) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? autostash = null,}) {
  return _then(FfiConflictOp_Rebase(
autostash: null == autostash ? _self.autostash : autostash // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiConflictOp_ApplyStash extends FfiConflictOp {
  const FfiConflictOp_ApplyStash({required this.index, required this.oid, required this.pop}): super._();
  

 final  int index;
 final  String oid;
 final  bool pop;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiConflictOp_ApplyStashCopyWith<FfiConflictOp_ApplyStash> get copyWith => _$FfiConflictOp_ApplyStashCopyWithImpl<FfiConflictOp_ApplyStash>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiConflictOp_ApplyStash&&(identical(other.index, index) || other.index == index)&&(identical(other.oid, oid) || other.oid == oid)&&(identical(other.pop, pop) || other.pop == pop));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,oid,pop);
}

@override
String toString() {
    return 'FfiConflictOp.applyStash(index: $index, oid: $oid, pop: $pop)';
}


}

/// @nodoc
abstract mixin class $FfiConflictOp_ApplyStashCopyWith<$Res> implements $FfiConflictOpCopyWith<$Res> {
  factory $FfiConflictOp_ApplyStashCopyWith(FfiConflictOp_ApplyStash value, $Res Function(FfiConflictOp_ApplyStash) _then) = _$FfiConflictOp_ApplyStashCopyWithImpl;
@useResult
$Res call({
 int index, String oid, bool pop
});




}
/// @nodoc
class _$FfiConflictOp_ApplyStashCopyWithImpl<$Res>
    implements $FfiConflictOp_ApplyStashCopyWith<$Res> {
  _$FfiConflictOp_ApplyStashCopyWithImpl(this._self, this._then);

  final FfiConflictOp_ApplyStash _self;
  final $Res Function(FfiConflictOp_ApplyStash) _then;

/// Create a copy of FfiConflictOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? index = null,Object? oid = null,Object? pop = null,}) {
  return _then(FfiConflictOp_ApplyStash(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,oid: null == oid ? _self.oid : oid // ignore: cast_nullable_to_non_nullable
as String,pop: null == pop ? _self.pop : pop // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$FfiEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent()';
}


}

/// @nodoc
class $FfiEventCopyWith<$Res>  {
$FfiEventCopyWith(FfiEvent _, $Res Function(FfiEvent) __);
}


/// Adds pattern-matching-related methods to [FfiEvent].
extension FfiEventPatterns on FfiEvent {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiEvent_Notify value)?  notify,TResult Function( FfiEvent_Navigate value)?  navigate,TResult Function( FfiEvent_RepoSwitched value)?  repoSwitched,TResult Function( FfiEvent_RepoClosed value)?  repoClosed,TResult Function( FfiEvent_WorkspaceSelected value)?  workspaceSelected,TResult Function( FfiEvent_IdentityDetected value)?  identityDetected,TResult Function( FfiEvent_ComposerPrefill value)?  composerPrefill,TResult Function( FfiEvent_ComposerClearIf value)?  composerClearIf,TResult Function( FfiEvent_ComposerClear value)?  composerClear,TResult Function( FfiEvent_AutoStashNeeded value)?  autoStashNeeded,TResult Function( FfiEvent_ForcePushNeeded value)?  forcePushNeeded,TResult Function( FfiEvent_CredentialsNeeded value)?  credentialsNeeded,TResult Function( FfiEvent_CredentialsClosed value)?  credentialsClosed,TResult Function( FfiEvent_RebaseEditorOpened value)?  rebaseEditorOpened,TResult Function( FfiEvent_RebaseEditorClosed value)?  rebaseEditorClosed,TResult Function( FfiEvent_ConflictsFound value)?  conflictsFound,TResult Function( FfiEvent_ForgeConnected value)?  forgeConnected,TResult Function( FfiEvent_UpdateAvailable value)?  updateAvailable,TResult Function( FfiEvent_Relaunch value)?  relaunch,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiEvent_Notify() when notify != null:
return notify(_that);case FfiEvent_Navigate() when navigate != null:
return navigate(_that);case FfiEvent_RepoSwitched() when repoSwitched != null:
return repoSwitched(_that);case FfiEvent_RepoClosed() when repoClosed != null:
return repoClosed(_that);case FfiEvent_WorkspaceSelected() when workspaceSelected != null:
return workspaceSelected(_that);case FfiEvent_IdentityDetected() when identityDetected != null:
return identityDetected(_that);case FfiEvent_ComposerPrefill() when composerPrefill != null:
return composerPrefill(_that);case FfiEvent_ComposerClearIf() when composerClearIf != null:
return composerClearIf(_that);case FfiEvent_ComposerClear() when composerClear != null:
return composerClear(_that);case FfiEvent_AutoStashNeeded() when autoStashNeeded != null:
return autoStashNeeded(_that);case FfiEvent_ForcePushNeeded() when forcePushNeeded != null:
return forcePushNeeded(_that);case FfiEvent_CredentialsNeeded() when credentialsNeeded != null:
return credentialsNeeded(_that);case FfiEvent_CredentialsClosed() when credentialsClosed != null:
return credentialsClosed(_that);case FfiEvent_RebaseEditorOpened() when rebaseEditorOpened != null:
return rebaseEditorOpened(_that);case FfiEvent_RebaseEditorClosed() when rebaseEditorClosed != null:
return rebaseEditorClosed(_that);case FfiEvent_ConflictsFound() when conflictsFound != null:
return conflictsFound(_that);case FfiEvent_ForgeConnected() when forgeConnected != null:
return forgeConnected(_that);case FfiEvent_UpdateAvailable() when updateAvailable != null:
return updateAvailable(_that);case FfiEvent_Relaunch() when relaunch != null:
return relaunch(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiEvent_Notify value)  notify,required TResult Function( FfiEvent_Navigate value)  navigate,required TResult Function( FfiEvent_RepoSwitched value)  repoSwitched,required TResult Function( FfiEvent_RepoClosed value)  repoClosed,required TResult Function( FfiEvent_WorkspaceSelected value)  workspaceSelected,required TResult Function( FfiEvent_IdentityDetected value)  identityDetected,required TResult Function( FfiEvent_ComposerPrefill value)  composerPrefill,required TResult Function( FfiEvent_ComposerClearIf value)  composerClearIf,required TResult Function( FfiEvent_ComposerClear value)  composerClear,required TResult Function( FfiEvent_AutoStashNeeded value)  autoStashNeeded,required TResult Function( FfiEvent_ForcePushNeeded value)  forcePushNeeded,required TResult Function( FfiEvent_CredentialsNeeded value)  credentialsNeeded,required TResult Function( FfiEvent_CredentialsClosed value)  credentialsClosed,required TResult Function( FfiEvent_RebaseEditorOpened value)  rebaseEditorOpened,required TResult Function( FfiEvent_RebaseEditorClosed value)  rebaseEditorClosed,required TResult Function( FfiEvent_ConflictsFound value)  conflictsFound,required TResult Function( FfiEvent_ForgeConnected value)  forgeConnected,required TResult Function( FfiEvent_UpdateAvailable value)  updateAvailable,required TResult Function( FfiEvent_Relaunch value)  relaunch,}){
final _that = this;
switch (_that) {
case FfiEvent_Notify():
return notify(_that);case FfiEvent_Navigate():
return navigate(_that);case FfiEvent_RepoSwitched():
return repoSwitched(_that);case FfiEvent_RepoClosed():
return repoClosed(_that);case FfiEvent_WorkspaceSelected():
return workspaceSelected(_that);case FfiEvent_IdentityDetected():
return identityDetected(_that);case FfiEvent_ComposerPrefill():
return composerPrefill(_that);case FfiEvent_ComposerClearIf():
return composerClearIf(_that);case FfiEvent_ComposerClear():
return composerClear(_that);case FfiEvent_AutoStashNeeded():
return autoStashNeeded(_that);case FfiEvent_ForcePushNeeded():
return forcePushNeeded(_that);case FfiEvent_CredentialsNeeded():
return credentialsNeeded(_that);case FfiEvent_CredentialsClosed():
return credentialsClosed(_that);case FfiEvent_RebaseEditorOpened():
return rebaseEditorOpened(_that);case FfiEvent_RebaseEditorClosed():
return rebaseEditorClosed(_that);case FfiEvent_ConflictsFound():
return conflictsFound(_that);case FfiEvent_ForgeConnected():
return forgeConnected(_that);case FfiEvent_UpdateAvailable():
return updateAvailable(_that);case FfiEvent_Relaunch():
return relaunch(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiEvent_Notify value)?  notify,TResult? Function( FfiEvent_Navigate value)?  navigate,TResult? Function( FfiEvent_RepoSwitched value)?  repoSwitched,TResult? Function( FfiEvent_RepoClosed value)?  repoClosed,TResult? Function( FfiEvent_WorkspaceSelected value)?  workspaceSelected,TResult? Function( FfiEvent_IdentityDetected value)?  identityDetected,TResult? Function( FfiEvent_ComposerPrefill value)?  composerPrefill,TResult? Function( FfiEvent_ComposerClearIf value)?  composerClearIf,TResult? Function( FfiEvent_ComposerClear value)?  composerClear,TResult? Function( FfiEvent_AutoStashNeeded value)?  autoStashNeeded,TResult? Function( FfiEvent_ForcePushNeeded value)?  forcePushNeeded,TResult? Function( FfiEvent_CredentialsNeeded value)?  credentialsNeeded,TResult? Function( FfiEvent_CredentialsClosed value)?  credentialsClosed,TResult? Function( FfiEvent_RebaseEditorOpened value)?  rebaseEditorOpened,TResult? Function( FfiEvent_RebaseEditorClosed value)?  rebaseEditorClosed,TResult? Function( FfiEvent_ConflictsFound value)?  conflictsFound,TResult? Function( FfiEvent_ForgeConnected value)?  forgeConnected,TResult? Function( FfiEvent_UpdateAvailable value)?  updateAvailable,TResult? Function( FfiEvent_Relaunch value)?  relaunch,}){
final _that = this;
switch (_that) {
case FfiEvent_Notify() when notify != null:
return notify(_that);case FfiEvent_Navigate() when navigate != null:
return navigate(_that);case FfiEvent_RepoSwitched() when repoSwitched != null:
return repoSwitched(_that);case FfiEvent_RepoClosed() when repoClosed != null:
return repoClosed(_that);case FfiEvent_WorkspaceSelected() when workspaceSelected != null:
return workspaceSelected(_that);case FfiEvent_IdentityDetected() when identityDetected != null:
return identityDetected(_that);case FfiEvent_ComposerPrefill() when composerPrefill != null:
return composerPrefill(_that);case FfiEvent_ComposerClearIf() when composerClearIf != null:
return composerClearIf(_that);case FfiEvent_ComposerClear() when composerClear != null:
return composerClear(_that);case FfiEvent_AutoStashNeeded() when autoStashNeeded != null:
return autoStashNeeded(_that);case FfiEvent_ForcePushNeeded() when forcePushNeeded != null:
return forcePushNeeded(_that);case FfiEvent_CredentialsNeeded() when credentialsNeeded != null:
return credentialsNeeded(_that);case FfiEvent_CredentialsClosed() when credentialsClosed != null:
return credentialsClosed(_that);case FfiEvent_RebaseEditorOpened() when rebaseEditorOpened != null:
return rebaseEditorOpened(_that);case FfiEvent_RebaseEditorClosed() when rebaseEditorClosed != null:
return rebaseEditorClosed(_that);case FfiEvent_ConflictsFound() when conflictsFound != null:
return conflictsFound(_that);case FfiEvent_ForgeConnected() when forgeConnected != null:
return forgeConnected(_that);case FfiEvent_UpdateAvailable() when updateAvailable != null:
return updateAvailable(_that);case FfiEvent_Relaunch() when relaunch != null:
return relaunch(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( FfiNoticeKind kind,  String text)?  notify,TResult Function( FfiView view)?  navigate,TResult Function()?  repoSwitched,TResult Function()?  repoClosed,TResult Function( bool changed)?  workspaceSelected,TResult Function( FfiIdentity identity)?  identityDetected,TResult Function( String text)?  composerPrefill,TResult Function( String text)?  composerClearIf,TResult Function()?  composerClear,TResult Function( FfiAutoStashTarget target)?  autoStashNeeded,TResult Function( String? branch)?  forcePushNeeded,TResult Function( String target,  bool ssh,  String? username)?  credentialsNeeded,TResult Function()?  credentialsClosed,TResult Function()?  rebaseEditorOpened,TResult Function()?  rebaseEditorClosed,TResult Function( FfiConflictOp op,  int files)?  conflictsFound,TResult Function( String account)?  forgeConnected,TResult Function()?  updateAvailable,TResult Function()?  relaunch,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiEvent_Notify() when notify != null:
return notify(_that.kind,_that.text);case FfiEvent_Navigate() when navigate != null:
return navigate(_that.view);case FfiEvent_RepoSwitched() when repoSwitched != null:
return repoSwitched();case FfiEvent_RepoClosed() when repoClosed != null:
return repoClosed();case FfiEvent_WorkspaceSelected() when workspaceSelected != null:
return workspaceSelected(_that.changed);case FfiEvent_IdentityDetected() when identityDetected != null:
return identityDetected(_that.identity);case FfiEvent_ComposerPrefill() when composerPrefill != null:
return composerPrefill(_that.text);case FfiEvent_ComposerClearIf() when composerClearIf != null:
return composerClearIf(_that.text);case FfiEvent_ComposerClear() when composerClear != null:
return composerClear();case FfiEvent_AutoStashNeeded() when autoStashNeeded != null:
return autoStashNeeded(_that.target);case FfiEvent_ForcePushNeeded() when forcePushNeeded != null:
return forcePushNeeded(_that.branch);case FfiEvent_CredentialsNeeded() when credentialsNeeded != null:
return credentialsNeeded(_that.target,_that.ssh,_that.username);case FfiEvent_CredentialsClosed() when credentialsClosed != null:
return credentialsClosed();case FfiEvent_RebaseEditorOpened() when rebaseEditorOpened != null:
return rebaseEditorOpened();case FfiEvent_RebaseEditorClosed() when rebaseEditorClosed != null:
return rebaseEditorClosed();case FfiEvent_ConflictsFound() when conflictsFound != null:
return conflictsFound(_that.op,_that.files);case FfiEvent_ForgeConnected() when forgeConnected != null:
return forgeConnected(_that.account);case FfiEvent_UpdateAvailable() when updateAvailable != null:
return updateAvailable();case FfiEvent_Relaunch() when relaunch != null:
return relaunch();case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( FfiNoticeKind kind,  String text)  notify,required TResult Function( FfiView view)  navigate,required TResult Function()  repoSwitched,required TResult Function()  repoClosed,required TResult Function( bool changed)  workspaceSelected,required TResult Function( FfiIdentity identity)  identityDetected,required TResult Function( String text)  composerPrefill,required TResult Function( String text)  composerClearIf,required TResult Function()  composerClear,required TResult Function( FfiAutoStashTarget target)  autoStashNeeded,required TResult Function( String? branch)  forcePushNeeded,required TResult Function( String target,  bool ssh,  String? username)  credentialsNeeded,required TResult Function()  credentialsClosed,required TResult Function()  rebaseEditorOpened,required TResult Function()  rebaseEditorClosed,required TResult Function( FfiConflictOp op,  int files)  conflictsFound,required TResult Function( String account)  forgeConnected,required TResult Function()  updateAvailable,required TResult Function()  relaunch,}) {final _that = this;
switch (_that) {
case FfiEvent_Notify():
return notify(_that.kind,_that.text);case FfiEvent_Navigate():
return navigate(_that.view);case FfiEvent_RepoSwitched():
return repoSwitched();case FfiEvent_RepoClosed():
return repoClosed();case FfiEvent_WorkspaceSelected():
return workspaceSelected(_that.changed);case FfiEvent_IdentityDetected():
return identityDetected(_that.identity);case FfiEvent_ComposerPrefill():
return composerPrefill(_that.text);case FfiEvent_ComposerClearIf():
return composerClearIf(_that.text);case FfiEvent_ComposerClear():
return composerClear();case FfiEvent_AutoStashNeeded():
return autoStashNeeded(_that.target);case FfiEvent_ForcePushNeeded():
return forcePushNeeded(_that.branch);case FfiEvent_CredentialsNeeded():
return credentialsNeeded(_that.target,_that.ssh,_that.username);case FfiEvent_CredentialsClosed():
return credentialsClosed();case FfiEvent_RebaseEditorOpened():
return rebaseEditorOpened();case FfiEvent_RebaseEditorClosed():
return rebaseEditorClosed();case FfiEvent_ConflictsFound():
return conflictsFound(_that.op,_that.files);case FfiEvent_ForgeConnected():
return forgeConnected(_that.account);case FfiEvent_UpdateAvailable():
return updateAvailable();case FfiEvent_Relaunch():
return relaunch();}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( FfiNoticeKind kind,  String text)?  notify,TResult? Function( FfiView view)?  navigate,TResult? Function()?  repoSwitched,TResult? Function()?  repoClosed,TResult? Function( bool changed)?  workspaceSelected,TResult? Function( FfiIdentity identity)?  identityDetected,TResult? Function( String text)?  composerPrefill,TResult? Function( String text)?  composerClearIf,TResult? Function()?  composerClear,TResult? Function( FfiAutoStashTarget target)?  autoStashNeeded,TResult? Function( String? branch)?  forcePushNeeded,TResult? Function( String target,  bool ssh,  String? username)?  credentialsNeeded,TResult? Function()?  credentialsClosed,TResult? Function()?  rebaseEditorOpened,TResult? Function()?  rebaseEditorClosed,TResult? Function( FfiConflictOp op,  int files)?  conflictsFound,TResult? Function( String account)?  forgeConnected,TResult? Function()?  updateAvailable,TResult? Function()?  relaunch,}) {final _that = this;
switch (_that) {
case FfiEvent_Notify() when notify != null:
return notify(_that.kind,_that.text);case FfiEvent_Navigate() when navigate != null:
return navigate(_that.view);case FfiEvent_RepoSwitched() when repoSwitched != null:
return repoSwitched();case FfiEvent_RepoClosed() when repoClosed != null:
return repoClosed();case FfiEvent_WorkspaceSelected() when workspaceSelected != null:
return workspaceSelected(_that.changed);case FfiEvent_IdentityDetected() when identityDetected != null:
return identityDetected(_that.identity);case FfiEvent_ComposerPrefill() when composerPrefill != null:
return composerPrefill(_that.text);case FfiEvent_ComposerClearIf() when composerClearIf != null:
return composerClearIf(_that.text);case FfiEvent_ComposerClear() when composerClear != null:
return composerClear();case FfiEvent_AutoStashNeeded() when autoStashNeeded != null:
return autoStashNeeded(_that.target);case FfiEvent_ForcePushNeeded() when forcePushNeeded != null:
return forcePushNeeded(_that.branch);case FfiEvent_CredentialsNeeded() when credentialsNeeded != null:
return credentialsNeeded(_that.target,_that.ssh,_that.username);case FfiEvent_CredentialsClosed() when credentialsClosed != null:
return credentialsClosed();case FfiEvent_RebaseEditorOpened() when rebaseEditorOpened != null:
return rebaseEditorOpened();case FfiEvent_RebaseEditorClosed() when rebaseEditorClosed != null:
return rebaseEditorClosed();case FfiEvent_ConflictsFound() when conflictsFound != null:
return conflictsFound(_that.op,_that.files);case FfiEvent_ForgeConnected() when forgeConnected != null:
return forgeConnected(_that.account);case FfiEvent_UpdateAvailable() when updateAvailable != null:
return updateAvailable();case FfiEvent_Relaunch() when relaunch != null:
return relaunch();case _:
  return null;

}
}

}

/// @nodoc


class FfiEvent_Notify extends FfiEvent {
  const FfiEvent_Notify({required this.kind, required this.text}): super._();
  

 final  FfiNoticeKind kind;
 final  String text;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_NotifyCopyWith<FfiEvent_Notify> get copyWith => _$FfiEvent_NotifyCopyWithImpl<FfiEvent_Notify>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_Notify&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,text);
}

@override
String toString() {
    return 'FfiEvent.notify(kind: $kind, text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_NotifyCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_NotifyCopyWith(FfiEvent_Notify value, $Res Function(FfiEvent_Notify) _then) = _$FfiEvent_NotifyCopyWithImpl;
@useResult
$Res call({
 FfiNoticeKind kind, String text
});




}
/// @nodoc
class _$FfiEvent_NotifyCopyWithImpl<$Res>
    implements $FfiEvent_NotifyCopyWith<$Res> {
  _$FfiEvent_NotifyCopyWithImpl(this._self, this._then);

  final FfiEvent_Notify _self;
  final $Res Function(FfiEvent_Notify) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? text = null,}) {
  return _then(FfiEvent_Notify(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as FfiNoticeKind,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiEvent_Navigate extends FfiEvent {
  const FfiEvent_Navigate({required this.view}): super._();
  

 final  FfiView view;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_NavigateCopyWith<FfiEvent_Navigate> get copyWith => _$FfiEvent_NavigateCopyWithImpl<FfiEvent_Navigate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_Navigate&&(identical(other.view, view) || other.view == view));
}


@override
int get hashCode {
    return Object.hash(runtimeType,view);
}

@override
String toString() {
    return 'FfiEvent.navigate(view: $view)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_NavigateCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_NavigateCopyWith(FfiEvent_Navigate value, $Res Function(FfiEvent_Navigate) _then) = _$FfiEvent_NavigateCopyWithImpl;
@useResult
$Res call({
 FfiView view
});




}
/// @nodoc
class _$FfiEvent_NavigateCopyWithImpl<$Res>
    implements $FfiEvent_NavigateCopyWith<$Res> {
  _$FfiEvent_NavigateCopyWithImpl(this._self, this._then);

  final FfiEvent_Navigate _self;
  final $Res Function(FfiEvent_Navigate) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? view = null,}) {
  return _then(FfiEvent_Navigate(
view: null == view ? _self.view : view // ignore: cast_nullable_to_non_nullable
as FfiView,
  ));
}


}

/// @nodoc


class FfiEvent_RepoSwitched extends FfiEvent {
  const FfiEvent_RepoSwitched(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_RepoSwitched);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.repoSwitched()';
}


}




/// @nodoc


class FfiEvent_RepoClosed extends FfiEvent {
  const FfiEvent_RepoClosed(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_RepoClosed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.repoClosed()';
}


}




/// @nodoc


class FfiEvent_WorkspaceSelected extends FfiEvent {
  const FfiEvent_WorkspaceSelected({required this.changed}): super._();
  

 final  bool changed;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_WorkspaceSelectedCopyWith<FfiEvent_WorkspaceSelected> get copyWith => _$FfiEvent_WorkspaceSelectedCopyWithImpl<FfiEvent_WorkspaceSelected>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_WorkspaceSelected&&(identical(other.changed, changed) || other.changed == changed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,changed);
}

@override
String toString() {
    return 'FfiEvent.workspaceSelected(changed: $changed)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_WorkspaceSelectedCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_WorkspaceSelectedCopyWith(FfiEvent_WorkspaceSelected value, $Res Function(FfiEvent_WorkspaceSelected) _then) = _$FfiEvent_WorkspaceSelectedCopyWithImpl;
@useResult
$Res call({
 bool changed
});




}
/// @nodoc
class _$FfiEvent_WorkspaceSelectedCopyWithImpl<$Res>
    implements $FfiEvent_WorkspaceSelectedCopyWith<$Res> {
  _$FfiEvent_WorkspaceSelectedCopyWithImpl(this._self, this._then);

  final FfiEvent_WorkspaceSelected _self;
  final $Res Function(FfiEvent_WorkspaceSelected) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? changed = null,}) {
  return _then(FfiEvent_WorkspaceSelected(
changed: null == changed ? _self.changed : changed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FfiEvent_IdentityDetected extends FfiEvent {
  const FfiEvent_IdentityDetected({required this.identity}): super._();
  

 final  FfiIdentity identity;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_IdentityDetectedCopyWith<FfiEvent_IdentityDetected> get copyWith => _$FfiEvent_IdentityDetectedCopyWithImpl<FfiEvent_IdentityDetected>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_IdentityDetected&&(identical(other.identity, identity) || other.identity == identity));
}


@override
int get hashCode {
    return Object.hash(runtimeType,identity);
}

@override
String toString() {
    return 'FfiEvent.identityDetected(identity: $identity)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_IdentityDetectedCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_IdentityDetectedCopyWith(FfiEvent_IdentityDetected value, $Res Function(FfiEvent_IdentityDetected) _then) = _$FfiEvent_IdentityDetectedCopyWithImpl;
@useResult
$Res call({
 FfiIdentity identity
});




}
/// @nodoc
class _$FfiEvent_IdentityDetectedCopyWithImpl<$Res>
    implements $FfiEvent_IdentityDetectedCopyWith<$Res> {
  _$FfiEvent_IdentityDetectedCopyWithImpl(this._self, this._then);

  final FfiEvent_IdentityDetected _self;
  final $Res Function(FfiEvent_IdentityDetected) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? identity = null,}) {
  return _then(FfiEvent_IdentityDetected(
identity: null == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as FfiIdentity,
  ));
}


}

/// @nodoc


class FfiEvent_ComposerPrefill extends FfiEvent {
  const FfiEvent_ComposerPrefill({required this.text}): super._();
  

 final  String text;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_ComposerPrefillCopyWith<FfiEvent_ComposerPrefill> get copyWith => _$FfiEvent_ComposerPrefillCopyWithImpl<FfiEvent_ComposerPrefill>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ComposerPrefill&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'FfiEvent.composerPrefill(text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_ComposerPrefillCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_ComposerPrefillCopyWith(FfiEvent_ComposerPrefill value, $Res Function(FfiEvent_ComposerPrefill) _then) = _$FfiEvent_ComposerPrefillCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$FfiEvent_ComposerPrefillCopyWithImpl<$Res>
    implements $FfiEvent_ComposerPrefillCopyWith<$Res> {
  _$FfiEvent_ComposerPrefillCopyWithImpl(this._self, this._then);

  final FfiEvent_ComposerPrefill _self;
  final $Res Function(FfiEvent_ComposerPrefill) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(FfiEvent_ComposerPrefill(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiEvent_ComposerClearIf extends FfiEvent {
  const FfiEvent_ComposerClearIf({required this.text}): super._();
  

 final  String text;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_ComposerClearIfCopyWith<FfiEvent_ComposerClearIf> get copyWith => _$FfiEvent_ComposerClearIfCopyWithImpl<FfiEvent_ComposerClearIf>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ComposerClearIf&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'FfiEvent.composerClearIf(text: $text)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_ComposerClearIfCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_ComposerClearIfCopyWith(FfiEvent_ComposerClearIf value, $Res Function(FfiEvent_ComposerClearIf) _then) = _$FfiEvent_ComposerClearIfCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$FfiEvent_ComposerClearIfCopyWithImpl<$Res>
    implements $FfiEvent_ComposerClearIfCopyWith<$Res> {
  _$FfiEvent_ComposerClearIfCopyWithImpl(this._self, this._then);

  final FfiEvent_ComposerClearIf _self;
  final $Res Function(FfiEvent_ComposerClearIf) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(FfiEvent_ComposerClearIf(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiEvent_ComposerClear extends FfiEvent {
  const FfiEvent_ComposerClear(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ComposerClear);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.composerClear()';
}


}




/// @nodoc


class FfiEvent_AutoStashNeeded extends FfiEvent {
  const FfiEvent_AutoStashNeeded({required this.target}): super._();
  

 final  FfiAutoStashTarget target;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_AutoStashNeededCopyWith<FfiEvent_AutoStashNeeded> get copyWith => _$FfiEvent_AutoStashNeededCopyWithImpl<FfiEvent_AutoStashNeeded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_AutoStashNeeded&&(identical(other.target, target) || other.target == target));
}


@override
int get hashCode {
    return Object.hash(runtimeType,target);
}

@override
String toString() {
    return 'FfiEvent.autoStashNeeded(target: $target)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_AutoStashNeededCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_AutoStashNeededCopyWith(FfiEvent_AutoStashNeeded value, $Res Function(FfiEvent_AutoStashNeeded) _then) = _$FfiEvent_AutoStashNeededCopyWithImpl;
@useResult
$Res call({
 FfiAutoStashTarget target
});


$FfiAutoStashTargetCopyWith<$Res> get target;

}
/// @nodoc
class _$FfiEvent_AutoStashNeededCopyWithImpl<$Res>
    implements $FfiEvent_AutoStashNeededCopyWith<$Res> {
  _$FfiEvent_AutoStashNeededCopyWithImpl(this._self, this._then);

  final FfiEvent_AutoStashNeeded _self;
  final $Res Function(FfiEvent_AutoStashNeeded) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? target = null,}) {
  return _then(FfiEvent_AutoStashNeeded(
target: null == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as FfiAutoStashTarget,
  ));
}

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiAutoStashTargetCopyWith<$Res> get target {
  
  return $FfiAutoStashTargetCopyWith<$Res>(_self.target, (value) {
    return _then(_self.copyWith(target: value));
  });
}
}

/// @nodoc


class FfiEvent_ForcePushNeeded extends FfiEvent {
  const FfiEvent_ForcePushNeeded({this.branch}): super._();
  

 final  String? branch;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_ForcePushNeededCopyWith<FfiEvent_ForcePushNeeded> get copyWith => _$FfiEvent_ForcePushNeededCopyWithImpl<FfiEvent_ForcePushNeeded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ForcePushNeeded&&(identical(other.branch, branch) || other.branch == branch));
}


@override
int get hashCode {
    return Object.hash(runtimeType,branch);
}

@override
String toString() {
    return 'FfiEvent.forcePushNeeded(branch: $branch)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_ForcePushNeededCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_ForcePushNeededCopyWith(FfiEvent_ForcePushNeeded value, $Res Function(FfiEvent_ForcePushNeeded) _then) = _$FfiEvent_ForcePushNeededCopyWithImpl;
@useResult
$Res call({
 String? branch
});




}
/// @nodoc
class _$FfiEvent_ForcePushNeededCopyWithImpl<$Res>
    implements $FfiEvent_ForcePushNeededCopyWith<$Res> {
  _$FfiEvent_ForcePushNeededCopyWithImpl(this._self, this._then);

  final FfiEvent_ForcePushNeeded _self;
  final $Res Function(FfiEvent_ForcePushNeeded) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? branch = freezed,}) {
  return _then(FfiEvent_ForcePushNeeded(
branch: freezed == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class FfiEvent_CredentialsNeeded extends FfiEvent {
  const FfiEvent_CredentialsNeeded({required this.target, required this.ssh, this.username}): super._();
  

 final  String target;
 final  bool ssh;
 final  String? username;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_CredentialsNeededCopyWith<FfiEvent_CredentialsNeeded> get copyWith => _$FfiEvent_CredentialsNeededCopyWithImpl<FfiEvent_CredentialsNeeded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_CredentialsNeeded&&(identical(other.target, target) || other.target == target)&&(identical(other.ssh, ssh) || other.ssh == ssh)&&(identical(other.username, username) || other.username == username));
}


@override
int get hashCode {
    return Object.hash(runtimeType,target,ssh,username);
}

@override
String toString() {
    return 'FfiEvent.credentialsNeeded(target: $target, ssh: $ssh, username: $username)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_CredentialsNeededCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_CredentialsNeededCopyWith(FfiEvent_CredentialsNeeded value, $Res Function(FfiEvent_CredentialsNeeded) _then) = _$FfiEvent_CredentialsNeededCopyWithImpl;
@useResult
$Res call({
 String target, bool ssh, String? username
});




}
/// @nodoc
class _$FfiEvent_CredentialsNeededCopyWithImpl<$Res>
    implements $FfiEvent_CredentialsNeededCopyWith<$Res> {
  _$FfiEvent_CredentialsNeededCopyWithImpl(this._self, this._then);

  final FfiEvent_CredentialsNeeded _self;
  final $Res Function(FfiEvent_CredentialsNeeded) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? target = null,Object? ssh = null,Object? username = freezed,}) {
  return _then(FfiEvent_CredentialsNeeded(
target: null == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String,ssh: null == ssh ? _self.ssh : ssh // ignore: cast_nullable_to_non_nullable
as bool,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class FfiEvent_CredentialsClosed extends FfiEvent {
  const FfiEvent_CredentialsClosed(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_CredentialsClosed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.credentialsClosed()';
}


}




/// @nodoc


class FfiEvent_RebaseEditorOpened extends FfiEvent {
  const FfiEvent_RebaseEditorOpened(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_RebaseEditorOpened);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.rebaseEditorOpened()';
}


}




/// @nodoc


class FfiEvent_RebaseEditorClosed extends FfiEvent {
  const FfiEvent_RebaseEditorClosed(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_RebaseEditorClosed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.rebaseEditorClosed()';
}


}




/// @nodoc


class FfiEvent_ConflictsFound extends FfiEvent {
  const FfiEvent_ConflictsFound({required this.op, required this.files}): super._();
  

 final  FfiConflictOp op;
 final  int files;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_ConflictsFoundCopyWith<FfiEvent_ConflictsFound> get copyWith => _$FfiEvent_ConflictsFoundCopyWithImpl<FfiEvent_ConflictsFound>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ConflictsFound&&(identical(other.op, op) || other.op == op)&&(identical(other.files, files) || other.files == files));
}


@override
int get hashCode {
    return Object.hash(runtimeType,op,files);
}

@override
String toString() {
    return 'FfiEvent.conflictsFound(op: $op, files: $files)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_ConflictsFoundCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_ConflictsFoundCopyWith(FfiEvent_ConflictsFound value, $Res Function(FfiEvent_ConflictsFound) _then) = _$FfiEvent_ConflictsFoundCopyWithImpl;
@useResult
$Res call({
 FfiConflictOp op, int files
});


$FfiConflictOpCopyWith<$Res> get op;

}
/// @nodoc
class _$FfiEvent_ConflictsFoundCopyWithImpl<$Res>
    implements $FfiEvent_ConflictsFoundCopyWith<$Res> {
  _$FfiEvent_ConflictsFoundCopyWithImpl(this._self, this._then);

  final FfiEvent_ConflictsFound _self;
  final $Res Function(FfiEvent_ConflictsFound) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? op = null,Object? files = null,}) {
  return _then(FfiEvent_ConflictsFound(
op: null == op ? _self.op : op // ignore: cast_nullable_to_non_nullable
as FfiConflictOp,files: null == files ? _self.files : files // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FfiConflictOpCopyWith<$Res> get op {
  
  return $FfiConflictOpCopyWith<$Res>(_self.op, (value) {
    return _then(_self.copyWith(op: value));
  });
}
}

/// @nodoc


class FfiEvent_ForgeConnected extends FfiEvent {
  const FfiEvent_ForgeConnected({required this.account}): super._();
  

 final  String account;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiEvent_ForgeConnectedCopyWith<FfiEvent_ForgeConnected> get copyWith => _$FfiEvent_ForgeConnectedCopyWithImpl<FfiEvent_ForgeConnected>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_ForgeConnected&&(identical(other.account, account) || other.account == account));
}


@override
int get hashCode {
    return Object.hash(runtimeType,account);
}

@override
String toString() {
    return 'FfiEvent.forgeConnected(account: $account)';
}


}

/// @nodoc
abstract mixin class $FfiEvent_ForgeConnectedCopyWith<$Res> implements $FfiEventCopyWith<$Res> {
  factory $FfiEvent_ForgeConnectedCopyWith(FfiEvent_ForgeConnected value, $Res Function(FfiEvent_ForgeConnected) _then) = _$FfiEvent_ForgeConnectedCopyWithImpl;
@useResult
$Res call({
 String account
});




}
/// @nodoc
class _$FfiEvent_ForgeConnectedCopyWithImpl<$Res>
    implements $FfiEvent_ForgeConnectedCopyWith<$Res> {
  _$FfiEvent_ForgeConnectedCopyWithImpl(this._self, this._then);

  final FfiEvent_ForgeConnected _self;
  final $Res Function(FfiEvent_ForgeConnected) _then;

/// Create a copy of FfiEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,}) {
  return _then(FfiEvent_ForgeConnected(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiEvent_UpdateAvailable extends FfiEvent {
  const FfiEvent_UpdateAvailable(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_UpdateAvailable);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.updateAvailable()';
}


}




/// @nodoc


class FfiEvent_Relaunch extends FfiEvent {
  const FfiEvent_Relaunch(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiEvent_Relaunch);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiEvent.relaunch()';
}


}




/// @nodoc
mixin _$FfiIconChoice {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiIconChoice);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'FfiIconChoice()';
}


}

/// @nodoc
class $FfiIconChoiceCopyWith<$Res>  {
$FfiIconChoiceCopyWith(FfiIconChoice _, $Res Function(FfiIconChoice) __);
}


/// Adds pattern-matching-related methods to [FfiIconChoice].
extension FfiIconChoicePatterns on FfiIconChoice {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FfiIconChoice_Symbol value)?  symbol,TResult Function( FfiIconChoice_Image value)?  image,TResult Function( FfiIconChoice_Upload value)?  upload,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FfiIconChoice_Symbol() when symbol != null:
return symbol(_that);case FfiIconChoice_Image() when image != null:
return image(_that);case FfiIconChoice_Upload() when upload != null:
return upload(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FfiIconChoice_Symbol value)  symbol,required TResult Function( FfiIconChoice_Image value)  image,required TResult Function( FfiIconChoice_Upload value)  upload,}){
final _that = this;
switch (_that) {
case FfiIconChoice_Symbol():
return symbol(_that);case FfiIconChoice_Image():
return image(_that);case FfiIconChoice_Upload():
return upload(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FfiIconChoice_Symbol value)?  symbol,TResult? Function( FfiIconChoice_Image value)?  image,TResult? Function( FfiIconChoice_Upload value)?  upload,}){
final _that = this;
switch (_that) {
case FfiIconChoice_Symbol() when symbol != null:
return symbol(_that);case FfiIconChoice_Image() when image != null:
return image(_that);case FfiIconChoice_Upload() when upload != null:
return upload(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String name)?  symbol,TResult Function( String id)?  image,TResult Function( Uint8List png)?  upload,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FfiIconChoice_Symbol() when symbol != null:
return symbol(_that.name);case FfiIconChoice_Image() when image != null:
return image(_that.id);case FfiIconChoice_Upload() when upload != null:
return upload(_that.png);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String name)  symbol,required TResult Function( String id)  image,required TResult Function( Uint8List png)  upload,}) {final _that = this;
switch (_that) {
case FfiIconChoice_Symbol():
return symbol(_that.name);case FfiIconChoice_Image():
return image(_that.id);case FfiIconChoice_Upload():
return upload(_that.png);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String name)?  symbol,TResult? Function( String id)?  image,TResult? Function( Uint8List png)?  upload,}) {final _that = this;
switch (_that) {
case FfiIconChoice_Symbol() when symbol != null:
return symbol(_that.name);case FfiIconChoice_Image() when image != null:
return image(_that.id);case FfiIconChoice_Upload() when upload != null:
return upload(_that.png);case _:
  return null;

}
}

}

/// @nodoc


class FfiIconChoice_Symbol extends FfiIconChoice {
  const FfiIconChoice_Symbol({required this.name}): super._();
  

 final  String name;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiIconChoice_SymbolCopyWith<FfiIconChoice_Symbol> get copyWith => _$FfiIconChoice_SymbolCopyWithImpl<FfiIconChoice_Symbol>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiIconChoice_Symbol&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'FfiIconChoice.symbol(name: $name)';
}


}

/// @nodoc
abstract mixin class $FfiIconChoice_SymbolCopyWith<$Res> implements $FfiIconChoiceCopyWith<$Res> {
  factory $FfiIconChoice_SymbolCopyWith(FfiIconChoice_Symbol value, $Res Function(FfiIconChoice_Symbol) _then) = _$FfiIconChoice_SymbolCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$FfiIconChoice_SymbolCopyWithImpl<$Res>
    implements $FfiIconChoice_SymbolCopyWith<$Res> {
  _$FfiIconChoice_SymbolCopyWithImpl(this._self, this._then);

  final FfiIconChoice_Symbol _self;
  final $Res Function(FfiIconChoice_Symbol) _then;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(FfiIconChoice_Symbol(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiIconChoice_Image extends FfiIconChoice {
  const FfiIconChoice_Image({required this.id}): super._();
  

 final  String id;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiIconChoice_ImageCopyWith<FfiIconChoice_Image> get copyWith => _$FfiIconChoice_ImageCopyWithImpl<FfiIconChoice_Image>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiIconChoice_Image&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'FfiIconChoice.image(id: $id)';
}


}

/// @nodoc
abstract mixin class $FfiIconChoice_ImageCopyWith<$Res> implements $FfiIconChoiceCopyWith<$Res> {
  factory $FfiIconChoice_ImageCopyWith(FfiIconChoice_Image value, $Res Function(FfiIconChoice_Image) _then) = _$FfiIconChoice_ImageCopyWithImpl;
@useResult
$Res call({
 String id
});




}
/// @nodoc
class _$FfiIconChoice_ImageCopyWithImpl<$Res>
    implements $FfiIconChoice_ImageCopyWith<$Res> {
  _$FfiIconChoice_ImageCopyWithImpl(this._self, this._then);

  final FfiIconChoice_Image _self;
  final $Res Function(FfiIconChoice_Image) _then;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(FfiIconChoice_Image(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FfiIconChoice_Upload extends FfiIconChoice {
  const FfiIconChoice_Upload({required this.png}): super._();
  

 final  Uint8List png;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FfiIconChoice_UploadCopyWith<FfiIconChoice_Upload> get copyWith => _$FfiIconChoice_UploadCopyWithImpl<FfiIconChoice_Upload>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FfiIconChoice_Upload&&const DeepCollectionEquality().equals(other.png, png));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(png));
}

@override
String toString() {
    return 'FfiIconChoice.upload(png: $png)';
}


}

/// @nodoc
abstract mixin class $FfiIconChoice_UploadCopyWith<$Res> implements $FfiIconChoiceCopyWith<$Res> {
  factory $FfiIconChoice_UploadCopyWith(FfiIconChoice_Upload value, $Res Function(FfiIconChoice_Upload) _then) = _$FfiIconChoice_UploadCopyWithImpl;
@useResult
$Res call({
 Uint8List png
});




}
/// @nodoc
class _$FfiIconChoice_UploadCopyWithImpl<$Res>
    implements $FfiIconChoice_UploadCopyWith<$Res> {
  _$FfiIconChoice_UploadCopyWithImpl(this._self, this._then);

  final FfiIconChoice_Upload _self;
  final $Res Function(FfiIconChoice_Upload) _then;

/// Create a copy of FfiIconChoice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? png = null,}) {
  return _then(FfiIconChoice_Upload(
png: null == png ? _self.png : png // ignore: cast_nullable_to_non_nullable
as Uint8List,
  ));
}


}

// dart format on

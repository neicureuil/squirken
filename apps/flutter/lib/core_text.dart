/// Translates the text the Rust core produces (notices, the busy / transfer
/// status line, git-layer errors), which it writes in English. An unknown
/// message (a raw libgit2 error, remote sideband text) passes through unchanged.
///
/// Keep in sync with the core (`controller/handlers.rs`, `GitError::Message`).
/// A message the core changes simply stops being translated — it never breaks.
library;

import 'l10n/l10n.dart';

abstract final class CoreText {
  static String translate(String text) {
    if (!L10n.french) return text;
    for (final rule in _rules) {
      final m = rule.$1.firstMatch(text);
      if (m != null) {
        return rule.$2([for (var i = 0; i <= m.groupCount; i++) m.group(i) ?? '']);
      }
    }
    return text;
  }

  static (RegExp, String Function(List<String>)) _rule(
          String pattern, String Function(List<String>) build) =>
      (RegExp('^$pattern\$', dotAll: true), build);

  /// A " · "-joined list of "`<repo>: <error>`" failures. An error may hold
  /// " · " itself (transfer details): a piece that doesn't start like
  /// "`<repo>: `" belongs to the failure before it.
  static String _failures(String s) {
    final items = <String>[];
    for (final part in s.split(' · ')) {
      if (items.isNotEmpty && !_failureStart.hasMatch(part)) {
        items[items.length - 1] = '${items.last} · $part';
      } else {
        items.add(part);
      }
    }
    return items.map(translate).join(' · ');
  }

  static final _failureStart = RegExp(r'^[^:·\s][^:·]*: ');

  /// A rebase notice, then its optional "(N empty commits skipped)".
  static String _skipped(String main, String skipped) =>
      skipped.isEmpty ? main : '$main (${translate(skipped)})';

  static String _mode(String m) => switch (m) {
        'soft' => tr('soft'),
        'mixed' => tr('mixed'),
        'hard' => tr('hard'),
        _ => m,
      };

  // Most specific first.
  static final List<(RegExp, String Function(List<String>))> _rules = [
    // Notices
    _rule(r'Added 1 repository', (g) => tr('Added 1 repository')),
    _rule(r'Added (\d+) repositories', (g) => tr('Added %@ repositories', [g[1]])),
    _rule(r'No new repositories found', (g) => tr('No new repositories found')),
    _rule(r'No repositories to fetch', (g) => tr('No repositories to fetch')),
    _rule(r'Nothing to pull', (g) => tr('Nothing to pull')),
    _rule(r'Fetched (\d+) of 1 repository — (.*)', (g) => tr('Fetched %@ of 1 repository — %@', [g[1], _failures(g[2])])),
    _rule(r'Pulled (\d+) of 1 repository — (.*)', (g) => tr('Pulled %@ of 1 repository — %@', [g[1], _failures(g[2])])),
    _rule(r'Fetched (\d+) of 1 repository', (g) => tr('Fetched %@ of 1 repository', [g[1]])),
    _rule(r'Pulled (\d+) of 1 repository', (g) => tr('Pulled %@ of 1 repository', [g[1]])),
    _rule(r'Fetched (\d+) of (\d+) repositories — (.*)', (g) => tr('Fetched %@ of %@ repositories — %@', [g[1], g[2], _failures(g[3])])),
    _rule(r'Pulled (\d+) of (\d+) repositories — (.*)', (g) => tr('Pulled %@ of %@ repositories — %@', [g[1], g[2], _failures(g[3])])),
    _rule(r'Fetched (\d+) of (\d+) repositories', (g) => tr('Fetched %@ of %@ repositories', [g[1], g[2]])),
    _rule(r'Pulled (\d+) of (\d+) repositories', (g) => tr('Pulled %@ of %@ repositories', [g[1], g[2]])),
    _rule(r'Already up to date', (g) => tr('Already up to date')),
    _rule(r'Couldn\x27t open repository: (.*)', (g) => tr('Couldn\'t open repository: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t read the working tree: (.*)', (g) => tr('Couldn\'t read the working tree: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t save the settings: (.*)', (g) => tr('Couldn\'t save the settings: %@', [g[1]])),
    _rule(r'Fetched — merging (.+) is left to do', (g) => tr('Fetched — merging %@ is left to do', [g[1]])),
    _rule(r'A question about a repository that is no longer open was skipped\.',
        (g) => tr('A question about a repository that is no longer open was skipped.')),
    _rule(r'That question was about a repository that is no longer open\.',
        (g) => tr('That question was about a repository that is no longer open.')),
    _rule(r'Couldn\x27t list the files: (.*)', (g) => tr('Couldn\'t list the files: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t open the file: (.*)', (g) => tr('Couldn\'t open the file: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t save the workspace icon: (.*)',
        (g) => tr('Couldn\'t save the workspace icon: %@', [translate(g[1])])),
    _rule(r'Checked out (\S+)', (g) => tr('Checked out %@', [g[1]])),
    _rule(r'Switched to (.+)', (g) => tr('Switched to %@', [g[1]])),
    _rule(r'Switched, but restoring your changes hit a conflict — +they\x27re saved in a stash\.', (g) => tr('Switched, but restoring your changes hit a conflict — they\'re saved in a stash.')),
    _rule(r'Restoring your local changes hit a conflict — they\x27re saved in a stash\.', (g) => tr('Restoring your local changes hit a conflict — they\'re saved in a stash.')),
    _rule(r'Switched — your local changes were restored', (g) => tr('Switched — your local changes were restored')),
    _rule(r'Switched', (g) => tr('Switched')),
    _rule(r'Created branch (.+)', (g) => tr('Created branch %@', [g[1]])),
    _rule(r'Created and switched to (.+)', (g) => tr('Created and switched to %@', [g[1]])),
    _rule(r'Deleted branch (.+)', (g) => tr('Deleted branch %@', [g[1]])),
    _rule(r'Created tag (.+)', (g) => tr('Created tag %@', [g[1]])),
    _rule(r'Deleted tag (.+)', (g) => tr('Deleted tag %@', [g[1]])),
    _rule(r'Created worktree (.+)', (g) => tr('Created worktree %@', [g[1]])),
    _rule(r'Removed worktree (.+)', (g) => tr('Removed worktree %@', [g[1]])),
    _rule(r'Pruned missing worktrees', (g) => tr('Pruned missing worktrees')),
    _rule(r'Cherry-picked (\S+)', (g) => tr('Cherry-picked %@', [g[1]])),
    _rule(r'Reverted (\S+)', (g) => tr('Reverted %@', [g[1]])),
    _rule(r'Reset \((\w+)\) to (\S+)', (g) => tr('Reset (%@) to %@', [_mode(g[1]), g[2]])),
    _rule(r'Rebased (.+) — 1 commit, now at (\S+)(?: \((.+)\))?', (g) => _skipped(tr('Rebased %@ — 1 commit, now at %@', [g[1], g[2]]), g[3])),
    _rule(r'Rebased (.+) — (\d+) commits, now at (\S+)(?: \((.+)\))?', (g) => _skipped(tr('Rebased %@ — %@ commits, now at %@', [g[1], g[2], g[3]]), g[4])),
    _rule(r'Cherry-picked 1 commit onto (.+), now at (\S+)(?: \((.+)\))?', (g) => _skipped(tr('Cherry-picked 1 commit onto %@, now at %@', [g[1], g[2]]), g[3])),
    _rule(r'Cherry-picked (\d+) commits onto (.+), now at (\S+)(?: \((.+)\))?', (g) => _skipped(tr('Cherry-picked %@ commits onto %@, now at %@', [g[1], g[2], g[3]]), g[4])),
    _rule(r'Nothing to cherry-pick — (.+) already has these changes', (g) => tr('Nothing to cherry-pick — %@ already has these changes', [g[1]])),
    _rule(r'1 empty commit skipped', (g) => tr('1 empty commit skipped')),
    _rule(r'(\d+) empty commits skipped', (g) => tr('%@ empty commits skipped', [g[1]])),
    _rule(r'Changes stashed', (g) => tr('Changes stashed')),
    _rule(r'Popped stash@\{(\d+)\}', (g) => tr('Popped stash@{%@}', [g[1]])),
    _rule(r'Applied stash@\{(\d+)\}', (g) => tr('Applied stash@{%@}', [g[1]])),
    _rule(r'Dropped stash@\{(\d+)\}', (g) => tr('Dropped stash@{%@}', [g[1]])),
    _rule(r'Fast-forwarded to (\S+)', (g) => tr('Fast-forwarded to %@', [g[1]])),
    _rule(r'Merged — created (\S+)', (g) => tr('Merged — created %@', [g[1]])),
    _rule(r'Stopped on conflicts in 1 file — resolve them to go on', (g) => tr('Stopped on conflicts in 1 file — resolve them to go on')),
    _rule(r'Stopped on conflicts in (\d+) files — resolve them to go on', (g) => tr('Stopped on conflicts in %@ files — resolve them to go on', [g[1]])),
    _rule(r'Merge aborted', (g) => tr('Merge aborted')),
    _rule(r'Cherry-pick aborted', (g) => tr('Cherry-pick aborted')),
    _rule(r'Revert aborted', (g) => tr('Revert aborted')),
    _rule(r'Rebase aborted', (g) => tr('Rebase aborted')),
    _rule(r'Resolved (.+)', (g) => tr('Resolved %@', [g[1]])),
    _rule(r'Marked (.+) as resolved', (g) => tr('Marked %@ as resolved', [g[1]])),
    _rule(r'Discarded changes to (.+)', (g) => tr('Discarded changes to %@', [g[1]])),
    _rule(r'Saved (.+)', (g) => tr('Saved %@', [g[1]])),
    _rule(r'Committed (\S+)', (g) => tr('Committed %@', [g[1]])),
    _rule(r'Amended (\S+)', (g) => tr('Amended %@', [g[1]])),
    _rule(r'Write a commit message first\.', (g) => tr('Write a commit message first.')),
    _rule(r'Repository cloned', (g) => tr('Repository cloned')),
    _rule(r'Pulled — fast-forwarded to (\S+)', (g) => tr('Pulled — fast-forwarded to %@', [g[1]])),
    _rule(r'Fetched from (.+) · 1 object', (g) => tr('Fetched from %@ · 1 object', [g[1]])),
    _rule(r'Fetched from (.+) · (\d+) objects', (g) => tr('Fetched from %@ · %@ objects', [g[1], g[2]])),
    _rule(r'Tag (.+) already exists on (.+) at another commit', (g) => tr('Tag %@ already exists on %@ at another commit', [g[1], g[2]])),
    _rule(r'No tag named (.+)', (g) => tr('No tag named %@', [g[1]])),
    _rule(r'Pushed tag (.+) to (.+)', (g) => tr('Pushed tag %@ to %@', [g[1], g[2]])),
    _rule(r'Pushed (.+)', (g) => tr('Pushed %@', [g[1]])),
    _rule(r'Pushed', (g) => tr('Pushed')),
    _rule(r'Connected to GitHub as (.+)', (g) => tr('Connected to GitHub as %@', [g[1]])),
    _rule(r'Connected to Gitea as (.+)', (g) => tr('Connected to Gitea as %@', [g[1]])),
    _rule(r'Connected to Azure DevOps as (.+)', (g) => tr('Connected to Azure DevOps as %@', [g[1]])),
    _rule(r'Token rejected: (.*)', (g) => tr('Token rejected: %@', [g[1]])),
    _rule(r'Gitea token rejected: (.*)', (g) => tr('Gitea token rejected: %@', [g[1]])),
    _rule(r'Azure DevOps token rejected: (.*)', (g) => tr('Azure DevOps token rejected: %@', [g[1]])),
    _rule(r'Keychain error: (.*)', (g) => tr('Keychain error: %@', [g[1]])),
    // Self-update
    _rule(r'GitHub returned (.*)', (g) => tr('GitHub returned %@', [g[1]])),
    _rule(r'Unexpected answer from GitHub', (g) => tr('Unexpected answer from GitHub')),
    _rule(r'Can\x27t write next to the app: (.*)', (g) => tr('Can\'t write next to the app: %@', [g[1]])),
    _rule(r'Download failed: (.*)', (g) => tr('Download failed: %@', [g[1]])),
    _rule(r'The release publishes no checksum', (g) => tr('The release publishes no checksum')),
    _rule(r'The downloaded file is corrupt \(checksum mismatch\)', (g) => tr('The downloaded file is corrupt (checksum mismatch)')),
    _rule(r'The downloaded archive is not the expected app', (g) => tr('The downloaded archive is not the expected app')),
    _rule(r'Can\x27t replace the app: (.*)', (g) => tr('Can\'t replace the app: %@', [g[1]])),
    _rule(r'Connect an account in Settings first\.', (g) => tr('Connect an account in Settings first.')),
    _rule(r'Use an https:// address for (.+): the token would travel unencrypted\.',
        (g) => tr('Use an https:// address for %@: the token would travel unencrypted.', [g[1]])),
    _rule(r'No token for (.+) — reconnect it in Settings\.', (g) => tr('No token for %@ — reconnect it in Settings.', [g[1]])),
    _rule(r'This Gitea account has no server URL\.', (g) => tr('This Gitea account has no server URL.')),
    // Pull requests
    _rule(r'Couldn\x27t load the pull requests: (.*)', (g) => tr('Couldn\'t load the pull requests: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t load pull request #(\d+): (.*)',
        (g) => tr('Couldn\'t load pull request #%@: %@', [g[1], translate(g[2])])),
    _rule(r'Give the pull request a title\.', (g) => tr('Give the pull request a title.')),
    _rule(r'Write a comment first\.', (g) => tr('Write a comment first.')),
    _rule(r'Push (.+) first: it has no upstream branch\.', (g) => tr('Push %@ first: it has no upstream branch.', [g[1]])),
    _rule(r'Opened the pull request', (g) => tr('Opened the pull request')),
    _rule(r'Merged pull request #(\d+)', (g) => tr('Merged pull request #%@', [g[1]])),
    _rule(r'Closed pull request #(\d+)', (g) => tr('Closed pull request #%@', [g[1]])),
    _rule(r'Review sent on #(\d+)', (g) => tr('Review sent on #%@', [g[1]])),
    _rule(r'Comment added on #(\d+)', (g) => tr('Comment added on #%@', [g[1]])),
    _rule(r'Couldn\x27t merge #(\d+): (.*)', (g) => tr('Couldn\'t merge #%@: %@', [g[1], translate(g[2])])),
    _rule(r'Couldn\x27t close #(\d+): (.*)', (g) => tr('Couldn\'t close #%@: %@', [g[1], translate(g[2])])),
    _rule(r'Couldn\x27t send the review: (.*)', (g) => tr('Couldn\'t send the review: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t add the comment: (.*)', (g) => tr('Couldn\'t add the comment: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t open the pull request: (.*)', (g) => tr('Couldn\'t open the pull request: %@', [translate(g[1])])),
    _rule(r'Fetch first: (.+) isn\x27t here yet\.', (g) => tr('Fetch first: %@ isn\'t here yet.', [g[1]])),
    _rule(r'This repository\x27s remote is on no connected account\.',
        (g) => tr('This repository\'s remote is on no connected account.')),
    _rule(r'the token was not accepted', (g) => tr('the token was not accepted')),
    _rule(r'the server returned (.*)', (g) => tr('the server returned %@', [g[1]])),
    _rule(r'unexpected answer from the server: (.*)', (g) => tr('unexpected answer from the server: %@', [g[1]])),
    // Actions
    _rule(r'Couldn\x27t load the workflows: (.*)', (g) => tr('Couldn\'t load the workflows: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t load the runs: (.*)', (g) => tr('Couldn\'t load the runs: %@', [translate(g[1])])),
    _rule(r'Couldn\x27t load run (\d+): (.*)', (g) => tr('Couldn\'t load run %@: %@', [g[1], translate(g[2])])),
    _rule(r'(.+) can\x27t be run by hand\.', (g) => tr('%@ can\'t be run by hand.', [g[1]])),
    _rule(r'Fill in (.+) first\.', (g) => tr('Fill in %@ first.', [g[1]])),
    _rule(r'Choose a branch or tag to run the workflow on\.', (g) => tr('Choose a branch or tag to run the workflow on.')),
    _rule(r'Started (.+?) on (.+)', (g) => tr('Started %@ on %@', [g[1], g[2]])),
    _rule(r'Couldn\x27t start (.+?): (.*)', (g) => tr('Couldn\'t start %@: %@', [g[1], translate(g[2])])),
    _rule(r'Re-running (.+)', (g) => tr('Re-running %@', [g[1]])),
    _rule(r'Couldn\x27t re-run (.+?): (.*)', (g) => tr('Couldn\'t re-run %@: %@', [g[1], translate(g[2])])),
    _rule(r'Cancelling (.+)', (g) => tr('Cancelling %@', [g[1]])),
    _rule(r'Couldn\x27t cancel (.+?): (.*)', (g) => tr('Couldn\'t cancel %@: %@', [g[1], translate(g[2])])),
    _rule(r'Enter both a Gitea server URL and a token\.', (g) => tr('Enter both a Gitea server URL and a token.')),
    _rule(r'This Azure DevOps account has no organization URL\.',
        (g) => tr('This Azure DevOps account has no organization URL.')),
    _rule(r'Enter both an Azure DevOps organization and a token\.',
        (g) => tr('Enter both an Azure DevOps organization and a token.')),
    // Operation in progress (overview / sidebar: git/summary.rs operation_label)
    _rule(r'Merge in progress', (g) => tr('Merge in progress')),
    _rule(r'Rebase in progress', (g) => tr('Rebase in progress')),
    _rule(r'Revert in progress', (g) => tr('Revert in progress')),
    _rule(r'Cherry-pick in progress', (g) => tr('Cherry-pick in progress')),
    _rule(r'Bisect in progress', (g) => tr('Bisect in progress')),
    _rule(r'Apply in progress', (g) => tr('Apply in progress')),
    // Busy line (and the watcher-failure notice)
    _rule(r'Live refresh unavailable \((.*)\) — polling instead', (g) => tr('Live refresh unavailable (%@) — polling instead', [g[1]])),
    _rule(r'Scanning (.+)…', (g) => tr('Scanning %@…', [g[1]])),
    _rule(r'Checking out commit…', (g) => tr('Checking out commit…')),
    _rule(r'Checking out (.+)…', (g) => tr('Checking out %@…', [g[1]])),
    _rule(r'Switching to (.+)…', (g) => tr('Switching to %@…', [g[1]])),
    _rule(r'Stashing & switching to (.+)…', (g) => tr('Stashing & switching to %@…', [g[1]])),
    _rule(r'Stashing & checking out…', (g) => tr('Stashing & checking out…')),
    _rule(r'Stashing…', (g) => tr('Stashing…')),
    _rule(r'Creating worktree…', (g) => tr('Creating worktree…')),
    _rule(r'Popping stash…', (g) => tr('Popping stash…')),
    _rule(r'Applying stash…', (g) => tr('Applying stash…')),
    _rule(r'Cherry-picking…', (g) => tr('Cherry-picking…')),
    _rule(r'Continuing the rebase…', (g) => tr('Continuing the rebase…')),
    _rule(r'Continuing the cherry-pick…', (g) => tr('Continuing the cherry-pick…')),
    _rule(r'Reverting…', (g) => tr('Reverting…')),
    _rule(r'Merging (.+)…', (g) => tr('Merging %@…', [g[1]])),
    _rule(r'Committing…', (g) => tr('Committing…')),
    _rule(r'Amending…', (g) => tr('Amending…')),
    _rule(r'Opening cloned repository…', (g) => tr('Opening cloned repository…')),
    // Transfers (label, then detail)
    _rule(r'Fetching', (g) => tr('Fetching')),
    _rule(r'Pulling', (g) => tr('Pulling')),
    _rule(r'Syncing', (g) => tr('Syncing')),
    _rule(r'Pushing', (g) => tr('Pushing')),
    _rule(r'Force pushing', (g) => tr('Force pushing')),
    _rule(r'Pushing tag', (g) => tr('Pushing tag')),
    _rule(r'Cloning', (g) => tr('Cloning')),
    _rule(r'Starting…', (g) => tr('Starting…')),
    _rule(r'Authenticating…', (g) => tr('Authenticating…')),
    _rule(r'Waiting for credentials…', (g) => tr('Waiting for credentials…')),
    _rule(r'(\d+)/(\d+) objects · (\d+) indexed · (\d+) KiB', (g) => tr('%@/%@ objects · %@ indexed · %@ KiB', [g[1], g[2], g[3], g[4]])),
    _rule(r'(\d+)/(\d+) objects · (\d+) KiB', (g) => tr('%@/%@ objects · %@ KiB', [g[1], g[2], g[3]])),
    // Git-layer errors
    _rule(r'needs a merge', (g) => tr('needs a merge')),
    _rule(r'\x27(.+)\x27 has diverged from its upstream — check it out to merge', (g) => tr('\'%@\' has diverged from its upstream — check it out to merge', [g[1]])),
    _rule(r'\x27(.+)\x27 already exists', (g) => tr('\'%@\' already exists', [g[1]])),
    _rule(r'\x27(.+)\x27 has no upstream', (g) => tr('\'%@\' has no upstream', [g[1]])),
    _rule(r'\x27(.+)\x27 isn\x27t UTF-8 text', (g) => tr('\'%@\' isn\'t UTF-8 text', [g[1]])),
    _rule(r'\x27(.+)\x27 isn\x27t a regular file', (g) => tr('\'%@\' isn\'t a regular file', [g[1]])),
    _rule(r'\x27(.+)\x27 looks binary — it can\x27t be edited as text', (g) => tr('\'%@\' looks binary — it can\'t be edited as text', [g[1]])),
    _rule(r'refusing to edit \x27(.+)\x27: not inside the repository', (g) => tr('refusing to edit \'%@\': not inside the repository', [g[1]])),
    _rule(r'Push rejected: (.*)', (g) => tr('Push rejected: %@', [g[1]])),
    _rule(r'HEAD has no commit yet', (g) => tr('HEAD has no commit yet')),
    _rule(r'HEAD is detached; cannot pull', (g) => tr('HEAD is detached; cannot pull')),
    _rule(r'HEAD is detached; specify a branch', (g) => tr('HEAD is detached; specify a branch')),
    _rule(r'another operation \(merge, rebase, …\) is in progress', (g) => tr('another operation (merge, rebase, …) is in progress')),
    _rule(r'bare repositories have no working tree', (g) => tr('bare repositories have no working tree')),
    _rule(r'branch name is empty', (g) => tr('branch name is empty')),
    _rule(r'branch \x27(.+)\x27 is already checked out in \x27(.+)\x27', (g) => tr('branch \'%@\' is already checked out in \'%@\'', [g[1], g[2]])),
    _rule(r'can\x27t remove the worktree that is open', (g) => tr('can\'t remove the worktree that is open')),
    _rule(r'worktree \x27(.+)\x27 has uncommitted changes', (g) => tr('worktree \'%@\' has uncommitted changes', [g[1]])),
    _rule(r'commit message is empty', (g) => tr('commit message is empty')),
    _rule(r'commit or stash your changes before merging', (g) => tr('commit or stash your changes before merging')),
    _rule(r'commit or stash your changes before rebasing', (g) => tr('commit or stash your changes before rebasing')),
    _rule(r'cherry-picking (\S+) conflicts with HEAD — commit or stash your changes to resolve it', (g) => tr('cherry-picking %@ conflicts with HEAD — commit or stash your changes to resolve it', [g[1]])),
    _rule(r'reverting (\S+) conflicts with later changes — commit or stash your changes to resolve it', (g) => tr('reverting %@ conflicts with later changes — commit or stash your changes to resolve it', [g[1]])),
    _rule(r'the stash would overwrite your local changes — commit or stash them first', (g) => tr('the stash would overwrite your local changes — commit or stash them first')),
    _rule(r'the stash conflicts with the current commit — commit or stash your changes to resolve it', (g) => tr('the stash conflicts with the current commit — commit or stash your changes to resolve it')),
    _rule(r'commit something before merging', (g) => tr('commit something before merging')),
    _rule(r'commit something before stashing', (g) => tr('commit something before stashing')),
    _rule(r'invalid branch name', (g) => tr('invalid branch name')),
    _rule(r'no local changes to stash', (g) => tr('no local changes to stash')),
    _rule(r'no rebase in progress', (g) => tr('no rebase in progress')),
    _rule(r'nothing to abort', (g) => tr('nothing to abort')),
    _rule(r'nothing to conclude', (g) => tr('nothing to conclude')),
    _rule(r'pick one side for the whole file', (g) => tr('pick one side for the whole file')),
    _rule(r'resolve every conflict before committing the merge', (g) => tr('resolve every conflict before committing the merge')),
    _rule(r'resolve every conflict before committing the cherry-pick', (g) => tr('resolve every conflict before committing the cherry-pick')),
    _rule(r'resolve every conflict before committing the revert', (g) => tr('resolve every conflict before committing the revert')),
    _rule(r'resolve every conflict before continuing the rebase', (g) => tr('resolve every conflict before continuing the rebase')),
    _rule(r'the resolved cherry-pick changes nothing — abort it instead', (g) => tr('the resolved cherry-pick changes nothing — abort it instead')),
    _rule(r'the resolved revert changes nothing — abort it instead', (g) => tr('the resolved revert changes nothing — abort it instead')),
    _rule(r'this rebase was started outside Squirken — continue it with git', (g) => tr('this rebase was started outside Squirken — continue it with git')),
    _rule(r'rebase aborted, but restoring your local changes hit a conflict — they\x27re saved in a stash', (g) => tr('rebase aborted, but restoring your local changes hit a conflict — they\'re saved in a stash')),
    _rule(r'select at least one file to stash', (g) => tr('select at least one file to stash')),
    _rule(r'tag name is empty', (g) => tr('tag name is empty')),
    _rule(r'target is not a commit', (g) => tr('target is not a commit')),
    _rule(r'that conflict is already resolved — refresh', (g) => tr('that conflict is already resolved — refresh')),
    _rule(r'the branch has no commits', (g) => tr('the branch has no commits')),
    _rule(r'the stash list changed — refresh and try again', (g) => tr('the stash list changed — refresh and try again')),
    _rule(r'there is no commit to amend yet', (g) => tr('there is no commit to amend yet')),
    _rule(r'upstream has no target', (g) => tr('upstream has no target')),
    // GitError::Git / GitError::Io: the raw libgit2 / OS text stays as is.
    _rule(r'git error: (.*)', (g) => tr('git error: %@', [translate(g[1])])),
    _rule(r'git worker panicked: (.*)', (g) => tr('git worker panicked: %@', [translate(g[1])])),
    _rule(r'io error: (.*)', (g) => tr('io error: %@', [translate(g[1])])),
    // A bulk failure: "<repo>: <error>" (several joined by " · ").
    _rule(r'([^:·]+): (.+)', (g) => '${g[1]}: ${translate(g[2])}'),
  ];
}

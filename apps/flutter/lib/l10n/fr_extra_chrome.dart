// French for UI strings — toolbar, diff header, modals & Settings. Same key rules as
// fr_strings.dart: the English text, format specifiers included.
const Map<String, String> frExtraChrome = {
  'Command palette  Ctrl+K': 'Palette de commandes  Ctrl+K',
  'Esc': 'Échap',
  'Previous file': 'Fichier précédent',
  'Next file': 'Fichier suivant',
  // Find in the graph (Ctrl / ⌘ F) and the keyboard-only palette entries.
  'Find a commit: message, author or SHA': 'Rechercher un commit : message, auteur ou SHA',
  'Find a commit…': 'Rechercher un commit…',
  'No match': 'Aucun résultat',
  'Previous match': 'Résultat précédent',
  'Next match': 'Résultat suivant',
  'Write a commit message': 'Écrire un message de commit',
  '%lld / %lld': '%lld / %lld',
  // Settings: what each section is for.
  'General': 'Général',
  'How Squirken behaves.': 'Le comportement de Squirken.',
  'The name and email your commits are signed with.': 'Le nom et l’e-mail qui signent vos commits.',
  'How Squirken looks.': 'L’apparence de Squirken.',
  'Hosting accounts to browse and clone repositories.': 'Les comptes d’hébergement pour parcourir et cloner des dépôts.',
  // Settings › General
  'Deep folder scan': 'Recherche approfondie',
  'Look for repositories at any depth when scanning a folder, not just 3 levels down. Slower on large folders.':
      'Chercher des dépôts à toute profondeur lors de la recherche dans un dossier, pas seulement sur 3 niveaux. Plus lent sur les gros dossiers.',
  'Remotes': 'Dépôts distants',
  'Prune on fetch': 'Nettoyer au fetch',
  'Remove remote branches that were deleted on the remote when fetching or pulling.':
      'Supprimer les branches distantes effacées sur le dépôt distant lors d’un fetch ou d’un pull.',
  // Settings › Appearance
  'Commit graph': 'Graphe des commits',
  'Files': 'Fichiers',
  'Show changed files as a tree': 'Afficher les fichiers modifiés en arborescence',
  'Folders instead of a flat list, in the inspector.': 'Des dossiers plutôt qu’une liste à plat, dans l’inspecteur.',
  // Settings › Integrations
  'Personal access token': 'Jeton d’accès personnel',
  'Search or run an action': 'Rechercher ou lancer une action',
  'Close (Esc)': 'Fermer (Échap)',
  'Dismiss': 'Fermer',
  // Diff: the hunk as patch text; a conflict's sides.
  'Copy hunk': 'Copier le bloc',
  'ours · %@': 'nôtre · %@',
  'theirs · %@': 'leur · %@',
  'base': 'base',
  '(nothing)': '(rien)',
  // Interactive rebase: the actions per commit, and what the plan gives.
  'Pick': 'Garder',
  'Reword': 'Reformuler',
  'Squash': 'Squash',
  'Fixup': 'Fixup',
  'Rewrite 1 commit of “%@” on top of %@. Commits apply top to bottom; squash and fixup meld into the commit above.':
      'Réécrire 1 commit de « %1\$@ » au-dessus de %2\$@. Les commits s’appliquent de haut en bas ; squash et fixup fusionnent dans le commit au-dessus.',
  '1 commit → %lld on top of %@': '1 commit → %1\$lld au-dessus de %2\$@',
  '%lld commits → %lld on top of %@': '%1\$lld commits → %2\$lld au-dessus de %3\$@',
  // Relative dates (Fmt.relative).
  'in the future': 'dans le futur',
  '%lld sec. ago': 'il y a %lld s',
  '%lld min. ago': 'il y a %lld min',
  '%lld hr. ago': 'il y a %lld h',
  '1 day ago': 'il y a 1 jour',
  '%lld days ago': 'il y a %lld jours',
  '%lld wk. ago': 'il y a %lld sem.',
  '%lld mo. ago': 'il y a %lld mois',
  '1 yr. ago': 'il y a 1 an',
  '%lld yr. ago': 'il y a %lld ans',
  // Sizes (Fmt.bytes).
  '1 byte': '1 octet',
  '%lld bytes': '%lld octets',
  '%@ KB': '%@ Ko',
  '%@ MB': '%@ Mo',
  '%@ GB': '%@ Go',
};

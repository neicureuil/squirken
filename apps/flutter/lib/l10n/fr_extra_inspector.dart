// French for UI strings — inspector, composer & graph rows. Same key rules as
// fr_strings.dart: the English text, format specifiers included.
const Map<String, String> frExtraInspector = {
  // Commit tab
  'Show more': 'Afficher plus',
  // Changes tab & composer
  'Staged': 'Indexés',
  'Unstaged': 'Non indexés',
  'Nothing staged yet': "Rien d'indexé pour l'instant",
  'Everything is staged': 'Tout est indexé',
  // A section header's fold toggle (screen readers).
  'Hide': 'Masquer',
  'Show': 'Afficher',
  'Commit 1 file to %@': 'Commiter 1 fichier sur %@',
  'Commit %lld files to %@': 'Commiter %lld fichiers sur %@',
  'Commit 1 file': 'Commiter 1 fichier',
  'Commit %lld files': 'Commiter %lld fichiers',
  // Graph WIP row
  '1 file': '1 fichier',
  '1 staged': '1 indexé',
  '%lld staged': '%lld indexés',
  // Graph header: which optional columns show (also in Settings › Appearance).
  'Graph columns': 'Colonnes du graphe',
  // File lists: flat or as a folder tree.
  'List view': 'Vue en liste',
  'Tree view': 'Vue en arborescence',
  // Several picked files (⌘-click / ⇧-click), acted on together.
  'Stage %lld files': 'Indexer %lld fichiers',
  'Unstage %lld files': 'Désindexer %lld fichiers',
  'Discard changes in %lld files…': 'Abandonner les modifications de %lld fichiers…',
  "Your uncommitted changes to %lld files will be lost. This can't be undone.":
      "Vos modifications non commitées de %lld fichiers seront perdues. C'est irréversible.",
  // A commit made by someone else than its author: "Committer Ada, 2 days ago".
  'Committer %@, %@': 'Commité par %1\$@, %2\$@',
};

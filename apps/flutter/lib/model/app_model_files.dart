part of 'app_model.dart';

/// The file browser: the files of a commit or of the working tree, and the open one by pages.
mixin _FileBrowser on _ModelBase {
  /// The file browser's files as a folder tree (pulled when `filesRev` moves).
  List<TreeNode<String>> browserTree = const [];

  /// The file open in the file browser (pulled when `fileRev` moves); its lines come by pages (`browsedLine`).
  FfiFileView? browsedFile;

  static const _filePageSize = 500;
  final Map<int, List<FfiFileLine>> _filePages = {};
  final Set<int> _filePagesLoading = {};

  /// Bumped when a page of the open file's lines lands.
  int filePagesRev = 0;

  final _filesLoad = Latest();
  final _fileLoad = Latest();

  /// Whether the core was asked to show the file browser (asked once per switch).
  bool _filesShown = false;

  /// Browse the files of `source`: the core switches to the file browser once asked.
  void browseFiles(FfiTreeSource source) {
    _filesShown = true;
    send(FfiCommand.browseFiles(source: source));
  }

  void openBrowsedFile(String path) => send(FfiCommand.openFile(path: path));

  /// Left the file browser: the core stops following it.
  void _syncFilesShown() {
    if (view == FfiView.files || !_filesShown) return;
    _filesShown = false;
    core.send(command: const FfiCommand.browseFiles());
  }

  Future<void> _loadFiles() => _load(_filesLoad, core.filesList, (List<String> paths) {
        browserTree = buildFileTree(paths, (p) => p);
      });

  Future<void> _loadOpenFile() => _load(_fileLoad, () async {
        final file = await core.openFile();
        // The first page comes with the file: no blank lines flash.
        final first = file?.content is FfiFileContent_Text ? await core.fileLines(start: 0, count: _filePageSize) : null;
        return (file, first);
      }, ((FfiFileView?, List<FfiFileLine>?) loaded) {
        _filePages
          ..clear()
          ..addAll({0: ?loaded.$2});
        _filePagesLoading.clear();
        browsedFile = loaded.$1;
        filePagesRev++;
      });

  /// Line `i` of the open file, or null while its page loads (`loadBrowsedLines`).
  FfiFileLine? browsedLine(int i) {
    final lines = _filePages[i ~/ _filePageSize];
    if (lines == null) return null;
    final at = i % _filePageSize;
    return at < lines.length ? lines[at] : null;
  }

  /// Load the pages of the open file's lines `first` to `last` that aren't held yet.
  void loadBrowsedLines(int first, int last) {
    for (var page = first ~/ _filePageSize; page <= last ~/ _filePageSize; page++) {
      if (!_filePages.containsKey(page)) _loadFilePage(page);
    }
  }

  Future<void> _loadFilePage(int page) async {
    if (!_filePagesLoading.add(page)) return;
    final current = _fileLoad.current;
    final lines = await core.fileLines(start: page * _filePageSize, count: _filePageSize);
    if (_disposed || !current()) return;
    _filePagesLoading.remove(page);
    _filePages[page] = lines;
    filePagesRev++;
    notifyListeners();
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io' show FileSystemException, ProcessException;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../ai/ai_settings.dart';
import '../ai/chat_list_screen.dart';
import '../ai/speech.dart';
import '../help/help.dart';
import '../capture/audio_info.dart';
import '../capture/capture_screen.dart';
import '../capture/new_node.dart' show newOrgId;
import '../capture/note_places.dart';
import 'note_places_section.dart';
import '../capture/opened_file.dart';
import '../capture/share_inbox.dart';
import '../capture/text_files.dart';
import '../capture/voice_memo.dart';
import '../capture/voice_memo_screen.dart';
import '../edit/append_screen.dart';
import '../edit/edit_proposal.dart';
import '../edit/edit_screen.dart';
import '../edit/node_picker.dart';
import '../edit/note_editor.dart';
import '../edit/unsaved_text.dart';
import '../graph/graph_index.dart';
import '../graph/notes_parts.dart';
import '../graph/roam_db.dart' show TextHit;
import '../graph/roam_graph.dart';
import '../graph_view/graph_screen.dart';
import '../graph_view/node_memory.dart';
import '../node_view/node_screen.dart';
import '../node_view/note_images.dart';
import '../platform/desktop.dart';
import '../platform/text_drop.dart';
import '../platform/voice_work.dart';
import '../settings/keys.dart';
import '../settings/view_settings.dart';
import 'folder_access.dart';
import 'folder_report.dart';
import 'more_parts.dart';
import 'org_files.dart';

/// Builds the graph view, for [FolderScreen.graphScreen].
typedef GraphScreenBuilder = Widget Function(
  ValueListenable<RoamGraph> graph,
  NoteReader readNote,
  NoteOpener openElsewhere,
  NoteWriter writer,
  NoteFiles files,
  FolderControls folder,
);

/// Lets the user choose the org folder (#3) and keeps the graph's database
/// up to date with it (#4, #5). Once the folder is indexed, it shows the
/// graph view (#6) at once (#196); what the scan found is in the sheet
/// "Folder and index" of the graph. This page itself shows only the states
/// without a graph: no folder, access lost, no roam/ folder, a failed scan.
class FolderScreen extends StatefulWidget {
  const FolderScreen({
    super.key,
    required this.folderAccess,
    required this.version,
    this.graphIndex = const SqliteGraphIndex(),
    this.graphScreen = defaultGraphScreen,
    this.shareInbox = const PlatformShareInbox(),
    this.nodeMemory = const FileNodeMemory(),
    this.editHistory = const FileEditHistory(),
    this.startProcess = startDetached,
    this.pickTextFiles = pickTextFilesOnDesktop,
    this.speechPost = postBytesWithDartIo,
    this.voiceWork,
  });

  /// How a voice memo is sent to the speech provider (#221); tests replace
  /// it.
  final AudioPost speechPost;

  /// The service and notifications that keep a transcription going in the
  /// background (#221); by default those of the platform.
  final VoiceWork? voiceWork;

  /// "Open files…" on the desktop (#220): the paths the user chose; tests
  /// replace it.
  final Future<List<String>> Function() pickTextFiles;

  final FolderAccess folderAccess;

  /// Starts Emacs on the desktop (#116); tests replace it.
  final ProcessStarter startProcess;

  /// Where old versions of edited notes are kept (#35).
  final EditHistory editHistory;
  final String version;
  final GraphIndex graphIndex;

  /// Builds the graph view; tests replace it. The graph it gets follows
  /// the index, also while the graph view is open; [NoteReader] reads the
  /// notes of the chosen folder, and [NoteOpener] opens them in another app;
  /// [NoteFiles] reads the folder's other files, for images (#46).
  final GraphScreenBuilder graphScreen;

  /// Text shared with the app, which becomes a new node (#15).
  final ShareInbox shareInbox;

  /// The node viewed last, which a shared node may link to.
  final NodeMemory nodeMemory;

  static Widget defaultGraphScreen(
    ValueListenable<RoamGraph> graph,
    NoteReader readNote,
    NoteOpener openElsewhere,
    NoteWriter writer,
    NoteFiles files,
    FolderControls folder,
  ) =>
      GraphScreen(
        graph: graph,
        readNote: readNote,
        files: files,
        openElsewhere: openElsewhere,
        writer: writer,
        folder: folder,
      );

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

enum _Status { loading, noFolder, accessLost, noRoam, indexed, failed }

/// What the screen shows after reading a folder: the graph, and the files
/// that could not be read.
typedef _Result = ({
  RoamGraph? graph,
  List<String> unreadable,
  List<String> conflicts,
});

const _noResult = (graph: null, unreadable: <String>[], conflicts: <String>[]);

/// How often the indexed folder is checked for files changed from outside
/// while the app is in the foreground (#133).
const changeCheckInterval = Duration(seconds: 30);

class _FolderScreenState extends State<FolderScreen>
    with WidgetsBindingObserver {
  _Status _status = _Status.loading;
  ChosenFolder? _folder;
  _Result _result = _noResult;
  String _error = '';

  /// The last state that was not [_Status.loading]. While a scan runs over
  /// an open graph, the graph stays on show (#196).
  _Status _settled = _Status.loading;

  /// Tells the open sheet "Folder and index" that something changed.
  final _revision = ValueNotifier<int>(0);

  /// The number of problems of the last scan, for the graph's warning icon.
  final _problems = ValueNotifier<int>(0);

  /// True while the sheet "Folder and index" is open.
  bool _sheetOpen = false;

  /// True once the sheet has been asked to close, because the folder is no
  /// longer indexed.
  bool _sheetClosing = false;

  /// Whether the open sheet still has to scroll to its first problem list
  /// (#199), and the key of that list.
  bool _scrollToProblems = false;
  final _problemsKey = GlobalKey();

  /// Counts operations; only the latest one may change what is shown, so a
  /// slow, older scan cannot replace a newer result.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.shareInbox.listen(_takeShare);
    TextDrop.add(_takeDrop);
    _start();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
      _startChecking();
    }
  }

  /// The setting "Notes folder on the computer with Emacs" that the latest
  /// scan used (#303), for the first folder and the further ones (#334), as
  /// [_rootsKey] gives it; null before the first scan reads it.
  String? _roamDirectorySetting;

  /// The settings that decide the database roots, as one value to compare:
  /// the Emacs folder of the first notes folder and of each further one.
  static String _rootsKey(ViewSettings settings) => jsonEncode([
        settings.emacsRoamDirectory,
        [
          for (final entry in settings.emacsRoamDirectories.entries)
            [entry.key, entry.value],
        ]..sort((a, b) => a[0].compareTo(b[0])),
      ]);

  /// The further notes folders of the latest scan (#334) that were read,
  /// and those whose notes are not in the graph, with the reason.
  List<ChosenFolder> _moreFolders = const [];
  List<UnreadFolder> _unreadFolders = const [];

  /// The further folders of the latest scan that were read, with their
  /// files, directories and part (#334).
  List<PartFiles> _further = const [];

  /// The parts of the latest scan (#334).
  List<NotesPart> _parts = const [];

  /// The URIs of the folders of [_parts], in the same order.
  List<String> _partUris = const [];

  /// The roots of the folders the index holds, by URI: a folder that
  /// cannot be listed keeps its root, so the index stays (#334). The one
  /// source for the scan and for the check for changes.
  static Map<String, String> _markedRoots(IndexedFolder? indexed) =>
      indexed == null ? const {} : markedRoots(indexed.folder, indexed.root);

  /// The further folder whose write access an edit lacked, for "Choose
  /// it again"; null for the first folder.
  String? _refusedFolder;

  /// The folder access for further folders, if this platform has one.
  MoreFolders? get _moreAccess => switch (widget.folderAccess) {
        final MoreFolders access => access,
        _ => null,
      };

  /// The further folders saved, each listed. A folder that is no longer
  /// readable, or whose listing fails (on the desktop a subfolder that
  /// cannot be read), has no entries; the others are still read.
  Future<List<ListedFolder>> _listMoreFolders() async {
    final saved = await _moreAccess?.savedMoreFolders() ?? const [];
    return [for (final folder in saved) await _listFolder(folder)];
  }

  Future<ListedFolder> _listFolder(ChosenFolder folder) async {
    if (!folder.hasAccess) return (folder: folder, entries: null, error: null);
    try {
      return (
        folder: folder,
        entries: await widget.folderAccess.listFiles(folder),
        error: null,
      );
    } on PlatformException {
      return (folder: folder, entries: null, error: null);
    } on FileSystemException catch (e) {
      return (
        folder: folder,
        entries: null,
        error: 'it could not be listed: ${e.message}'
            '${e.path == null ? '' : ' (${e.path})'}',
      );
    }
  }

  /// The folders of the graph (#334) for the first folder [folder], listed
  /// as [entries] with its notes at [prefix], and the further folders
  /// [more], under [settings].
  FolderPlan _planFor(
    ChosenFolder folder,
    List<FolderFile> entries,
    String prefix,
    ViewSettings settings,
    List<ListedFolder> more,
    Map<String, String> previousRoots,
  ) {
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    PartRoot rootOf(ChosenFolder f, String roam, String setting) => (
          root: databaseRoot(
            setting: setting,
            folderUri: f.uri,
            folderName: f.name,
            roamPrefix: roam,
            desktop: isDesktop,
            windows: windows,
          ),
          set: cleanRoot(setting) != null,
        );
    return planFolders(
      first: folder,
      firstRoot: rootOf(folder, prefix, settings.emacsRoamDirectory),
      reserved: reservedPrefixes([
        for (final entry in entries)
          if (entry.path.startsWith(prefix))
            entry.path.substring(prefix.length),
      ]),
      more: more,
      rootOf: (f, roam) =>
          rootOf(f, roam, settings.emacsRootOf(f.uri, first: false)),
      previousRoots: previousRoots,
    );
  }

  /// The further folder that the note at [path] is from, if it was read.
  PartFiles? _partFilesOf(String path) {
    for (final part in _further) {
      if (path.startsWith(part.part.prefix)) return part;
    }
    return null;
  }

  /// When the setting changes, the folder is indexed again: the index then
  /// holds another root, so it is rebuilt with every path below the new
  /// one (decision 160).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final setting = _rootsKey(ViewSettingsScope.of(context));
    final used = _roamDirectorySetting;
    if (used != null && setting != used) {
      _roamDirectorySetting = setting;
      // Not during the build that reported the change.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rescan();
      });
    }
  }

  /// Checks the folder for changed files every [changeCheckInterval] while
  /// the app is in the foreground; null in the background.
  Timer? _changeTimer;

  /// True while a check lists the folder.
  bool _checking = false;

  void _startChecking() {
    _changeTimer ??=
        Timer.periodic(changeCheckInterval, (_) => _checkForChanges());
  }

  void _stopChecking() {
    _changeTimer?.cancel();
    _changeTimer = null;
  }

  /// Files that Syncthing brings, changed in Emacs, while the app stays
  /// open (#133): lists the folder and compares the modification times
  /// with the last scan, as [_checkSavedFolder] does on resume. Only when
  /// something changed is the folder indexed again, which reads only the
  /// changed files. No check while a scan runs, or while an editor has
  /// text not saved yet: its note must not change under it.
  Future<void> _checkForChanges() async {
    final folder = _folder;
    if (folder == null ||
        _checking ||
        _status != _Status.indexed ||
        UnsavedText.any) {
      return;
    }
    _checking = true;
    try {
      final generation = _generation;
      final entries = await widget.folderAccess.listFiles(folder);
      if (!mounted ||
          generation != _generation ||
          _status != _Status.indexed ||
          UnsavedText.any) {
        return;
      }
      final files = selectRoamFiles(folder.name, entries);
      final prefix = roamPrefix(folder.name, entries);
      // The further folders (#334), listed the same way: another set of
      // folders or parts, or a change in one of them, is a change.
      final more = await _listMoreFolders();
      // The roots of folders not read come from the index, as for a scan.
      final indexed = await widget.graphIndex.indexedFolder();
      if (!mounted ||
          generation != _generation ||
          _status != _Status.indexed ||
          UnsavedText.any) {
        return;
      }
      final plan = files == null || prefix == null
          ? null
          : _planFor(folder, entries, prefix, ViewSettingsScope.read(context),
              more, _markedRoots(indexed));
      final changed = files == null ||
          prefix == null ||
          plan == null ||
          !listEquals(plan.parts, _parts) ||
          !_sameSet([for (final f in plan.further) f.folder.uri],
              [for (final f in _moreFolders) f.uri]) ||
          !_sameSet([for (final f in plan.unread) f.folder.uri],
              [for (final f in _unreadFolders) f.folder.uri]) ||
          _changedSinceScan({
            for (final file in files)
              file.path.substring(prefix.length): file.modified,
            for (final f in plan.further)
              for (final file in f.files.values) file.path: file.modified,
          }) ||
          !_sameSet([
            ...conflictCopies(entries),
            for (final f in plan.further) ...f.conflicts,
          ], _result.conflicts);
      if (changed) await _rescan();
    } on PlatformException {
      // Not now; the next check or "Scan again" tries again.
    } on FileSystemException {
      // The same on the desktop, where a folder is read with dart:io.
    } finally {
      _checking = false;
    }
  }

  /// Whether [listing], modification times by path relative to roam/,
  /// differs from the last scan's: a file added, gone or changed.
  bool _changedSinceScan(Map<String, int> listing) =>
      listing.length != _roamFiles.length ||
      listing.entries.any((e) => _roamFiles[e.key]?.modified != e.value);

  /// The graph the index gave last, also when its scan was replaced by a
  /// newer one before it could be shown.
  RoamGraph? _lastUpdate;

  /// Whether the files of the folder (not only the notes: images are among
  /// them) are the files of the last scan, with the same size and time.
  bool _sameFolderFiles(List<FolderFile> entries) {
    final files = [
      for (final entry in entries)
        if (!entry.isDirectory) entry,
    ];
    return files.length == _folderFiles.length &&
        files.every((file) {
          final scanned = _folderFiles[file.path];
          return scanned != null &&
              scanned.modified == file.modified &&
              scanned.size == file.size;
        });
  }

  static bool _sameSet(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  /// The latest graph, for an open graph view; null before the first.
  ValueNotifier<RoamGraph>? _graph;

  /// The files of the latest graph, by path relative to roam/.
  Map<String, FolderFile> _roamFiles = {};

  /// Every file of the chosen folder at the latest scan, by path relative
  /// to it, for images in notes (#46).
  Map<String, FolderFile> _folderFiles = {};

  /// The path of roam/ in the chosen folder at the latest scan: `roam/`,
  /// or empty when the chosen folder is roam/ itself.
  String _roamPrefix = '';

  /// The number of scans that found roam/, for images whose folder gives
  /// no modification time (#46).
  int _scans = 0;

  late final NoteFiles _files = _FolderNoteFiles(this);

  /// The URI of roam/ itself, where new notes go (#11).
  String? _roamDir;

  /// The conflict copies of the last scan; null before the first scan of a
  /// folder.
  Set<String>? _conflictsSeen;

  /// The folder [_conflictsSeen] belongs to.
  String? _conflictsFolder;

  late final _writer = NoteWriter(
    create: _createNote,
    createFile: _createRoamFile,
    allowWriting: _allowWriting,
    places: _notePlaces,
    editor: NoteEditor(
      store: _FolderNoteStore(this),
      history: widget.editHistory,
    ),
  );

  /// Notes to read at the next scan whatever their modification time: the
  /// ones an edit just replaced.
  final _mustRead = <String>{};

  /// The URIs of the chosen folder's directories at the latest scan, by
  /// path relative to it; the folder itself is "".
  Map<String, String> _dirs = {};

  /// True while a share is being turned into a node.
  bool _sharing = false;

  /// Opens the capture for text shared with the app (#15), once the folder
  /// is indexed; until then, shares wait. Shares that came during a
  /// capture are taken one after another when it closes.
  Future<void> _takeShare() async {
    if (_sharing) return;
    _sharing = true;
    try {
      // The next share, as long as one came meanwhile.
      while (mounted && await _captureShare()) {}
    } on PlatformException {
      // No share to take; nothing to show.
    } on MissingPluginException {
      // Not on Android, as in tests without a share inbox.
    } finally {
      _sharing = false;
    }
  }

  /// Shares from the desktop itself (#220): drops onto the window, "New
  /// note from clipboard" and "Open files…". They are taken before those
  /// of [FolderScreen.shareInbox], in the same queue.
  final _localShares = <Share>[];

  /// Brings [share] in as if another app had shared it (#220).
  void _bringIn(Share share) {
    _localShares.add(share);
    _takeShare();
  }

  /// A drop onto the window that no chat took (#220).
  bool _takeDrop(Share share) {
    _bringIn(share);
    return true;
  }

  /// "New note from clipboard" and its keys on the desktop (#220).
  Future<void> _newFromClipboard() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      _tell('The clipboard has no text.');
      return;
    }
    _bringIn(SharedText(text));
  }

  /// "Open files…" on the desktop (#220).
  Future<void> _openFiles() async {
    final paths = await widget.pickTextFiles();
    if (paths.isEmpty || !mounted) return;
    _bringIn(await readLocalFiles(paths));
  }

  void _tell(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  /// Takes one share and lets the user capture it; false if there was none
  /// to take, or the folder is not indexed yet.
  Future<bool> _captureShare() async {
    final notifier = _graph;
    if (_status != _Status.indexed || notifier == null) return false;
    final share = _localShares.isNotEmpty
        ? _localShares.removeAt(0)
        : await widget.shareInbox.take();
    if (share == null || !mounted) return false;
    switch (share) {
      case SharedText(:final text):
        await _captureText(notifier, text, proposeNode(share));
      case SharedFiles(:final files, opened: true):
        // "Open with" (#243): an Org file is shown, a recording becomes a
        // voice memo.
        for (final file in files) {
          if (!mounted) return true;
          switch (openedKind(file.name, file.mimeType)) {
            case OpenedKind.audio:
              await _captureVoice(notifier, file);
            case OpenedKind.org:
              await _openOrgFile(notifier, file);
            case OpenedKind.other:
              _tell('Roam Graph opens .org files and recordings; '
                  '${fileBaseName(file.name)} is neither.');
          }
        }
      case SharedFiles(:final files):
        // Voice memos (#221) first, one after the other; then the text
        // files (#220).
        final audio = [
          for (final f in files)
            if (isAudioFile(f.name, f.mimeType)) f,
        ];
        for (final file in audio) {
          if (!mounted) return true;
          await _captureVoice(notifier, file);
        }
        final others = [
          for (final f in files)
            if (!isAudioFile(f.name, f.mimeType)) f,
        ];
        if (others.isNotEmpty && mounted) {
          await _captureFiles(notifier, readTextFiles(others));
        }
    }
    return true;
  }

  /// An Org file opened with the app (#243): the note it is, when it is a
  /// note of the notes folder; otherwise a read-only view of the file, with
  /// "Add to my notes". Nothing is written to the opened file.
  Future<void> _openOrgFile(
      ValueNotifier<RoamGraph> notifier, IncomingFile file) async {
    final read = readTextFiles([file]);
    if (read.files.isEmpty) {
      _tell(read.notes.isEmpty
          ? 'Could not read ${fileBaseName(file.name)}.'
          : read.notes.join('\n'));
      return;
    }
    final text = read.files.single;
    // Compared as the notes folder is read (_readNote: UTF-8, malformed
    // bytes replaced), so a note that is not UTF-8 still matches itself.
    final compared = switch (file.bytes) {
      final bytes? => utf8.decode(bytes, allowMalformed: true),
      null => text.text,
    };
    var route = await routeOpenedOrg(notifier.value, compared, _readNote);
    if (route case OutsideNotes(unknownIds: true)) {
      // Perhaps a note that came after the last scan: scan, then look again.
      await _rescan();
      if (!mounted) return;
      route = await routeOpenedOrg(
          (_graph ?? notifier).value, compared, _readNote);
    }
    if (!mounted) return;
    switch (route) {
      case InNotes(:final id):
        widget.nodeMemory.remember(id);
        _openNode(_graph ?? notifier, id);
      case OutsideNotes():
        _viewOutside(_graph ?? notifier, text);
    }
  }

  /// Shows [file], an Org file from outside the notes folder, read-only in
  /// the node view; "Add to my notes" goes through the capture screen.
  void _viewOutside(ValueNotifier<RoamGraph> notifier, TextFile file) {
    final data = viewedFile(file.name, file.text);
    final id = data.nodes.firstWhere((n) => n.level == 0).id;
    // Not awaited: the share queue goes on, so another file opened with the
    // app shows on top of this one.
    unawaited(NodeScreen.open(
      context,
      graph: ValueNotifier(RoamGraph.fromFiles([data])),
      id: id,
      readNote: (path) async => path == data.path ? file.text : null,
      nodeMemory: const NoNodeMemory(),
      // As the help pages: no search, AI or edits on a file from elsewhere.
      help: true,
      addToNotes: (pageContext) {
        Navigator.pop(pageContext);
        if (mounted) unawaited(_captureFile(notifier, file));
      },
      openOutside: (_, id) {
        if (notifier.value.nodes.containsKey(id)) {
          widget.nodeMemory.remember(id);
          _openNode(notifier, id);
        } else {
          _tell('There is no node with the ID $id in your notes.');
        }
      },
    ));
  }

  /// A voice memo (#221): checks the key and the limits, asks once where
  /// the audio goes, transcribes it (with the progress screen), and opens
  /// the capture screen with the text.
  Future<void> _captureVoice(
      ValueNotifier<RoamGraph> notifier, IncomingFile file) async {
    try {
      await _transcribeAndCapture(notifier, file);
    } finally {
      // The app's copy of the audio goes on every way out.
      await discardCopy(file);
    }
  }

  Future<void> _transcribeAndCapture(
      ValueNotifier<RoamGraph> notifier, IncomingFile file) async {
    final keys = AiSettingsScope.keysOf(context);
    final settings = await AiSettingsScope.current(context);
    if (!mounted) return;
    final config = keys == null ? null : await speechConfig(settings, keys);
    if (!mounted) return;
    if (config == null || config.apiKey.isEmpty) {
      await _voiceProblem(
          noSpeechKey(config?.provider ?? speechProviderById('')));
      return;
    }
    final loaded = await loadRecording(file);
    // Read into memory: the app's copy is not needed any more.
    await discardCopy(file);
    if (!mounted) return;
    final audio = loaded.audio;
    final problem = loaded.problem ?? refuseRecording(audio!, config.provider);
    if (problem != null) {
      await _voiceProblem(problem);
      return;
    }
    final recording = audio!;
    if (!settings.speechConsent.contains(config.provider.id)) {
      final agreed = await _askToSend(recording, config.provider);
      if (!agreed || !mounted) return;
      try {
        await AiSettingsScope.change(context,
            settings.copyWith(speechConsent: [
              ...settings.speechConsent,
              config.provider.id,
            ]));
      } on Exception {
        // Not saved: the question comes again next time.
      }
      if (!mounted) return;
    }
    final transcript = await Navigator.push<Transcript>(
      context,
      MaterialPageRoute(
        builder: (_) => VoiceMemoScreen(
          config: config,
          audio: recording,
          post: widget.speechPost,
          work: widget.voiceWork ?? platformVoiceWork(),
        ),
      ),
    );
    if (transcript == null || !mounted) return;
    final body = voiceMemoBody(
      fileName: recording.name,
      length: recording.length,
      config: config,
      text: transcript.text,
    );
    final dot = recording.name.lastIndexOf('.');
    await _captureText(
      notifier,
      body,
      (title: voiceMemoTitle(loaded.time), body: body),
      name: recording.name,
      recording: KeptRecording(
        extension: dot > 0 ? recording.name.substring(dot + 1) : 'audio',
        bytes: recording.bytes,
      ),
    );
  }

  /// The question before the first recording goes to [provider]: where it
  /// goes, and that the provider gets it.
  Future<bool> _askToSend(SpeechAudio audio, SpeechProvider provider) async {
    final length = audio.length;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('voice-consent'),
        title: Text('Send the recording to ${provider.name}?'),
        content: Text(
            '${audio.name} (${[
              if (length != null) formatLength(length),
              formatSize(audio.bytes.length),
            ].join(', ')}) goes whole to ${provider.name} to be turned into '
            'text. ${provider.where} The provider gets the recording itself, '
            'not only the text. This question is not asked again for '
            '${provider.name}; a recording is sent only when you share it with '
            'the app or open it with the app. Nothing is saved before you '
            'save the note.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('voice-consent-send'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    return agreed == true;
  }

  /// A voice memo that cannot be transcribed, and why.
  Future<void> _voiceProblem(String message) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('voice-problem'),
          title: const Text('Voice memo'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );

  /// Text files shared or brought in (#220): one file as shared text with
  /// the file name as the proposed title; for several files, the user
  /// chooses one note per file or one note.
  Future<void> _captureFiles(
      ValueNotifier<RoamGraph> notifier, TextFiles read) async {
    final notes = read.notes;
    final files = read.files;
    if (files.isEmpty) {
      _tell(notes.isEmpty ? 'No files.' : notes.join('\n'));
      return;
    }
    if (files.length == 1) {
      await _captureFile(notifier, files.single,
          notice: notes.isEmpty ? null : notes.join('\n'));
      return;
    }
    final choice = await showDialog<_SeveralFiles>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${files.length} text files'),
        content: Text([
          ...notes,
          'Make one note per file, or one note with a heading for each '
              'file?',
        ].join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _SeveralFiles.oneNote),
            child: const Text('One note'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _SeveralFiles.perFile),
            child: const Text('One note per file'),
          ),
        ],
      ),
    );
    switch (choice) {
      case null:
        return;
      case _SeveralFiles.perFile:
        // One after the other: the next opens when a capture closes.
        for (final (i, file) in files.indexed) {
          if (!mounted) return;
          await _captureFile(notifier, file,
              notice: 'File ${i + 1} of ${files.length}: ${file.name}');
        }
      case _SeveralFiles.oneNote:
        final text = joinFiles(files);
        await _captureText(notifier, text, (
          title: [for (final file in files) file.baseName].join(', '),
          body: text,
        ));
    }
  }

  Future<void> _captureFile(ValueNotifier<RoamGraph> notifier, TextFile file,
      {String? notice}) {
    final proposal = proposeFromFile(file);
    return _captureText(
      notifier,
      file.text,
      (title: proposal.title, body: proposal.body),
      tags: proposal.tags,
      name: file.name,
      orgFile: file.isOrg ? file : null,
      notice: notice,
    );
  }

  /// Opens the capture screen for shared [text], or a choice of its
  /// "Other uses of the text" menu: an existing node (#39), a chat, or,
  /// for [orgFile], an import as it is (#220).
  Future<void> _captureText(
    ValueNotifier<RoamGraph> notifier,
    String text,
    ({String title, String body}) proposal, {
    List<String> tags = const [],
    String? name,
    TextFile? orgFile,
    String? notice,
    KeptRecording? recording,
  }) async {
    final last = notifier.value.nodes[await widget.nodeMemory.lastNode()];
    if (!mounted) return;
    // Set when the share goes elsewhere; the next share waits until that
    // is done.
    Future<void>? instead;
    final id = await CaptureScreen.open(
      context,
      _writer,
      graph: notifier.value,
      initialTitle: proposal.title,
      initialBody: proposal.body,
      initialTags: tags,
      // Offered, not on: a shared text is often about something else.
      linkTo: last == null ? null : (id: last.id, title: last.displayTitle),
      linkByDefault: false,
      notice: notice,
      recording: recording,
      uses: {
        ShareUse.append,
        ShareUse.replace,
        ShareUse.askAi,
        ShareUse.addToChat,
        if (orgFile != null) ShareUse.importAsIs,
      },
      useForExisting: (use) => instead = switch (use) {
        ShareUse.append ||
        ShareUse.replace =>
          _shareIntoNode(use, text, last),
        ShareUse.askAi || ShareUse.addToChat => _shareIntoChat(
            sharedTextMessage(text, name: name),
            newChat: use == ShareUse.askAi),
        ShareUse.importAsIs => _importAsIs(orgFile!),
      },
    );
    if (instead case final instead?) {
      await instead;
      return;
    }
    if (id != null && mounted) _openNode(notifier, id);
  }

  void _openNode(ValueNotifier<RoamGraph> notifier, String id) =>
      NodeScreen.open(
        context,
        graph: notifier,
        id: id,
        readNote: _readNote,
        files: _files,
        nodeMemory: widget.nodeMemory,
        openElsewhere: _openElsewhere,
        writer: _writer,
      );

  /// "Ask AI" (a new chat) or "Add to a chat…" (a chat the user chooses)
  /// for shared text (#220): [message] goes into the message field, and
  /// nothing is sent until the user sends it.
  Future<void> _shareIntoChat(String message, {required bool newChat}) async {
    final notifier = _graph;
    if (notifier == null || !mounted) return;
    await ChatListScreen.open(
      context,
      graph: notifier,
      readNote: _readNote,
      openNewChat: newChat,
      initialInput: message,
      writer: _writer,
      searchText: _files.searchText,
      openNode: (_, id) {
        widget.nodeMemory.remember(id);
        _openNode(notifier, id);
      },
    );
  }

  /// "Import as a note as it is" for an Org file (#220): the file goes
  /// into roam/ under its own name, unchanged, with a new ID at the top if
  /// it has none, as a new node gets. An existing file is never replaced.
  Future<void> _importAsIs(TextFile file) async {
    final (:id, :text) = importText(file.text, newOrgId());
    final result = await _writer.create(file.name, text);
    if (!mounted) return;
    switch (result) {
      case Created():
        final notifier = _graph;
        if (notifier != null) _openNode(notifier, id);
        _tell('Imported ${file.name}.');
      case FileExists():
        _tell('Not imported: roam/${file.name} exists already. Rename the '
            'file, or use "New node".');
      case NoWriteAccess():
        _tell('Not imported: the app may not write to this folder. Choose '
            'it again in "Folder and index" to allow writing.');
      case WrittenNotIndexed(:final message):
        _tell('Imported ${file.name}, but it is not indexed: $message');
      case CreateFailed(:final message):
        _tell('Not imported: $message');
    }
  }

  /// Shared text added to, or replacing the text of, a node the user
  /// chooses (#39); the node viewed last is proposed. Replacing goes
  /// through the editor and its diff, so nothing is saved unseen.
  Future<void> _shareIntoNode(ShareUse use, String text, RoamNode? last) async {
    final graph = _graph?.value;
    if (graph == null || !mounted) return;
    final node = await NodePicker.pick(context, graph,
        proposed: last,
        title: use == ShareUse.append
            ? 'Add the shared text to'
            : 'Replace the text of');
    if (node == null || !mounted) return;
    final message = use == ShareUse.append
        ? await AppendScreen.open(context, _writer, node, initialText: text)
        : await EditScreen.open(context, _writer, node,
            initialBody: bodyFor(text, node));
    if (message != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// The places for new notes (#330), as set on this device.
  List<NotePlace> _notePlaces() =>
      mounted ? ViewSettingsScope.read(context).notePlaces : const [];

  /// Writes a new note at the app path [path] (#11; in a place's folder,
  /// #330) and indexes the folder.
  Future<CreateResult> _createNote(String path, String text) async {
    final result =
        await _createAt(path, Uint8List.fromList(utf8.encode(text)));
    if (result is! Created) return result;
    // The file is written; if indexing failed, it must not be written
    // again, but it cannot be opened yet either.
    if (!(_result.graph?.files.contains(result.path) ?? false)) {
      return WrittenNotIndexed(result.path,
          _status == _Status.failed ? _error : 'it was not found');
    }
    return result;
  }

  /// Writes [bytes] as the new file [path], an app path (#112), making its
  /// folders first, then indexes the folder, so the node view finds the
  /// file. Never replaces a file.
  Future<CreateResult> _createRoamFile(String path, Uint8List bytes) =>
      _createAt(path, bytes);

  /// Writes [bytes] as the new file at the app path [path], in the first
  /// folder's notes or, with a further folder's prefix, in that folder's
  /// (#330), making the missing folders on the way; then indexes. Never
  /// replaces a file, and never writes outside the notes.
  Future<CreateResult> _createAt(String path, Uint8List bytes) async {
    final folder = _folder;
    if (folder == null || _roamDir == null) {
      return const CreateFailed('No folder is indexed.');
    }
    // The folder the path is in (#334), with its write access and its
    // directories by app path.
    final part = _partFilesOf(path);
    // A place in a further folder that is not read now (unreadable, or
    // taken out) must not become a directory `@name` in the first folder;
    // the first folder's own `@...` directories stay writable (#342 review).
    // Only a directory: a file named `@draft.org` is a note (round 2).
    final top = path.split('/').first;
    if (part == null &&
        path.contains('/') &&
        top.startsWith('@') &&
        !_dirs.containsKey('$_roamPrefix$top')) {
      return CreateFailed('The notes folder of $top is not read now. Add '
          'it again in "Folder and index", or choose another place.');
    }
    if (!(part?.folder ?? folder).canWrite) {
      _refusedFolder = part?.folder.uri;
      return const NoWriteAccess();
    }
    final prefix = part?.part.prefix ?? '';
    final clean = normalizePath(path.substring(prefix.length));
    if (clean.isEmpty ||
        clean == '..' ||
        clean.startsWith('../') ||
        clean.startsWith('/')) {
      return CreateFailed('$path is not inside roam/.');
    }
    final names = clean.split('/');
    final name = names.removeLast();
    // The folders, from the notes' own folder down, made where missing.
    // The first folder's directories are keyed by their path in it, a
    // further folder's by app path.
    final dirs = part?.dirs ?? _dirs;
    var key = part == null ? _roamPrefix : prefix;
    if (key.endsWith('/')) key = key.substring(0, key.length - 1);
    var dir = part == null ? _dirs[key] ?? _roamDir! : dirs[key];
    if (dir == null) return const CreateFailed('Its folder was not found.');
    try {
      for (final next in names) {
        key = key.isEmpty ? next : '$key/$next';
        dir = dirs[key] ??=
            await widget.folderAccess.createDirectory(dir!, next);
      }
      await widget.folderAccess.createFile(dir!, name, bytes);
    } on PlatformException catch (e) {
      return switch (e.code) {
        'exists' => const FileExists(),
        'not_a_dir' => CreateFailed('${e.message ?? e.code}.'),
        _ => CreateFailed(e.message ?? e.code),
      };
    }
    await _rescan();
    return Created('$prefix$clean');
  }

  /// Opens the note at [path], relative to roam/, in an app chosen in
  /// Android's app chooser (#218); on the desktop in Emacs, at [line]
  /// (#116).
  Future<OpenResult> _openElsewhere(String path, {int line = 1}) async {
    final file = _roamFiles[path];
    if (file == null) return OpenResult.noFile;
    if (isDesktop) {
      final command = ViewSettingsScope.of(context).emacsCommand;
      try {
        await widget.startProcess(command, emacsArguments(file.uri, line));
        return OpenResult.opened;
      } on ProcessException {
        return OpenResult.noApp;
      }
    }
    try {
      return await widget.folderAccess.openElsewhere(file)
          ? OpenResult.opened
          : OpenResult.noApp;
    } on PlatformException {
      return OpenResult.noFile;
    }
  }

  /// Reads the note at [path], relative to roam/, for the node view.
  Future<String?> _readNote(String path) async {
    final file = _roamFiles[path];
    if (file == null) return null;
    try {
      final bytes = await widget.folderAccess.readFiles([file]);
      final content = bytes.firstOrNull;
      return content == null ? null : utf8.decode(content, allowMalformed: true);
    } on PlatformException {
      return null;
    }
  }

  @override
  void dispose() {
    TextDrop.remove(_takeDrop);
    WidgetsBinding.instance.removeObserver(this);
    _stopChecking();
    _graph?.dispose();
    _revision.dispose();
    _problems.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _startChecking();
        _checkSavedFolder();
      case AppLifecycleState.paused ||
            AppLifecycleState.hidden ||
            AppLifecycleState.detached:
        _stopChecking();
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// When the app comes back, the saved folder may have changed: a folder
  /// chosen while Android recreated the app, or a permission revoked in the
  /// system settings. Syncthing may also have brought new files, or the
  /// roam/ folder itself, and a failed scan may work now. So index again;
  /// unchanged files are not read again.
  Future<void> _checkSavedFolder() async {
    if (_status == _Status.loading) return;
    try {
      final saved = await widget.folderAccess.savedFolder();
      if (saved == null || !mounted || _status == _Status.loading) return;
      final current = _folder;
      if (current == null ||
          saved.uri != current.uri ||
          saved.hasAccess != current.hasAccess ||
          _status == _Status.indexed ||
          _status == _Status.noRoam ||
          _status == _Status.failed) {
        await _guard((generation) => _index(generation, saved));
      }
    } on PlatformException {
      // Keep what is shown; the next action reports the error.
    }
  }

  /// On start: index the folder chosen earlier, if there is one.
  Future<void> _start() => _guard((generation) async {
        final folder = await widget.folderAccess.savedFolder();
        if (folder == null) {
          _show(generation, _Status.noFolder, null, _noResult);
        } else {
          await _index(generation, folder);
        }
      });

  /// Opens the folder picker. If the user cancels, nothing changes.
  Future<void> _choose() {
    // While a scan runs, the state to come back to is the settled one.
    final previous = (
      _status == _Status.loading ? _settled : _status,
      _folder,
      _result,
    );
    return _guard((generation) async {
      final ChosenFolder? folder;
      try {
        folder = await widget.folderAccess.pickFolder();
      } on PlatformException catch (e) {
        // A folder inside a further folder, or containing one (#334).
        if (e.code != 'overlaps') rethrow;
        _show(generation, previous.$1, previous.$2, previous.$3);
        if (mounted) _tell(e.message ?? e.code);
        return;
      }
      if (folder == null) {
        _show(generation, previous.$1, previous.$2, previous.$3);
      } else {
        await _index(generation, folder);
      }
    });
  }

  Future<void> _rescan() async {
    final folder = _folder;
    if (folder != null) {
      await _guard((generation) => _index(generation, folder));
    }
  }

  /// Reads every file again and replaces the whole index. The old index
  /// stays until the new one is complete.
  Future<void> _rebuild() async {
    final folder = _folder;
    if (folder != null) {
      await _guard(
          (generation) => _index(generation, folder, rebuild: true));
    }
  }

  Future<void> _index(
    int generation,
    ChosenFolder folder, {
    bool rebuild = false,
  }) async {
    if (!mounted) return;
    // The settings as loaded, not the defaults of the first frame, so a
    // set root does not first index below the default one.
    final settings = ViewSettingsScope.current(context);
    // Remember the folder first, so "Try again" works if listing fails.
    if (generation == _generation) {
      // roam/ of another folder must not receive a capture (#11).
      if (_folder?.uri != folder.uri) _roamDir = null;
      _folder = folder;
    }
    if (!folder.hasAccess) {
      _show(generation, _Status.accessLost, folder, _noResult);
      return;
    }
    final entries = await widget.folderAccess.listFiles(folder);
    final files = selectRoamFiles(folder.name, entries);
    if (files == null) {
      // No graph, but conflict copies can be anywhere in the folder.
      _show(generation, _Status.noRoam, folder, (
        graph: null,
        unreadable: const [],
        conflicts: conflictCopies(entries),
      ));
      return;
    }
    // Paths in the graph are relative to roam/, as in org-roam.
    final prefix = roamPrefix(folder.name, entries)!;
    // The database stores them below this root, as org-roam does (#303).
    final viewSettings = await settings;
    final setting = _rootsKey(viewSettings);
    if (generation == _generation) _roamDirectorySetting = setting;
    // The further notes folders (#334) are parts of the same graph, each
    // with a root of its own. A folder that cannot be listed stays a part,
    // with the root the index has for it, so its absence does not rebuild
    // the index of the others.
    final more = await _listMoreFolders();
    final index = widget.graphIndex;
    final indexed = await index.indexedFolder();
    final plan = _planFor(
      folder,
      entries,
      prefix,
      viewSettings,
      more,
      _markedRoots(indexed),
    );
    // What the index stores: one root for one folder, as before; else all
    // the parts. Its folder is the URIs of all folders.
    final root = plan.root;
    final folderKey = plan.key;
    // No further folder's path meets one of the first folder: a prefix is
    // never the first part of one of its paths (reservedPrefixes).
    final byPath = {
      for (final file in files) file.path.substring(prefix.length): file,
      for (final f in plan.further) ...f.files,
    };
    final listing = {
      for (final MapEntry(key: path, value: file) in byPath.entries)
        path: file.modified,
    };
    // Read only what is new or changed since the last time, unless the
    // index is rebuilt or holds another folder's files.
    final replace = rebuild || indexed != (folder: folderKey, root: root);
    // Notes saved by an edit (#35), even if their folder reports the same
    // modification time as before. They stay in [_mustRead] until an
    // update has stored them, so a failed or superseded scan keeps them.
    final forced = {..._mustRead};
    final toRead = replace
        ? listing.keys.toList()
        : {
            ...await index.filesToRead(listing, root: root),
            ...forced.where(listing.containsKey),
          }.toList();
    final bytes = await widget.folderAccess
        .readFiles([for (final path in toRead) byPath[path]!]);
    final contents = {
      for (var i = 0; i < toRead.length; i++)
        toRead[i]: i < bytes.length ? bytes[i] : null,
    };
    // A newer operation has started and reads the files again; an older
    // scan must not store its contents after the newer one. The index runs
    // its calls in order, so checking here, before the call, is enough.
    if (generation != _generation || !mounted) return;
    // The setting "Notes folder on the computer with Emacs" changed while
    // this scan listed or read the files (#303): store nothing below the
    // old root, but scan again; the new scan reads the new value. Before
    // the first scan stored the setting it used, the screen ignored the
    // change; after that, it has already started a scan for it.
    final latest = _rootsKey(ViewSettingsScope.read(context));
    if (latest != setting) {
      if (_roamDirectorySetting == latest) return;
      _roamDirectorySetting = latest;
      return _rescan();
    }
    // Nothing new, gone or changed since the last scan, and nothing to
    // read again: the graph on show is still right. A new graph object
    // would make every open view read its note and draw it again (#254),
    // for example on every return to the app.
    final shown = _result.graph;
    final RoamGraph graph;
    if (!replace &&
        shown != null &&
        _settled == _Status.indexed &&
        _result.unreadable.isEmpty &&
        forced.isEmpty &&
        toRead.isEmpty &&
        // The graph on show is the latest the index gave: an older scan
        // that was replaced may have stored a newer one meanwhile.
        identical(shown, _lastUpdate) &&
        !_changedSinceScan(listing) &&
        _sameFolderFiles(entries)) {
      graph = shown;
    } else {
      graph = await index.update(listing, contents,
          folder: folderKey, root: root, replace: replace);
      _lastUpdate = graph;
    }
    _mustRead.removeAll(forced);
    final unreadable = [
      for (final MapEntry(key: path, value: content) in contents.entries)
        if (content == null) path,
    ];
    if (generation == _generation) {
      _roamFiles = byPath;
      _folderFiles = {
        for (final entry in entries)
          if (!entry.isDirectory) entry.path: entry,
      };
      _roamPrefix = prefix;
      _dirs = {
        '': folder.uri,
        for (final entry in entries)
          if (entry.isDirectory) entry.path: entry.uri,
      };
      _further = plan.further;
      _parts = plan.parts;
      _partUris = plan.uris;
      _moreFolders = [for (final f in plan.further) f.folder];
      _unreadFolders = plan.unread;
      _scans++;
      // roam/ itself: the folder, or its roam/ subfolder.
      _roamDir = prefix.isEmpty
          ? folder.uri
          : entries
              .firstWhere((e) => e.isDirectory && '${e.path}/' == prefix,
                  orElse: () => FolderFile(path: '', uri: folder.uri))
              .uri;
    }
    _show(generation, _Status.indexed, folder,
        (
          graph: graph,
          unreadable: unreadable,
          conflicts: [
            ...conflictCopies(entries),
            for (final f in plan.further) ...f.conflicts,
          ],
        ));
  }

  /// Opens the folder picker to add a further notes folder to the graph
  /// (#334), then indexes. If the user cancels, nothing changes; a folder
  /// inside one of the graph's folders, or containing one, is refused with
  /// a message. Not while an editor has text not saved yet, as for the
  /// check for changes: the parts of the graph would change under it.
  Future<void> _addFolder() {
    final access = _moreAccess;
    final folder = _folder;
    if (access == null || folder == null || _unsavedText()) {
      return Future.value();
    }
    final previous = (
      _status == _Status.loading ? _settled : _status,
      _folder,
      _result,
    );
    return _guard((generation) async {
      final ChosenFolder? added;
      try {
        added = await access.addFolder();
      } on PlatformException catch (e) {
        if (e.code != 'overlaps') rethrow;
        _show(generation, previous.$1, previous.$2, previous.$3);
        if (mounted) _tell(e.message ?? e.code);
        return;
      }
      if (added == null) {
        _show(generation, previous.$1, previous.$2, previous.$3);
      } else {
        await _index(generation, folder);
      }
    });
  }

  /// Takes the further notes folder with the URI [uri] out of the graph
  /// (#334); its notes leave the index at the next scan, its files stay.
  /// Its "Notes folder on the computer with Emacs" is forgotten, so adding
  /// it again starts without it. Not while an editor has text not saved
  /// yet.
  Future<void> _removeFolder(String uri) {
    final access = _moreAccess;
    final folder = _folder;
    if (access == null || folder == null || _unsavedText()) {
      return Future.value();
    }
    // Its places for new notes go with it (#342 review): a folder added
    // later could get the same prefix.
    // Read or not: a folder not read now keeps its prefix (round 2).
    final index = _partUris.indexOf(uri);
    final prefix = index > 0 ? _parts[index].prefix : null;
    return _guard((generation) async {
      await access.removeFolder(uri);
      if (mounted) await forgetRoamDirectoryOfFolder(context, uri);
      if (mounted && prefix != null) {
        final places = ViewSettingsScope.read(context).notePlaces;
        if (places.any((p) => p.fileOf('x').startsWith(prefix))) {
          await ViewSettingsScope.change(
            context,
            (s) => s.copyWith(notePlaces: [
              for (final p in s.notePlaces)
                if (!p.fileOf('x').startsWith(prefix)) p,
            ]),
          );
        }
      }
      await _index(generation, folder);
    });
  }

  /// Whether an editor has text not saved yet; if so, says so.
  bool _unsavedText() {
    if (!UnsavedText.any) return false;
    _tell('A note has changes not saved yet. Save or close it first.');
    return true;
  }

  /// "Choose the folder again" after an edit was refused for lack of
  /// write access: the folder of that note, the first one or a further
  /// one (#334). For a further folder it renews that folder's access
  /// (#335), not an add; the editor whose save was refused has text not
  /// saved, which must not block it.
  Future<void> _allowWriting() {
    final refused = _refusedFolder;
    _refusedFolder = null;
    return refused == null ? _choose() : _regrantFolder(refused);
  }

  /// Opens the picker to choose the further folder [uri] again, then
  /// indexes, so its notes have the new access.
  Future<void> _regrantFolder(String uri) {
    final access = _moreAccess;
    final folder = _folder;
    if (access == null || folder == null) return Future.value();
    final previous = (
      _status == _Status.loading ? _settled : _status,
      _folder,
      _result,
    );
    return _guard((generation) async {
      final ChosenFolder? chosen;
      try {
        chosen = await access.regrantFolder(uri);
      } on PlatformException catch (e) {
        if (e.code != 'other_folder') rethrow;
        // Still refused: the next "Choose it again" asks for it again.
        _refusedFolder = uri;
        _show(generation, previous.$1, previous.$2, previous.$3);
        if (mounted) _tell(e.message ?? e.code);
        return;
      }
      if (chosen == null) {
        // Cancelled: the same.
        _refusedFolder = uri;
        _show(generation, previous.$1, previous.$2, previous.$3);
        return;
      }
      // Only the folder asked for. Android may give it in another
      // spelling of its URI, which then replaces the saved one: the folder
      // asked for is then no longer saved under [uri].
      if (chosen.uri != uri &&
          (await access.savedMoreFolders()).any((f) => f.uri == uri)) {
        _refusedFolder = uri;
        _show(generation, previous.$1, previous.$2, previous.$3);
        final name = _moreFolders
                .where((f) => f.uri == uri)
                .firstOrNull
                ?.name ??
            'the folder of the note';
        if (mounted) _tell('Choose $name again to allow writing to it.');
        return;
      }
      await _index(generation, folder);
    });
  }

  /// Runs [work] with the spinner showing, and shows its error if it fails.
  /// [work] gets the operation's generation: once a newer operation has
  /// started, an older one can no longer change what is shown.
  Future<void> _guard(Future<void> Function(int generation) work) async {
    final generation = ++_generation;
    if (_status != _Status.loading) {
      setState(() => _status = _Status.loading);
      _revision.value++;
    }
    try {
      await work(generation);
    } on PlatformException catch (e) {
      _fail(generation, e.message ?? e.code);
    } catch (e) {
      _fail(generation, '$e');
    }
  }

  void _show(
    int generation,
    _Status status,
    ChosenFolder? folder,
    _Result result,
  ) {
    if (!mounted || generation != _generation) return;
    final graph = result.graph;
    _problems.value = status == _Status.indexed && graph != null
        ? problemCount(graph, result.unreadable, result.conflicts)
        : 0;
    setState(() {
      _status = status;
      if (status != _Status.loading) _settled = status;
      _folder = folder;
      _result = result;
    });
    _revision.value++;
    // Conflict copies that appear later, for example on resume, are
    // reported wherever the user is, also over the graph (#13): those not
    // seen by the last scan of the folder, also when another one was
    // resolved meanwhile. Those found by the first scan of a folder are
    // shown by the warning icon of the graph (#196).
    final scanned = status == _Status.indexed || status == _Status.noRoam;
    final seen = _conflictsFolder == folder?.uri ? _conflictsSeen : null;
    final fresh = seen == null
        ? const <String>[]
        : [
            for (final path in result.conflicts)
              if (!seen.contains(path)) path,
          ];
    if (scanned && fresh.isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(fresh.length == 1
            ? 'Syncthing made a new conflict copy in the folder. '
                'Resolve it in Emacs; "Folder and index" lists it.'
            : 'Syncthing made ${fresh.length} new conflict copies in the '
                'folder. Resolve them in Emacs; "Folder and index" lists '
                'them.'),
      ));
    }
    if (scanned) {
      _conflictsSeen = result.conflicts.toSet();
      _conflictsFolder = folder?.uri;
    }
    // A share that waited for the index (#15).
    if (status == _Status.indexed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _takeShare());
    }
    // An open graph view shows the new graph. Other results, such as a
    // failed scan, leave it as it is.
    if (graph != null) {
      if (_graph case final notifier?) {
        notifier.value = graph;
      } else {
        _graph = ValueNotifier(graph);
      }
    }
  }

  void _fail(int generation, String message) {
    if (!mounted || generation != _generation) return;
    setState(() {
      _status = _Status.failed;
      _settled = _Status.failed;
      _error = message;
    });
    _revision.value++;
  }

  /// The controls the graph gets for "Folder and index" (#196).
  late final _controls = FolderControls(
    problems: _problems,
    open: _showFolderSheet,
    openAtProblems: () => _showFolderSheet(atProblems: true),
    newFromClipboard: _newFromClipboard,
    openFiles: _openFiles,
  );

  @override
  Widget build(BuildContext context) {
    // The graph is the home screen once the folder is indexed, and stays
    // while a scan runs over it (#196).
    final notifier = _graph;
    if (notifier != null &&
        (_status == _Status.indexed ||
            (_status == _Status.loading && _settled == _Status.indexed))) {
      final graph = widget.graphScreen(
          notifier, _readNote, _openElsewhere, _writer, _files, _controls);
      if (!isDesktop) return graph;
      final paste = ViewSettingsScope.of(context).keys.of(
          KeyAction.newFromClipboard);
      return CallbackShortcuts(
        bindings: {if (paste != null) paste.activator: _newFromClipboard},
        child: Focus(autofocus: true, child: graph),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Roam Graph'),
        actions: [
          IconButton(
            tooltip: 'Help',
            icon: const Icon(Icons.help_outline),
            onPressed: () => openHelp(context),
          ),
          IconButton(
            tooltip: 'AI settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () =>
                AiSettingsScreen.open(context, graph: _graph?.value),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _body(context),
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Version ${widget.version}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }

  /// Opens the sheet "Folder and index" (#196): what the scan found, and
  /// "Scan again", "Rebuild index" and "Change folder". It follows the
  /// scan, so it shows progress while one runs.
  ///
  /// With [atProblems] (the warning icon, #199) the sheet is tall and
  /// scrolled to the first problem list; otherwise it opens at the top.
  Future<void> _showFolderSheet({bool atProblems = false}) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    _sheetClosing = false;
    _scrollToProblems = atProblems;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: atProblems ? 0.95 : 0.7,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          builder: (context, controller) => ListenableBuilder(
            listenable: _revision,
            builder: (context, _) => _sheetContent(sheetContext, controller),
          ),
        ),
      );
    } finally {
      _sheetOpen = false;
      _scrollToProblems = false;
    }
  }

  Widget _sheetContent(BuildContext sheetContext, ScrollController controller) {
    final graph = _result.graph;
    if (_status == _Status.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_status != _Status.indexed || graph == null) {
      // The folder cannot be shown any more, for example after access was
      // lost: the start page shows why.
      if (!_sheetClosing) {
        _sheetClosing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (sheetContext.mounted &&
              ModalRoute.of(sheetContext)?.isCurrent == true) {
            Navigator.of(sheetContext).pop();
          }
        });
      }
      return const SizedBox.shrink();
    }
    if (_scrollToProblems) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _problemsKey.currentContext;
        if (target == null || !target.mounted) return;
        _scrollToProblems = false;
        Scrollable.ensureVisible(target);
      });
    }
    return SingleChildScrollView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            FolderReport(
              graph: graph,
              unreadable: _result.unreadable,
              conflicts: _result.conflicts,
              problemsKey: _problemsKey,
            ),
            Text('Folder: ${_folder?.name}'),
            ..._moreFoldersSection(sheetContext),
            NotePlacesSection(
              directories: placeDirectories(
                roamPrefix: _roamPrefix,
                firstDirs: _dirs.keys,
                furtherDirs: [for (final part in _further) part.dirs.keys],
              ),
            ),
            OutlinedButton(
                onPressed: _rescan, child: const Text('Scan again')),
            TextButton(
              onPressed: _rebuild,
              child: const Text('Rebuild index'),
            ),
            TextButton(
                onPressed: _choose, child: const Text('Change folder')),
            Text(
              'Version ${widget.version}',
              style: Theme.of(sheetContext).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  /// The further notes folders of the graph (#334) in the sheet: each with
  /// the notes folder on the computer with Emacs (#303) and a way to take
  /// it out, and a button to add one. Nothing where the platform has no
  /// further folders.
  List<Widget> _moreFoldersSection(BuildContext sheetContext) {
    if (_moreAccess == null) return const [];
    final settings = ViewSettingsScope.of(sheetContext);
    return [
      for (final f in _moreFolders)
        Column(
          key: ValueKey('more-folder-${f.uri}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Further folder: ${f.name}'),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: () => chooseRoamDirectoryOfFolder(sheetContext, f.uri),
                  child: Text(settings.emacsRoamDirectories[f.uri] == null
                      ? 'Folder with Emacs: not set'
                      : 'Folder with Emacs: ${settings.emacsRoamDirectories[f.uri]}'),
                ),
                TextButton(
                  onPressed: () => _removeFolder(f.uri),
                  child: const Text('Remove'),
                ),
              ],
            ),
          ],
        ),
      for (final (:folder, :reason) in _unreadFolders)
        Wrap(
          key: ValueKey('unread-folder-${folder.uri}'),
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Not read: ${folder.name} ($reason) '),
            TextButton(
              onPressed: () =>
                  chooseRoamDirectoryOfFolder(sheetContext, folder.uri),
              child: Text(settings.emacsRoamDirectories[folder.uri] == null
                  ? 'Folder with Emacs: not set'
                  : 'Folder with Emacs: '
                      '${settings.emacsRoamDirectories[folder.uri]}'),
            ),
            TextButton(
              onPressed: () => _removeFolder(folder.uri),
              child: const Text('Remove'),
            ),
          ],
        ),
      TextButton(
        key: const ValueKey('add-folder'),
        onPressed: _addFolder,
        child: const Text('Add notes folder'),
      ),
    ];
  }

  Widget _body(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final chooseButton = FilledButton(
      onPressed: _choose,
      child: const Text('Choose org folder'),
    );
    switch (_status) {
      case _Status.loading:
        return const CircularProgressIndicator();
      case _Status.noFolder:
        return _column([
          Text('Choose your org folder', style: text.titleLarge),
          const Text(
            'Pick the folder Syncthing keeps in sync: the org folder that '
            'contains roam/, or roam/ itself.',
            textAlign: TextAlign.center,
          ),
          chooseButton,
        ]);
      case _Status.accessLost:
        return _column([
          Text('Access to the folder was lost', style: text.titleLarge),
          Text(
            'Android no longer lets the app read "${_folder?.name}". '
            'Choose the folder again.',
            textAlign: TextAlign.center,
          ),
          chooseButton,
        ]);
      case _Status.noRoam:
        return _column([
          Text('No roam/ folder here', style: text.titleLarge),
          Text(
            '"${_folder?.name}" has no roam/ folder and is not roam/ itself. '
            'Choose the org folder that contains roam/, or roam/ itself.',
            textAlign: TextAlign.center,
          ),
          if (_result.conflicts.isNotEmpty)
            ConflictList(conflicts: _result.conflicts),
          OutlinedButton(onPressed: _rescan, child: const Text('Scan again')),
          chooseButton,
        ]);
      case _Status.indexed:
        // The graph is shown instead; see [build].
        return const SizedBox.shrink();
      case _Status.failed:
        return _column([
          Text('Could not read the folder', style: text.titleLarge),
          Text(_error, textAlign: TextAlign.center),
          if (_folder != null)
            OutlinedButton(onPressed: _rescan, child: const Text('Try again')),
          chooseButton,
        ]);
    }
  }

  Widget _column(List<Widget> children) => Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: children,
      );
}

/// The files of the chosen folder at the latest scan, for images in notes
/// (#46): what [FolderAccess.listFiles] listed, read with
/// [FolderAccess.readFiles] by content URI. A path of a further folder
/// (#334) is looked up in that folder.
class _FolderNoteFiles implements NoteFiles {
  _FolderNoteFiles(this._state);

  final _FolderScreenState _state;

  /// [path], an app path, as a path relative to its folder, and that
  /// folder's files.
  (String, Map<String, FolderFile>) _inFolder(String path) {
    final part = _state._partFilesOf(path);
    return part == null
        ? (normalizePath('${_state._roamPrefix}$path'), _state._folderFiles)
        : (normalizePath(part.inFolder(path)), part.folderFiles);
  }

  @override
  bool reaches(String path) {
    final (inFolder, _) = _inFolder(path);
    return inFolder != '..' && !inFolder.startsWith('../');
  }

  @override
  FolderFile? find(String path) {
    if (!reaches(path)) return null;
    final (inFolder, files) = _inFolder(path);
    return files[inFolder];
  }

  @override
  int version(FolderFile file) =>
      file.modified != 0 ? file.modified : -_state._scans;

  @override
  Future<List<TextHit>> searchText(String query, {int limit = 30}) =>
      _state.widget.graphIndex.searchText(query, limit: limit);

  @override
  Future<Uint8List?> read(FolderFile file) async {
    try {
      return (await _state.widget.folderAccess.readFiles([file])).firstOrNull;
    } on PlatformException {
      return null;
    }
  }
}

/// [NoteStore] on the chosen folder (#35): reads a note's bytes, and
/// replaces the file through `FolderAccess.replaceFile`, which checks the
/// hash just before writing. Then the folder is indexed again, so the
/// graph, the node view and the backlinks show the change.
class _FolderNoteStore implements NoteStore {
  _FolderNoteStore(this._state);

  final _FolderScreenState _state;

  FolderAccess get _access => _state.widget.folderAccess;

  @override
  Future<NoteVersion?> read(String path) async {
    final file = _state._roamFiles[path];
    if (file == null) return null;
    try {
      final bytes = (await _access.readFiles([file])).firstOrNull;
      return bytes == null ? null : NoteVersion.of(bytes);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<SaveResult> replace(String path, NoteVersion base, String text) async {
    final folder = _state._folder;
    final file = _state._roamFiles[path];
    if (folder == null || file == null) return const NoteGone();
    // The note's own folder (#334): its write access, its directories.
    final part = _state._partFilesOf(path);
    if (!_canWrite(folder, part)) return const NoWriteAccessToEdit();
    final slash = file.path.lastIndexOf('/');
    final dir = (part?.dirs ??
        _state._dirs)[slash < 0 ? '' : file.path.substring(0, slash)];
    if (dir == null) return const SaveFailed('Its folder was not found.');
    try {
      await _access.replaceFile(
        dir,
        file.path.substring(slash + 1),
        file.uri,
        expected: base.hash,
        bytes: Uint8List.fromList(utf8.encode(text)),
      );
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'changed':
          return ChangedMeanwhile(await read(path));
        case 'missing':
          return const NoteGone();
        default:
          return SaveFailed(e.message ?? e.code);
      }
    }
    _state._mustRead.add(path);
    await _state._rescan();
    if (_state._status != _Status.indexed) {
      return SavedNotIndexed(path, _state._error);
    }
    return Saved(path);
  }

  @override
  Future<SaveResult> delete(String path, NoteVersion base) async {
    final folder = _state._folder;
    final file = _state._roamFiles[path];
    if (folder == null || file == null) return const NoteGone();
    if (!_canWrite(folder, _state._partFilesOf(path))) {
      return const NoWriteAccessToEdit();
    }
    try {
      await _access.deleteFile(file.uri, expected: base.hash);
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'changed':
          return ChangedMeanwhile(await read(path));
        case 'missing':
          return const NoteGone();
        default:
          return SaveFailed(e.message ?? e.code);
      }
    }
    await _state._rescan();
    if (_state._status != _Status.indexed) {
      return SavedNotIndexed(path, _state._error);
    }
    return Saved(path);
  }

  /// Whether the note's folder, [part]'s or else the first [folder], may
  /// be written; if not, "Choose it again" picks that folder.
  bool _canWrite(ChosenFolder folder, PartFiles? part) {
    final owner = part?.folder ?? folder;
    if (owner.canWrite) return true;
    _state._refusedFolder = part?.folder.uri;
    return false;
  }

  /// The folder's URI and the note's path in it. For the first folder the
  /// path is the app path, as always; for a further one (#334) the path
  /// in that folder, so the key does not depend on the prefix, which can
  /// pass to another folder of the same name when one is removed.
  @override
  String historyKey(String path) {
    final part = _state._partFilesOf(path);
    return part == null
        ? '${_state._folder?.uri ?? ''}\n$path'
        : '${part.folder.uri}\n${part.inFolder(path)}';
  }
}

/// The choice for several text files (#220).
enum _SeveralFiles { perFile, oneNote }

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../edit/note_editor.dart';
import '../edit/agent_changes.dart';
import '../edit/tag_field.dart';
import '../graph/roam_graph.dart';
import 'new_node.dart';
import 'note_places.dart';
import '../edit/unsaved_text.dart';
import '../settings/field_keys.dart';

/// What happened when a note was to be written.
sealed class CreateResult {
  const CreateResult();
}

/// The file was written and indexed; [path] is relative to `roam/`.
class Created extends CreateResult {
  const Created(this.path);

  final String path;
}

/// The file was written, but indexing the folder afterwards failed, so the
/// node cannot be opened yet; it appears with the next scan.
class WrittenNotIndexed extends CreateResult {
  const WrittenNotIndexed(this.path, this.message);

  final String path;
  final String message;
}

/// The app may only read the folder: it was chosen before v2.
class NoWriteAccess extends CreateResult {
  const NoWriteAccess();
}

/// A file of that name exists already; nothing was written.
class FileExists extends CreateResult {
  const FileExists();
}

class CreateFailed extends CreateResult {
  const CreateFailed(this.message);

  final String message;
}

/// Writes new notes into `roam/` (#11) and indexes them.
class NoteWriter {
  const NoteWriter({
    required this.create,
    required this.allowWriting,
    this.editor,
    this.createFile,
    this.changeLog = const FileAgentLog(),
    this.places = noNotePlaces,
  });

  /// Writes [bytes] as the new file [path], an app path (relative to
  /// `roam/`, or `@<folder>/…` in a further folder, #330), making its
  /// folders when they are missing (#112: images). Never replaces a file.
  /// Null where files cannot be written.
  final Future<CreateResult> Function(String path, Uint8List bytes)?
      createFile;

  /// Writes [text] as the new file [fileName], an app path as for
  /// [createFile] (a place's folder, #330, is made if missing), then
  /// indexes the folder, so the graph has the new node when this returns.
  final Future<CreateResult> Function(String fileName, String text) create;

  /// Asks Android for write access: opens the folder picker.
  final Future<void> Function() allowWriting;

  /// Changes existing notes (v4, #35); null where editing is not offered.
  final NoteEditor? editor;

  /// AI edits and hand deletions share the recent-change log (#171).
  final AgentLog changeLog;

  /// The places for new notes (#330), as set now; the first is the
  /// default.
  final List<NotePlace> Function() places;

  /// The place for a note made from the note at [notePath] (or with
  /// none, the default place); null when no places are set, and a new
  /// note goes to `roam/`.
  NotePlace? placeFor(String? notePath) => notePlaceFor(places(), notePath);
}

/// No places for new notes: every new note goes to `roam/` (#330).
List<NotePlace> noNotePlaces() => const [];

/// What shared text can do instead of becoming a new node (#39, #220).
enum ShareUse {
  /// Add it at the end of an existing node.
  append,

  /// Replace an existing node's text with it, after a diff.
  replace,

  /// Start a new AI chat with it in the message field (#220).
  askAi,

  /// Put it in the message field of a chat the user chooses (#220).
  addToChat,

  /// Copy an Org file into the notes folder as it is (#220).
  importAsIs,
}

/// The audio file of a voice memo (#221), which the note can keep.
class KeptRecording {
  const KeptRecording({required this.extension, required this.bytes});

  /// The file name extension, without the dot.
  final String extension;
  final Uint8List bytes;
}

/// Creates a new node (#11), as org-roam's default capture template does
/// on the laptop: `roam/<%Y%m%d%H%M%S>-<slug>.org`, with a new `:ID:`,
/// `#+title:` and `#+filetags:`. Returns the new node's ID.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.writer,
    this.now = DateTime.now,
    this.linkTo,
    this.linkByDefault = true,
    this.initialTitle = '',
    this.initialBody = '',
    this.initialTags = const [],
    this.language,
    this.useForExisting,
    this.uses = const {ShareUse.append, ShareUse.replace},
    this.notice,
    this.graph,
    this.recording,
  });

  /// For a voice memo (#221): offers to keep the recording next to the
  /// note, linked with a `file:` link.
  final KeptRecording? recording;

  final NoteWriter writer;

  /// The graph whose tags the tag field offers.
  final RoamGraph? graph;

  /// For shared text (#39): offers to use it for an existing node instead.
  /// The capture closes, then this runs.
  final Future<void> Function(ShareUse use)? useForExisting;

  /// The choices [useForExisting] offers. "Add to a node" and "Replace a
  /// node's text" are only offered where notes can be edited.
  final Set<ShareUse> uses;

  /// A note above the fields, such as files that were not taken (#220).
  final String? notice;

  /// The node the capture starts from (#12): the new file can link to it,
  /// so it shows the new node as a backlink. The existing file is never
  /// changed.
  final ({String id, String title})? linkTo;

  /// Whether the link is on at first.
  final bool linkByDefault;

  /// What the fields start with, for shared text (#15).
  final String initialTitle;
  final String initialBody;

  /// The tags the tag field starts with ("Save chat as note", #201).
  final List<String> initialTags;

  /// The `#+language:` of a note the AI wrote ("Save as node", #172); a
  /// note written by hand gets none.
  final String? language;

  /// The clock, for the file name; tests replace it.
  final DateTime Function() now;

  /// Opens the capture screen; completes with the new node's ID, or null.
  static Future<String?> open(
    BuildContext context,
    NoteWriter writer, {
    ({String id, String title})? linkTo,
    bool linkByDefault = true,
    String initialTitle = '',
    String initialBody = '',
    List<String> initialTags = const [],
    String? language,
    Future<void> Function(ShareUse use)? useForExisting,
    Set<ShareUse> uses = const {ShareUse.append, ShareUse.replace},
    String? notice,
    RoamGraph? graph,
    KeptRecording? recording,
  }) =>
      Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => CaptureScreen(
            writer: writer,
            linkTo: linkTo,
            linkByDefault: linkByDefault,
            initialTitle: initialTitle,
            initialBody: initialBody,
            initialTags: initialTags,
            language: language,
            useForExisting: useForExisting,
            uses: uses,
            notice: notice,
            graph: graph,
            recording: recording,
          ),
        ),
      );

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  late final _title = TextEditingController(text: widget.initialTitle);
  late final _tags = TagFieldController(widget.initialTags);
  late final _known = tagCounts(widget.graph);
  late final _body = TextEditingController(text: widget.initialBody);
  bool _saving = false;
  late bool _link = widget.linkByDefault;

  /// The places for new notes (#330), as set when the screen opened.
  late final _places = widget.writer.places();

  /// Where the note goes: the place of the note it starts from, when it
  /// links to it by default, else the default place; null without places
  /// (`roam/`). A shared text links to the last note only if asked, so it
  /// goes to the default place.
  late NotePlace? _place = widget.writer.placeFor(
      widget.linkByDefault && widget.linkTo != null
          ? widget.graph?.nodes[widget.linkTo!.id]?.file
          : null);

  /// "Keep the recording with the note" (#221).
  bool _keepRecording = false;

  /// The recording's file name once it is written, so it is written once.
  String? _recordingFile;

  /// True once the file is written, so it is not written twice.
  bool _written = false;

  /// Why the last save failed, shown above the fields.
  String? _problem;
  bool _needsWriteAccess = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    for (final field in [_title, _tags, _body]) {
      field.addListener(_markUnsaved);
    }
    _markUnsaved();
  }

  void _markUnsaved() => UnsavedText.mark(
      this,
      !_written &&
          (_tags.tags.isNotEmpty ||
              [_title, _body].any((f) => f.text.trim().isNotEmpty)));

  @override
  void dispose() {
    UnsavedText.mark(this, false);
    _title.dispose();
    _tags.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = oneLine(_title.text);
    if (title.isEmpty || _saving || _written) return;
    setState(() {
      _saving = true;
      _problem = null;
      _needsWriteAccess = false;
    });
    final id = newOrgId();
    final place = _place;
    final fileName = place == null
        ? nodeFileName(widget.now(), title)
        : place.fileOf(nodeFileName(widget.now(), title));
    final recordingFile = await _writeRecording(fileName);
    if (!mounted) return;
    if (_problem != null) {
      setState(() => _saving = false);
      return;
    }
    final text = nodeFileText(
      id: id,
      title: title,
      tags: mergeTags(_tags.tags, place?.tags ?? const []),
      // The recording is next to the note, so the link is its name alone.
      body: recordingFile == null
          ? _body.text
          : '${_body.text.trimRight()}\n\n'
              '[[file:${recordingFile.split('/').last}][Recording]]',
      linkTo: _link ? widget.linkTo : null,
      language: widget.language,
    );
    final result = await widget.writer.create(fileName, text);
    if (!mounted) return;
    switch (result) {
      case Created():
        Navigator.pop(context, id);
        return;
      case NoWriteAccess():
        _problem = 'The app may only read the folder. Choose it again and '
            'allow access, then save.';
        _needsWriteAccess = true;
      case WrittenNotIndexed(:final path, :final message):
        _problem = 'Saved as ${path.startsWith('@') ? path : 'roam/$path'}, but the folder could not be '
            'indexed: $message. The node appears after the next scan.';
        _written = true;
        // Written: nothing unsaved is left to protect from the folder check.
        _markUnsaved();
      case FileExists():
        _problem = '$fileName exists already. Wait a second and save again.';
      case CreateFailed(:final message):
        _problem = 'Could not write $fileName: $message';
    }
    setState(() => _saving = false);
  }

  /// Writes the recording next to the note, named like it, when the user
  /// chose to keep it (#221); returns its file name, or null when it is
  /// not kept. On a failure, sets [_problem] and nothing is saved.
  Future<String?> _writeRecording(String noteFile) async {
    final recording = widget.recording;
    final createFile = widget.writer.createFile;
    if (!_keepRecording || recording == null || createFile == null) {
      return null;
    }
    if (_recordingFile case final written?) return written;
    final name =
        noteFile.replaceFirst(RegExp(r'\.org$'), '.${recording.extension}');
    switch (await createFile(name, recording.bytes)) {
      case Created() || WrittenNotIndexed():
        return _recordingFile = name;
      case NoWriteAccess():
        _problem = 'The app may only read the folder. Choose it again and '
            'allow access, then save.';
        _needsWriteAccess = true;
      case FileExists():
        _problem = '$name exists already. Wait a second and save again.';
      case CreateFailed(:final message):
        _problem = 'Could not write the recording $name: $message';
    }
    return null;
  }

  /// The choices of the "Other uses of the text" menu, in its order.
  List<ShareUse> get _offered => [
        for (final use in ShareUse.values)
          if (widget.uses.contains(use) &&
              (widget.writer.editor != null ||
                  (use != ShareUse.append && use != ShareUse.replace)))
            use,
      ];

  static String _useLabel(ShareUse use) => switch (use) {
        ShareUse.append => 'Add to a node',
        ShareUse.replace => "Replace a node's text",
        ShareUse.askAi => 'Ask AI',
        ShareUse.addToChat => 'Add to a chat…',
        ShareUse.importAsIs => 'Import as a note as it is',
      };

  @override
  Widget build(BuildContext context) {
    final title = oneLine(_title.text);
    return Scaffold(
      appBar: AppBar(
        title: const Text('New node'),
        actions: [
          if (widget.useForExisting case final use?
              when _offered.isNotEmpty && !_written)
            PopupMenuButton<ShareUse>(
              tooltip: 'Other uses of the text',
              icon: const Icon(Icons.edit_note_outlined),
              onSelected: (choice) {
                Navigator.of(context).pop();
                use(choice);
              },
              itemBuilder: (_) => [
                for (final choice in _offered)
                  PopupMenuItem(value: choice, child: Text(_useLabel(choice))),
              ],
            ),
          IconButton(
            tooltip: 'Save',
            icon: const Icon(Icons.check),
            onPressed: title.isEmpty || _saving || _written ? null : _save,
          ),
        ],
      ),
      body: FieldKeys(
        onSubmit: title.isEmpty || _saving || _written ? null : _save,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.notice case final notice?)
              Padding(
                key: const ValueKey('capture-notice'),
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(notice),
              ),
            if (_problem case final problem?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Text(
                      problem,
                      key: const ValueKey('capture-problem'),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error),
                    ),
                    if (_needsWriteAccess)
                      OutlinedButton(
                        onPressed: widget.writer.allowWriting,
                        child: const Text('Choose folder'),
                      ),
                  ],
                ),
              ),
            TextField(
              key: const ValueKey('capture-title'),
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Title'),
              textInputAction: TextInputAction.next,
            ),
            if (title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'File: ${_place?.label ?? 'roam/'}'
                  '${nodeFileName(widget.now(), title)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (_places.length > 1)
              DropdownButtonFormField<NotePlace>(
                key: const ValueKey('capture-place'),
                initialValue: _place,
                decoration: const InputDecoration(labelText: 'Place'),
                items: [
                  for (final place in _places)
                    DropdownMenuItem(
                      value: place,
                      child: Text(place.tags.isEmpty
                          ? place.label
                          : '${place.label}  :${place.tags.join(':')}:'),
                    ),
                ],
                // Once the recording is written next to the note, the
                // place stays: else the link would point elsewhere.
                onChanged: _saving || _written || _recordingFile != null
                    ? null
                    : (place) => setState(() => _place = place),
              ),
            const SizedBox(height: 16),
            TagField(
              key: const ValueKey('capture-tags'),
              controller: _tags,
              known: _known,
            ),
            if (widget.linkTo case final linkTo?)
              CheckboxListTile(
                key: const ValueKey('capture-link'),
                contentPadding: EdgeInsets.zero,
                value: _link,
                onChanged: (on) => setState(() => _link = on ?? false),
                title: Text('Link to ${linkTo.title}'),
                subtitle: const Text('In the new file; it shows as a backlink.'),
              ),
            if (widget.recording != null && widget.writer.createFile != null)
              CheckboxListTile(
                key: const ValueKey('capture-keep-recording'),
                contentPadding: EdgeInsets.zero,
                value: _keepRecording,
                onChanged: (on) => setState(() => _keepRecording = on ?? false),
                title: const Text('Keep the recording with the note'),
                subtitle: const Text('The audio file is copied next to the '
                    'note and linked from it.'),
              ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('capture-body'),
              controller: _body,
              decoration: const InputDecoration(
                labelText: 'Text',
                alignLabelWithHint: true,
              ),
              minLines: 6,
              maxLines: null,
              keyboardType: TextInputType.multiline,
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/capture_screen.dart';
import '../capture/new_node.dart';
import '../graph/roam_graph.dart';
import '../platform/error_text.dart';
import '../settings/field_keys.dart';
import 'add_link.dart';
import 'diff_screen.dart';
import 'node_text.dart';
import 'note_editor.dart';
import 'org_toggles.dart' show allKeywords, parseNote, todoStatesOf;
import 'save_messages.dart';
import 'structure_edits.dart';
import 'unsaved_text.dart';

/// "Edit text" (#37): the node's Org text, to change on the device. The
/// head stays as it is (decision 10, rule 5) and is shown above the text
/// but cannot be edited: for a heading node its heading line, planning and
/// property drawer; for a file node its drawer and keywords such as
/// `#+title:`. "Review" shows the diff (#38); only "Save" there writes,
/// and only over the version the editor opened (#35). A row of buttons
/// below the text changes headings and list items as Org's commands do
/// (#151).
class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.writer,
    required this.node,
    required this.base,
    required this.lines,
    required this.noteKey,
    this.initialBody,
    this.graph,
  });

  /// The notes to link to with "Insert link" (#135); without them there is
  /// no such button.
  final RoamGraph? graph;

  final NoteWriter writer;
  final RoamNode node;

  /// The note as read when the editor opened: the edit is saved only over
  /// this version.
  final NoteVersion base;
  final NodeLines lines;

  /// The note's folder and path, taken before it was read. After another
  /// folder is chosen (for write access), the same path there is another
  /// note, and nothing is saved into it.
  final String noteKey;

  /// The text to start with instead of the node's, such as a revised
  /// version shared from an AI app (#39).
  final String? initialBody;

  /// Reads the note and opens the editor. Returns what to tell the user
  /// when an edit was saved, or null if nothing was saved. "Start again
  /// from the new version" opens the editor again within this call, so
  /// its save is reported too; it starts from the new version's text, not
  /// from [initialBody].
  static Future<String?> open(BuildContext context, NoteWriter writer,
      RoamNode node, {String? initialBody, RoamGraph? graph}) async {
    final editor = writer.editor;
    if (editor == null) return null;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    while (true) {
      final noteKey = editor.store.historyKey(node.file);
      final base = await editor.read(node.file);
      if (base == null) {
        showErrorSnackBar(
            messenger, 'Could not read ${node.file} as text to edit.');
        return null;
      }
      final lines = NodeLines.find(base.text, node);
      if (lines == null) {
        showErrorSnackBar(
            messenger,
            '${node.displayTitle} is no longer in '
            '${node.file} with its :ID:; the file changed since the app '
            'read it.');
        return null;
      }
      if (!navigator.mounted) return null;
      final result = await navigator.push<Object>(MaterialPageRoute(
        builder: (_) => EditScreen(
            writer: writer,
            node: node,
            base: base,
            lines: lines,
            noteKey: noteKey,
            initialBody: initialBody,
            graph: graph),
      ));
      initialBody = null;
      if (result == _startAgain) continue;
      return result is String ? result : null;
    }
  }

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final _text =
      TextEditingController(text: widget.initialBody ?? widget.lines.body);
  bool _saving = false;

  /// Set when the user chose to leave, so the page may close.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      UnsavedText.mark(this, _changed);
      setState(() {});
    });
    UnsavedText.mark(this, _changed);
  }

  @override
  void dispose() {
    UnsavedText.mark(this, false);
    _text.dispose();
    super.dispose();
  }

  /// An [error] has a "Copy" action (#180).
  void _tell(String message, {bool error = false}) =>
      showMessage(ScaffoldMessenger.of(context), message, error: error);

  /// Closes the page, also with unsaved changes, once [PopScope] knows.
  /// [result] is the message for a save, [_startAgain], or null.
  Future<void> _leave(Object? result) async {
    setState(() => _leaving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop(result);
  }

  bool get _changed => _text.text != widget.lines.body;

  /// The note's TODO keywords, from the whole file: `#+TODO:` lines may be
  /// in the head.
  late final _todoStates = todoStatesOf(parseNote(widget.base.text));

  /// The highest level a heading may have in the text: below the node's
  /// own heading, so that no heading leaves the node.
  late final int _topLevel = () {
    if (widget.lines.isFile) return 1;
    final heading = widget.lines.lines[widget.lines.start];
    final stars = headingLine.firstMatch(heading);
    return (stars?.group(1)!.length ?? 0) + 1;
  }();

  /// One of the buttons of #151, on the cursor's line or the selected
  /// lines.
  void _structure(StructureAction action) {
    final selection = _text.selection;
    final result = applyStructureAction(action, _text.text,
        start: selection.isValid ? selection.start : -1,
        end: selection.isValid ? selection.end : -1,
        topLevel: _topLevel,
        todoStates: _todoStates);
    switch (result) {
      case StructureChanged(:final text, :final start, :final end):
        _text.value = TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: start, extentOffset: end),
        );
      case StructureRefused(:final reason):
        _tell(reason, error: true);
    }
  }

  /// Inserts a link to a chosen note, or to a new one, at the cursor
  /// (#135); a selection is replaced and becomes the link's description.
  Future<void> _insertLink(RoamGraph graph) async {
    final target = await chooseLinkTarget(context, widget.writer, graph,
        excluded: {widget.node.id},
        title: 'Insert a link to',
        fromFile: widget.node.file,
        tell: _tell);
    if (target == null || !mounted) return;
    final text = _text.text;
    final selection = _text.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final selected = text.substring(start, end);
    final link =
        orgLink(target.id, selected.trim().isEmpty ? target.title : selected);
    _text.value = TextEditingValue(
      text: text.replaceRange(start, end, link),
      selection: TextSelection.collapsed(offset: start + link.length),
    );
    if (target.newFile case final file?) {
      _tell('Made the new note roam/$file.');
    }
  }

  Future<void> _review() async {
    final editor = widget.writer.editor;
    if (editor == null) return;
    if (editor.store.historyKey(widget.node.file) != widget.noteKey) {
      _tell('Another folder is open now. Open the node there again to edit '
          'it; nothing was saved.',
          error: true);
      return;
    }
    // `#+title:` and `#+filetags:` count anywhere in the file, so their
    // lines in the text stay as they are too (rule 5).
    if (!sameLockedKeywords(widget.lines.body, _text.text)) {
      _tell('Lines with #+title: or #+filetags: stay as they are: they set '
          "the note's title and tags. Nothing was saved.",
          error: true);
      return;
    }
    final after = widget.lines.withBody(_text.text);
    final save = await DiffScreen.confirm(
      context,
      title: 'Changes to ${widget.node.displayTitle}',
      before: widget.base.text,
      after: after,
    );
    if (!save || !mounted) return;
    // The folder may have changed while the diff was open.
    if (editor.store.historyKey(widget.node.file) != widget.noteKey) {
      _tell('Another folder is open now. Open the node there again to edit '
          'it; nothing was saved.',
          error: true);
      return;
    }
    setState(() => _saving = true);
    final SaveResult result;
    try {
      // The TODO button may change the state of a heading above a drawer
      // (#151), as the note view may (#150).
      result = await editor.save(widget.node.file, widget.base, after,
          todoKeywords: allKeywords(_todoStates).toSet());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (result is ChangedMeanwhile) {
      await _changedMeanwhile();
      return;
    }
    final message = saveMessage(result, widget.node.file);
    if (result is Saved || result is NothingToSave) {
      await _leave('Saved ${widget.node.displayTitle}.');
      return;
    }
    if (result is SavedNotIndexed) {
      // Shown by the node view, so it is not replaced there.
      await _leave(message);
      return;
    }
    if (message != null) _tell(message, error: true);
    if (result is NoWriteAccessToEdit) await widget.writer.allowWriting();
  }

  /// The laptop changed the note meanwhile: nothing was saved. The edit is
  /// copied, and the editor can start again from the new version.
  Future<void> _changedMeanwhile() async {
    // Not awaited: the dialog must not wait for the clipboard.
    unawaited(Clipboard.setData(ClipboardData(text: _text.text))
        .catchError((Object _) {}));
    if (!mounted) return;
    final again = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('The note changed meanwhile'),
        content: Text('${widget.node.file} was changed on the laptop or '
            'through Syncthing since the editor opened, so nothing was '
            'saved. Your text is copied to the clipboard.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start again from the new version'),
          ),
        ],
      ),
    );
    if (again != true || !mounted) return;
    // [EditScreen.open] opens the editor again on the new version.
    await _leave(_startAgain);
  }

  @override
  Widget build(BuildContext context) {
    final head = widget.lines.head;
    final mono = Theme.of(context)
        .textTheme
        .bodyMedium!
        .copyWith(fontFamily: 'monospace', fontSize: 14);
    return PopScope(
      // While saving, the page stays: a save cannot be called back.
      canPop: !_saving && (!_changed || _leaving),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _saving) return;
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard the changes?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard == true) await _leave(null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Edit ${widget.node.displayTitle}'),
          actions: [
            if (widget.graph case final graph?)
              IconButton(
                tooltip: 'Insert link',
                icon: const Icon(Icons.add_link),
                onPressed: _saving ? null : () => _insertLink(graph),
              ),
            IconButton(
              tooltip: 'Review',
              icon: const Icon(Icons.difference_outlined),
              onPressed: _saving || !_changed ? null : _review,
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (head.isNotEmpty) ...[
                    Text('Stays as it is: the ID, the property drawer and the '
                        '${widget.node.isFile ? 'title and file tags' : 'heading with its tags'}.'),
                    const SizedBox(height: 4),
                    Container(
                      key: const ValueKey('edit-head'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: Text(head, style: mono),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FieldKeys(
                    onSubmit: _saving || !_changed ? null : _review,
                    child: TextField(
                      key: const ValueKey('edit-text'),
                      controller: _text,
                      // Typing during a save would be lost: the save has its
                      // text.
                      readOnly: _saving,
                      minLines: 10,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      style: mono,
                      decoration:
                          const InputDecoration(border: OutlineInputBorder()),
                    ),
                  ),
                  if (_saving) ...[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              ),
            ),
            _StructureButtons(onPressed: _saving ? null : _structure),
          ],
        ),
      ),
    );
  }
}

/// The buttons for headings and list items (#151), in a row below the
/// text, so they stay above the keyboard.
class _StructureButtons extends StatelessWidget {
  const _StructureButtons({required this.onPressed});

  /// Null while saving.
  final void Function(StructureAction action)? onPressed;

  static const _buttons = [
    (StructureAction.newHeading, Icons.title, 'New heading'),
    (StructureAction.promote, Icons.format_indent_decrease,
        'Up a level (promote)'),
    (StructureAction.demote, Icons.format_indent_increase,
        'Down a level (demote)'),
    (StructureAction.moveUp, Icons.arrow_upward, 'Move up'),
    (StructureAction.moveDown, Icons.arrow_downward, 'Move down'),
    (StructureAction.newItem, Icons.format_list_bulleted, 'New list item'),
    (StructureAction.checkbox, Icons.check_box_outlined,
        'Checkbox on or off'),
    (StructureAction.todo, Icons.task_alt, 'Next TODO state'),
  ];

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    // A tap here counts as a tap in the text field, so the cursor and the
    // keyboard stay.
    return TextFieldTapRegion(
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            key: const ValueKey('edit-structure-buttons'),
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (action, icon, label) in _buttons)
                IconButton(
                  tooltip: label,
                  icon: Icon(icon),
                  onPressed:
                      onPressed == null ? null : () => onPressed(action),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// What a page pops with for "Start again from the new version".
const _startAgain = #startAgain;

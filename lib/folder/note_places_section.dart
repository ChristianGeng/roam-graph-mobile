/// "Places for new notes" in the sheet "Folder and index" (#330): the
/// folders a new note can go to on this device, each with its tags; the
/// first is the default.
library;

import 'package:material_ui/material_ui.dart';

import '../capture/note_places.dart';
import '../settings/view_settings.dart';

/// The places for new notes, with buttons to change them. [directories]
/// are the graph's folders a place can be (app paths; empty for `roam/`).
class NotePlacesSection extends StatelessWidget {
  const NotePlacesSection({super.key, required this.directories});

  final List<String> directories;

  @override
  Widget build(BuildContext context) {
    final places = ViewSettingsScope.of(context).notePlaces;
    return Column(
      key: const ValueKey('note-places'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Places for new notes',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (places.isEmpty)
          const Text('New notes go to roam/.')
        else
          for (final (index, place) in places.indexed)
            Wrap(
              key: ValueKey('note-place-${place.path}'),
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  [
                    place.label,
                    if (place.tags.isNotEmpty) ':${place.tags.join(':')}:',
                    if (index == 0) '(default)',
                  ].join(' '),
                ),
                TextButton(
                  key: ValueKey('note-place-tags-${place.path}'),
                  onPressed: () => _editTags(context, place),
                  child: const Text('Tags'),
                ),
                if (index > 0)
                  TextButton(
                    key: ValueKey('note-place-default-${place.path}'),
                    onPressed: () => _change(
                      context,
                      (places) => [
                        for (final p in places)
                          if (p.path == place.path) p,
                        for (final p in places)
                          if (p.path != place.path) p,
                      ],
                    ),
                    child: const Text('Make default'),
                  ),
                TextButton(
                  key: ValueKey('note-place-remove-${place.path}'),
                  onPressed: () => _change(
                    context,
                    (places) => [
                      for (final p in places)
                        if (p.path != place.path) p,
                    ],
                  ),
                  child: const Text('Remove'),
                ),
              ],
            ),
        TextButton(
          key: const ValueKey('note-place-add'),
          onPressed: () => _add(context, places),
          child: const Text('Add place'),
        ),
      ],
    );
  }

  /// Saves [update] made on the places as they are now (#315).
  static Future<void> _change(
    BuildContext context,
    List<NotePlace> Function(List<NotePlace> places) update,
  ) async {
    try {
      await ViewSettingsScope.change(
        context,
        (s) => s.copyWith(notePlaces: update(s.notePlaces)),
      );
    } on Exception catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save the places: $e')),
        );
      }
    }
  }

  Future<void> _add(BuildContext context, List<NotePlace> places) async {
    final taken = {for (final place in places) place.path};
    final offered = [
      for (final dir in directories)
        if (!taken.contains(dir)) dir,
    ];
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Add a place for new notes'),
        children: [
          if (offered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Every folder is a place already.'),
            ),
          for (final dir in offered)
            SimpleDialogOption(
              key: ValueKey('note-place-choice-$dir'),
              onPressed: () => Navigator.pop(context, dir),
              child: Text(dir.isEmpty ? 'roam/' : '$dir/'),
            ),
        ],
      ),
    );
    if (chosen == null || !context.mounted) return;
    await _change(
      context,
      (places) => [
        ...places,
        if (!places.any((p) => p.path == chosen)) NotePlace(chosen),
      ],
    );
  }

  Future<void> _editTags(BuildContext context, NotePlace place) async {
    final text = await showDialog<String>(
      context: context,
      builder: (context) => _TagsDialog(place: place),
    );
    if (text == null || !context.mounted) return;
    final tags = cleanTags(text);
    await _change(
      context,
      (places) => [
        for (final p in places) p.path == place.path ? p.withTags(tags) : p,
      ],
    );
  }
}

/// Asks for the tags of new notes in [place]; pops with the text, or null.
/// Owns its field's controller, so the field outlives no controller while
/// the dialog closes.
class _TagsDialog extends StatefulWidget {
  const _TagsDialog({required this.place});

  final NotePlace place;

  @override
  State<_TagsDialog> createState() => _TagsDialogState();
}

class _TagsDialogState extends State<_TagsDialog> {
  late final _controller = TextEditingController(
    text: widget.place.tags.join(' '),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Tags of new notes in ${widget.place.label}'),
    content: TextField(
      key: const ValueKey('note-place-tags-field'),
      controller: _controller,
      autofocus: true,
      decoration: const InputDecoration(
        hintText: 'internal private',
        helperText: 'Separated by spaces or commas, without colons',
      ),
      onSubmitted: (text) => Navigator.pop(context, text),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        key: const ValueKey('note-place-tags-save'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Save'),
      ),
    ],
  );
}

/// The folders a place for new notes can be (#330), as app paths: `roam/`
/// (empty), the first folder's directories inside it ([firstDirs], by
/// path in that folder, below [roamPrefix]), and each further folder's
/// own ([furtherDirs], by app path). Hidden folders and `daily/` are left
/// out.
List<String> placeDirectories({
  required String roamPrefix,
  required Iterable<String> firstDirs,
  required Iterable<Iterable<String>> furtherDirs,
}) {
  bool shown(String path) {
    final parts = path.split('/');
    // Only paths a place keeps (cleanPlacePath), so a place picked here
    // is still there after a restart (#342 review).
    return cleanPlacePath(path) == path &&
        !parts.any((p) => p.startsWith('.')) &&
        parts.where((p) => !p.startsWith('@')).firstOrNull != 'daily';
  }

  final first = <String>{
    '',
    for (final dir in firstDirs)
      if (dir.startsWith(roamPrefix) && dir.length > roamPrefix.length)
        dir.substring(roamPrefix.length),
  };
  final further = <String>{for (final dirs in furtherDirs) ...dirs};
  return [
    ...([...first.where(shown)]..sort()),
    ...([...further.where(shown)]..sort()),
  ];
}

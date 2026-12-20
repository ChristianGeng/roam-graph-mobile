/// Places for new notes (#330): the folders of the graph a new note can go
/// to, each with the tags a note there gets, as the capture templates in
/// Emacs do (`w`, `g`, `p`: work, general, private).
///
/// A place is an app path of a directory: empty for the first folder's
/// `roam/` itself, `private/general` for a directory inside it, or
/// `@private/general` inside a further notes folder (#334). The paths
/// differ between devices (a symbolic link on the laptop, a further folder
/// on the phone), so the places are a setting of each device.
///
/// Pure Dart (no Flutter).
library;

/// One place for new notes.
class NotePlace {
  const NotePlace(this.path, [this.tags = const []]);

  /// The directory's app path, without slashes at the ends; empty for
  /// `roam/`.
  final String path;

  /// The tags a new note here gets, without colons.
  final List<String> tags;

  /// The place as shown: its path with a slash, `roam/` for the first
  /// folder's notes.
  String get label => path.isEmpty ? 'roam/' : '$path/';

  /// The app path of the file [name] in this place.
  String fileOf(String name) => path.isEmpty ? name : '$path/$name';

  /// Whether the note at the app path [notePath] is in this place or below
  /// it. `roam/` holds every note of the first folder, not those of a
  /// further folder (`@…`).
  bool holds(String notePath) =>
      path.isEmpty ? !notePath.startsWith('@') : notePath.startsWith('$path/');

  NotePlace withTags(List<String> tags) => NotePlace(path, tags);

  Map<String, Object> toJson() => {
    'path': path,
    if (tags.isNotEmpty) 'tags': tags,
  };

  /// The place in [json], or null if it is not one.
  static NotePlace? fromJson(Object? json) {
    if (json is! Map) return null;
    final path = json['path'];
    if (path is! String) return null;
    final clean = cleanPlacePath(path);
    if (clean == null) return null;
    final tags = json['tags'];
    return NotePlace(clean, [
      if (tags is List) ...cleanTags(tags.whereType<String>().join(' ')),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is NotePlace &&
      other.path == path &&
      other.tags.length == tags.length &&
      [
        for (var i = 0; i < tags.length; i++) other.tags[i] == tags[i],
      ].every((same) => same);

  @override
  int get hashCode => Object.hash(path, Object.hashAll(tags));

  @override
  String toString() => 'NotePlace($label, $tags)';
}

/// [path] as a place's path: slashes at the ends and doubled ones go, `.`
/// parts go; null if it leaves the notes (`..`), has a part Android cannot
/// name (`\`, `:`), or names a further folder (`@…`) anywhere but first.
/// `roam/` itself is the empty path.
String? cleanPlacePath(String path) {
  final parts = [
    for (final part in path.trim().split('/'))
      if (part.isNotEmpty && part != '.') part,
  ];
  for (var i = 0; i < parts.length; i++) {
    final part = parts[i];
    if (part == '..' || part.contains(r'\') || part.contains(':')) return null;
    if (i > 0 && part.startsWith('@')) return null;
  }
  return parts.join('/');
}

/// The tags in [text], separated by spaces, commas or colons, each once.
List<String> cleanTags(String text) {
  final seen = <String>{};
  return [
    for (final tag in text.split(RegExp(r'[\s,:]+')))
      if (tag.isNotEmpty && seen.add(tag)) tag,
  ];
}

/// [tags] followed by those of [more] it lacks.
List<String> mergeTags(List<String> tags, List<String> more) => [
  ...tags,
  for (final tag in more)
    if (!tags.contains(tag)) tag,
];

/// The place a note made from the note at [notePath] goes to: the place
/// that holds it most closely, else the first place. Null when there are
/// no places (a new note then goes to `roam/`, as before #330).
NotePlace? notePlaceFor(List<NotePlace> places, String? notePath) {
  if (places.isEmpty) return null;
  NotePlace? best;
  if (notePath != null) {
    for (final place in places) {
      if (place.holds(notePath) &&
          (best == null || place.path.length > best.path.length)) {
        best = place;
      }
    }
  }
  return best ?? places.first;
}

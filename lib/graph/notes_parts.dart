/// Several notes folders in one graph (#334).
///
/// Each notes folder is a "part" of the graph: the company notes and the
/// private notes, say. The first folder is the one the app always had; its
/// note paths stay exactly as they were. A note of another part has a path
/// that starts with that part's [NotesPart.prefix] (`@name/`), so two parts
/// can hold a file of the same name. The database keeps org-roam's way: the
/// path of every file is absolute, below the part's own root (decision
/// 168), so the "Notes folder on the computer with Emacs" (#303) applies
/// to each part.
///
/// Pure Dart (no Flutter), as the database that uses it.
library;

import 'dart:convert';
import 'dart:io' show Platform;

/// One notes folder of the graph.
class NotesPart {
  const NotesPart({
    required this.name,
    required this.prefix,
    required this.root,
  });

  /// The folder's name, to show.
  final String name;

  /// What the paths of this part's notes start with in the app: empty for
  /// the first part, `@<name>/` for the others.
  final String prefix;

  /// The folder the part's absolute paths in the database start with, as
  /// `databaseRoot` in `graph_index.dart` gives it.
  final String root;

  /// Whether the app path [path] belongs to this part. Not exact for the
  /// first part, which owns whatever no other part owns: use [partOfPath].
  bool owns(String path) => prefix.isNotEmpty && path.startsWith(prefix);

  /// The database path of [path] (an app path of this part).
  String absolute(String path) =>
      '$root/${prefix.isEmpty ? path : path.substring(prefix.length)}';

  /// The app path of the absolute path [stored] if it is below [root],
  /// else null.
  String? relative(String stored) {
    final start = '$root/';
    return stored.startsWith(start)
        ? '$prefix${stored.substring(start.length)}'
        : null;
  }

  Map<String, String> toJson() => {
    'name': name,
    'prefix': prefix,
    'root': root,
  };

  @override
  bool operator ==(Object other) =>
      other is NotesPart &&
      other.name == name &&
      other.prefix == prefix &&
      other.root == root;

  @override
  int get hashCode => Object.hash(name, prefix, root);

  @override
  String toString() => 'NotesPart($name, "$prefix", $root)';
}

/// The part that the app path [path] belongs to: the one whose prefix it
/// starts with, else the first part (whose prefix is empty); null with no
/// parts.
NotesPart? partOfPath(Iterable<NotesPart> parts, String path) {
  NotesPart? first;
  for (final part in parts) {
    if (part.prefix.isEmpty) {
      first ??= part;
    } else if (path.startsWith(part.prefix)) {
      return part;
    }
  }
  return first;
}

/// The parts for folders named [names], with their database roots
/// [roots], in the same order. The first part has no prefix; for the
/// others the prefix is `@<name>/`, with the name made safe (no slash, no
/// line break) and unique (` 2`, ` 3`... if a name comes again).
///
/// [reserved] are the first parts of the first folder's own paths that
/// start with `@` ([reservedPrefixes]): a prefix never equals one, so a
/// note of the first folder at `@private/a.org` keeps its path and its
/// part when a folder named `private` is added; that folder gets
/// `@private 2/`.
List<NotesPart> assignParts(
  List<String> names,
  List<String> roots, {
  Set<String> reserved = const {},
}) {
  assert(names.length == roots.length);
  final used = <String>{
    for (final segment in reserved)
      if (segment.startsWith('@')) segment.substring(1),
  };
  return [
    for (var i = 0; i < names.length; i++)
      () {
        if (i == 0) {
          return NotesPart(name: names[0], prefix: '', root: roots[0]);
        }
        final clean = names[i].replaceAll(RegExp(r'[\\/\n\r]'), '_').trim();
        final base = clean.isEmpty ? 'notes' : clean;
        var unique = base;
        for (var n = 2; !used.add(unique); n++) {
          unique = '$base $n';
        }
        return NotesPart(name: names[i], prefix: '@$unique/', root: roots[i]);
      }(),
  ];
}

/// Whether the database roots [a] and [b] are the same or one is inside
/// the other. On Windows ([caseInsensitive], by default there), `C:/Org`
/// and `c:/org/x` overlap, as the folders do.
bool rootsOverlap(String a, String b, {bool? caseInsensitive}) {
  final (x, y) = _comparableRoots(a, b, caseInsensitive);
  return x == y || x.startsWith('$y/') || y.startsWith('$x/');
}

/// Whether the root [inner] is inside [outer] (not the same).
bool rootInside(String inner, String outer, {bool? caseInsensitive}) {
  final (x, y) = _comparableRoots(inner, outer, caseInsensitive);
  return x.startsWith('$y/');
}

(String, String) _comparableRoots(String a, String b, bool? caseInsensitive) =>
    (caseInsensitive ?? Platform.isWindows)
    ? (a.toLowerCase(), b.toLowerCase())
    : (a, b);

/// The root of a part that is not read because its root would overlap
/// another (#335): the root it would have, after a character no stored
/// path has, so no file is ever told to be in it, and the part keeps its
/// place (and so the prefixes of the others) in the graph.
String unusedRoot(String root) => '\u0000$root';

/// Whether [root] is an [unusedRoot].
bool isUnusedRoot(String root) => root.startsWith('\u0000');

/// The first parts of [paths] (the first folder's paths, relative to its
/// notes) that start with `@`, which [assignParts] must not give as a
/// prefix.
Set<String> reservedPrefixes(Iterable<String> paths) => {
  for (final path in paths)
    if (path.startsWith('@')) path.split('/').first,
};

const _specStart = 'parts:';

/// The parts as one line, which stands for the database's root where
/// there are several parts ([RoamDatabase.root], the marker of the index).
/// One part without a prefix is just its root, as before the graph had
/// parts.
String encodeParts(List<NotesPart> parts) =>
    parts.length == 1 ? parts.single.root : '$_specStart${jsonEncode(parts)}';

/// The parts that [spec], as [encodeParts] gives it, stands for. A plain
/// root is one part with no name.
List<NotesPart> decodeParts(String spec) {
  if (spec.startsWith(_specStart)) {
    try {
      final json = jsonDecode(spec.substring(_specStart.length));
      if (json is List) {
        final parts = [
          for (final item in json)
            if (item is Map &&
                item['name'] is String &&
                item['prefix'] is String &&
                item['root'] is String)
              NotesPart(
                name: item['name'] as String,
                prefix: item['prefix'] as String,
                root: item['root'] as String,
              ),
        ];
        if (parts.isNotEmpty) return parts;
      }
    } on FormatException {
      // Falls through: taken as a plain root.
    }
  }
  return [NotesPart(name: '', prefix: '', root: spec)];
}

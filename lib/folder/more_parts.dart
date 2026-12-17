/// The files that the further notes folders give the graph (#334).
///
/// The first notes folder keeps everything as it was. A further folder is
/// a part of the graph: its notes are scanned like `roam/` (recursively,
/// with the same exclude rules, see `org_files.dart`), and their paths in
/// the app start with the part's prefix, so they do not meet the first
/// folder's. The rules live here, apart from the screen, so they can be
/// unit-tested.
library;

import 'dart:convert';

import '../graph/notes_parts.dart';
import 'folder_access.dart';
import 'org_files.dart';

/// What one further folder gives the graph, under the app's paths.
class PartFiles {
  const PartFiles({
    required this.part,
    required this.roamPrefix,
    required this.files,
    required this.dirs,
    required this.conflicts,
  });

  final NotesPart part;

  /// The path of the notes inside the folder: `roam/` if the folder
  /// contains a `roam` directory, else empty (the folder itself holds the
  /// notes, as a private folder next to `roam/` may).
  final String roamPrefix;

  /// The notes, by app path ([NotesPart.prefix] and the path inside the
  /// notes). The [FolderFile.path] of each is its app path too, so the
  /// screen finds the directory of a note to replace it.
  final Map<String, FolderFile> files;

  /// The URIs of the folder's directories, by app path; the notes' own
  /// folder is the prefix without its slash.
  final Map<String, String> dirs;

  /// The Syncthing conflict copies in the folder (#13), by app path.
  final List<String> conflicts;
}

/// What the folder [folder], listed as [entries], gives the graph as
/// [part].
///
/// The notes are in `roam/` when the folder has one or is one, else in the
/// folder itself. Files are chosen with [isRoamFile], as for the first
/// folder.
PartFiles partFiles(
  NotesPart part,
  ChosenFolder folder,
  List<FolderFile> entries,
) {
  final roam = roamPrefix(folder.name, entries) ?? '';
  final root = part.prefix.endsWith('/')
      ? part.prefix.substring(0, part.prefix.length - 1)
      : part.prefix;
  return PartFiles(
    part: part,
    roamPrefix: roam,
    files: {
      for (final entry in entries)
        if (!entry.isDirectory &&
            entry.path.startsWith(roam) &&
            isRoamFile(entry.path.substring(roam.length)))
          '${part.prefix}${entry.path.substring(roam.length)}': FolderFile(
            path: '${part.prefix}${entry.path.substring(roam.length)}',
            uri: entry.uri,
            modified: entry.modified,
            size: entry.size,
          ),
    },
    dirs: {
      root: roam.isEmpty
          ? folder.uri
          : entries
              .firstWhere((e) => e.isDirectory && '${e.path}/' == roam,
                  orElse: () => FolderFile(path: '', uri: folder.uri))
              .uri,
      for (final entry in entries)
        if (entry.isDirectory && entry.path.startsWith(roam))
          '${part.prefix}${entry.path.substring(roam.length)}': entry.uri,
    },
    conflicts: [
      for (final path in conflictCopies(entries)) '${part.prefix}$path',
    ],
  );
}

/// The database roots of the folders, each made different from those
/// before it: two folders that would share one (for example two Android
/// folders of the same name) must not, since a stored file's part is told
/// by its root. A repeated root gets ` 2`, ` 3`... added.
List<String> distinctRoots(List<String> roots) {
  final used = <String>{};
  return [
    for (final root in roots)
      () {
        var unique = root;
        for (var n = 2; !used.add(unique); n++) {
          unique = '$root $n';
        }
        return unique;
      }(),
  ];
}

/// What the index calls "the folder" for the folders [uris], first folder
/// first: the URI itself for one folder (as before), else the list as one
/// line.
String foldersKey(List<String> uris) =>
    uris.length == 1 ? uris.single : jsonEncode(uris);

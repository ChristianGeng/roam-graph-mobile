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
    required this.folder,
    required this.roamPrefix,
    required this.files,
    required this.dirs,
    required this.conflicts,
    this.folderFiles = const {},
  });

  final NotesPart part;

  /// The folder the part is read from.
  final ChosenFolder folder;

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

  /// Every file of the folder, by path relative to it, for images in its
  /// notes (#46).
  final Map<String, FolderFile> folderFiles;

  /// The note at the app path [path] of this part as a path relative to
  /// the folder, for its edit history: independent of the prefix, which
  /// can change when folders are added or removed.
  String inFolder(String path) =>
      '$roamPrefix${path.substring(part.prefix.length)}';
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
    folder: folder,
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
                .firstWhere(
                  (e) => e.isDirectory && '${e.path}/' == roam,
                  orElse: () => FolderFile(path: '', uri: folder.uri),
                )
                .uri,
      for (final entry in entries)
        if (entry.isDirectory && entry.path.startsWith(roam))
          '${part.prefix}${entry.path.substring(roam.length)}': entry.uri,
    },
    conflicts: [
      for (final path in conflictCopies(entries)) '${part.prefix}$path',
    ],
    folderFiles: {
      for (final entry in entries)
        if (!entry.isDirectory) entry.path: entry,
    },
  );
}

/// The database roots of the folders, each made different from those
/// before it: two folders whose roots are the same or one inside the other
/// (for example two Android folders of the same name) must not keep them,
/// since a stored file's part is told by its root.
///
/// A root the user set ([set], "Notes folder on the computer with Emacs")
/// is kept as it is: one that overlaps the first folder's or an earlier
/// set one gives null, and that folder cannot be read until the setting
/// is changed. A root not set (a default) gets ` 2`, ` 3`... added until
/// it overlaps no other; a default inside another root gives null too,
/// since no suffix takes it out (`/notes/private 2` is still inside
/// `/notes`). The first folder's root always stays.
List<String?> distinctRoots(List<String> roots, {List<bool>? set}) {
  final chosen = set ?? List.filled(roots.length, false);
  final result = List<String?>.filled(roots.length, null);
  final used = <String>[];
  bool free(String root) => !used.any((u) => rootsOverlap(root, u));
  for (var i = 0; i < roots.length; i++) {
    if (i != 0 && !chosen[i]) continue;
    if (i == 0 || free(roots[i])) {
      result[i] = roots[i];
      used.add(roots[i]);
    }
  }
  for (var i = 1; i < roots.length; i++) {
    if (chosen[i]) continue;
    if (used.any((u) => rootInside(roots[i], u))) continue;
    var unique = roots[i];
    for (var n = 2; !free(unique); n++) {
      unique = '${roots[i]} $n';
    }
    result[i] = unique;
    used.add(unique);
  }
  return result;
}

/// A further folder as the screen listed it: its files, or null when it
/// could not be read, with [error] saying why.
typedef ListedFolder = ({
  ChosenFolder folder,
  List<FolderFile>? entries,
  String? error,
});

/// A further folder whose notes are not in the graph, with the reason.
typedef UnreadFolder = ({ChosenFolder folder, String reason});

/// A database root, and whether the user set it.
typedef PartRoot = ({String root, bool set});

/// The folders of the graph after a listing: what the index holds and
/// what the screen shows.
class FolderPlan {
  const FolderPlan({
    required this.parts,
    required this.uris,
    required this.further,
    required this.unread,
  });

  /// The parts of the graph, the first folder first. A further folder that
  /// could not be listed is still a part, without files: a folder that is
  /// not read now is not a folder taken out, so the index of the others is
  /// kept, and its prefix stays its own.
  final List<NotesPart> parts;

  /// The URIs of the folders of [parts], in the same order.
  final List<String> uris;

  /// The further folders that were read.
  final List<PartFiles> further;

  /// The further folders whose notes are not in the graph.
  final List<UnreadFolder> unread;

  /// The index's root ([encodeParts]).
  String get root => encodeParts(parts);

  /// The index's folder ([foldersKey]).
  String get key => foldersKey(uris);
}

/// The plan for the first folder [first], whose database root is
/// [firstRoot], and the further folders [more], listed. [reserved] are the
/// first folder's paths that a prefix must not take ([reservedPrefixes]).
/// [rootOf] gives a further folder's root from its notes' path in it
/// (`roam/` or empty). A folder that could not be listed keeps the root
/// it had in [previousRoots] (by URI, [markedRoots]), so the index stays.
FolderPlan planFolders({
  required ChosenFolder first,
  required PartRoot firstRoot,
  required Set<String> reserved,
  required List<ListedFolder> more,
  required PartRoot Function(ChosenFolder folder, String roamPrefix) rootOf,
  Map<String, String> previousRoots = const {},
}) {
  final wanted = <PartRoot>[
    firstRoot,
    for (final listed in more)
      if (listed.entries case final entries?)
        rootOf(listed.folder, roamPrefix(listed.folder.name, entries) ?? '')
      else
        switch (rootOf(listed.folder, '')) {
          final PartRoot root when root.set => root,
          final root => (
            root: switch (previousRoots[listed.folder.uri]) {
              final String previous when !isUnusedRoot(previous) => previous,
              _ => root.root,
            },
            set: false,
          ),
        },
  ];
  final roots = distinctRoots(
    [for (final r in wanted) r.root],
    set: [for (final r in wanted) r.set],
  );
  final unread = <UnreadFolder>[];
  // Every folder stays a part, also one that is not read: a folder that
  // is not read now is not a folder taken out, and the prefixes of the
  // others stay.
  final kept = <({ListedFolder listed, String root})>[];
  for (var i = 0; i < more.length; i++) {
    final listed = more[i];
    final root = roots[i + 1];
    if (root == null) {
      final wantedRoot = wanted[i + 1].root;
      final other = roots.nonNulls.firstWhere(
        (r) => rootsOverlap(r, wantedRoot),
        orElse: () => '',
      );
      unread.add((
        folder: listed.folder,
        reason:
            'its folder on the computer with Emacs, $wantedRoot, '
            'overlaps $other; set another one',
      ));
      kept.add((
        listed: (folder: listed.folder, entries: null, error: null),
        root: unusedRoot(wantedRoot),
      ));
      continue;
    }
    kept.add((listed: listed, root: root));
    if (listed.entries == null) {
      unread.add((
        folder: listed.folder,
        reason: listed.error ?? 'access lost or not found',
      ));
    }
  }
  final parts = assignParts(
    [first.name, for (final k in kept) k.listed.folder.name],
    [roots[0]!, for (final k in kept) k.root],
    reserved: reserved,
  );
  return FolderPlan(
    parts: parts,
    uris: [first.uri, for (final k in kept) k.listed.folder.uri],
    further: [
      for (var i = 0; i < kept.length; i++)
        if (kept[i].listed.entries case final entries?)
          partFiles(parts[i + 1], kept[i].listed.folder, entries),
    ],
    unread: unread,
  );
}

/// The roots of the folders that the index's marker [folder] and [root]
/// name, by URI: what [FolderPlan.key] and [FolderPlan.root] gave.
Map<String, String> markedRoots(String folder, String root) {
  final parts = decodeParts(root);
  List<String> uris;
  try {
    final json = folder.startsWith('[') ? jsonDecode(folder) : null;
    uris = json is List ? [for (final u in json) '$u'] : [folder];
  } on FormatException {
    uris = [folder];
  }
  if (uris.length != parts.length) return const {};
  return {for (var i = 0; i < uris.length; i++) uris[i]: parts[i].root};
}

/// What the index calls "the folder" for the folders [uris], first folder
/// first: the URI itself for one folder (as before), else the list as one
/// line.
String foldersKey(List<String> uris) =>
    uris.length == 1 ? uris.single : jsonEncode(uris);

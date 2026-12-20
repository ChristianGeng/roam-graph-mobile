import 'dart:convert';
import 'dart:io' show FileSystemException;
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/capture/capture_screen.dart';
import 'package:roam_graph_mobile/capture/note_places.dart';
import 'package:roam_graph_mobile/edit/note_editor.dart';
import 'package:roam_graph_mobile/edit/unsaved_text.dart';
import 'package:roam_graph_mobile/folder/folder_access.dart';
import 'package:roam_graph_mobile/graph/indexer.dart' as indexer;
import 'package:roam_graph_mobile/graph/roam_db.dart';
import 'package:roam_graph_mobile/node_view/note_images.dart';
import 'package:roam_graph_mobile/graph/notes_parts.dart';
import 'package:roam_graph_mobile/folder/more_parts.dart';
import 'package:roam_graph_mobile/folder/org_files.dart';
import 'package:roam_graph_mobile/settings/view_settings.dart';

import '../widget_test.dart';

const privateFolder = ChosenFolder(
  uri: 'content://tree/private',
  name: 'org-private',
  hasAccess: true,
  canWrite: true,
);

/// A [FakeFolderAccess] with a second notes folder, as the phone has it
/// (#334).
class FakeTwoFolders extends FakeFolderAccess implements MoreFolders {
  FakeTwoFolders({
    super.saved,
    super.files,
    super.texts,
    this.more = const [],
    this.privateFiles = const [],
    this.picked2,
  });

  List<ChosenFolder> more;

  /// The files of the second folder; its texts are in [texts], by the
  /// path the app gives them (`@org-private/...`).
  List<FolderFile> privateFiles;

  /// What the picker gives for a further folder.
  ChosenFolder? picked2;

  /// What listing the second folder throws, if anything.
  Object? privateListError;

  /// How often the picker for a further folder was opened.
  int addCalls = 0;

  /// The files of further folders other than [privateFolder], by URI.
  Map<String, List<FolderFile>> otherFiles = {};

  /// Texts by file URI, before [texts]: for notes whose app path changes.
  Map<String, String> uriTexts = {};

  @override
  Future<List<Uint8List?>> readFiles(List<FolderFile> files) async {
    final byPath = await super.readFiles(files);
    return [
      for (var i = 0; i < files.length; i++)
        if (uriTexts[files[i].uri] case final text?)
          utf8.encode(text)
        else
          byPath[i],
    ];
  }

  @override
  Future<List<FolderFile>> listFiles(ChosenFolder folder) {
    if (folder.uri == privateFolder.uri) {
      final error = privateListError;
      if (error != null) return Future.error(error);
      return Future.value(privateFiles);
    }
    if (otherFiles[folder.uri] case final files?) return Future.value(files);
    return super.listFiles(folder);
  }

  @override
  Future<List<ChosenFolder>> savedMoreFolders() async => more;

  @override
  Future<ChosenFolder?> addFolder() async {
    addCalls++;
    final added = picked2;
    if (added != null) {
      // The same folder again: as on Android, its access is taken anew.
      more = more.any((f) => f.uri == added.uri)
          ? [for (final f in more) f.uri == added.uri ? added : f]
          : [...more, added];
    }
    return added;
  }

  /// How often a further folder was chosen again to write to it.
  int regrantCalls = 0;

  /// What choosing a folder again gives regardless of [uri], as a
  /// platform that took another of the graph's folders would; that folder
  /// is then the one with new access.
  ChosenFolder? regrantGives;

  @override
  Future<ChosenFolder?> regrantFolder(String uri) async {
    regrantCalls++;
    if (regrantGives case final other?) {
      more = [for (final f in more) f.uri == other.uri ? other : f];
      return other;
    }
    final chosen = picked2;
    if (chosen == null) return null;
    if (chosen.uri != uri) {
      throw PlatformException(code: 'other_folder', message: 'another');
    }
    more = [for (final f in more) f.uri == uri ? chosen : f];
    return chosen;
  }

  /// A replace of a file of the second folder: its text is in [texts]
  /// under its app path, which ends with its path in the folder.
  @override
  Future<String> replaceFile(
    String dir,
    String name,
    String uri, {
    required String expected,
    required Uint8List bytes,
  }) async {
    final file = privateFiles.where((f) => f.uri == uri).firstOrNull;
    if (file == null) {
      return super.replaceFile(
        dir,
        name,
        uri,
        expected: expected,
        bytes: bytes,
      );
    }
    final key = texts.keys.firstWhere(
      (k) => k.startsWith('@') && k.endsWith('/${file.path}'),
    );
    if (contentHash(utf8.encode(texts[key]!)) != expected) {
      throw PlatformException(code: 'changed', message: '$name changed');
    }
    replaced.add((dir, name));
    texts = {...texts, key: utf8.decode(bytes)};
    privateFiles = [
      for (final f in privateFiles)
        f.uri == uri
            ? FolderFile(path: f.path, uri: f.uri, modified: f.modified + 1)
            : f,
    ];
    return uri;
  }

  /// The files created in the second folder, as directory URI and name.
  final createdPrivate = <(String, String)>[];

  /// The path in the second folder of its directory [dir], empty for the
  /// folder itself; null for a directory of another folder.
  String? _privateDir(String dir) => dir == privateFolder.uri
      ? ''
      : privateFiles
            .where((f) => f.isDirectory && f.uri == dir)
            .firstOrNull
            ?.path;

  @override
  Future<String> createDirectory(String dir, String name) async {
    final parent = _privateDir(dir);
    if (parent == null) return super.createDirectory(dir, name);
    final path = parent.isEmpty ? name : '$parent/$name';
    final existing = privateFiles.where((f) => f.path == path).firstOrNull;
    if (existing != null) return existing.uri;
    final uri = 'content://pdir/$path';
    privateFiles = [
      ...privateFiles,
      FolderFile(path: path, uri: uri, isDirectory: true),
    ];
    return uri;
  }

  @override
  Future<String> createFile(String dir, String name, Uint8List bytes) async {
    final parent = _privateDir(dir);
    if (parent == null) return super.createFile(dir, name, bytes);
    final path = parent.isEmpty ? name : '$parent/$name';
    if (privateFiles.any((f) => f.path == path)) {
      throw PlatformException(code: 'exists', message: '$name exists');
    }
    createdPrivate.add((dir, name));
    final uri = 'content://pnew/$path';
    privateFiles = [
      ...privateFiles,
      FolderFile(path: path, uri: uri, modified: 1),
    ];
    texts = {...texts, '@org-private/$path': utf8.decode(bytes)};
    return uri;
  }

  @override
  Future<void> removeFolder(String uri) async {
    more = [
      for (final f in more)
        if (f.uri != uri) f,
    ];
  }
}

List<FolderFile> privateNotes() => [
  const FolderFile(path: 'p.org', uri: 'content://p', modified: 1),
  const FolderFile(path: 'daily', uri: 'content://pd', isDirectory: true),
  const FolderFile(path: 'daily/x.org', uri: 'content://x', modified: 1),
];

/// A private note that links to the work note `a`, and one that nothing
/// links to.
const privateTexts = {
  '@org-private/p.org':
      ':PROPERTIES:\n:ID: p\n:END:\n#+title: P\n'
      '[[id:a][to a]]\n',
};

void main() {
  group('further notes folders (#334)', () {
    test('one folder is its own URI, as before; several are one line', () {
      expect(foldersKey(['content://tree/org']), 'content://tree/org');
      expect(foldersKey(['a', 'b']), '["a","b"]');
    });

    testWidgets('the notes of both folders are in one graph, a link crosses', (
      tester,
    ) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(tester, access);

      // a, b and p; the journal of the second folder stays out.
      expect(
        index.db.storedFiles().keys,
        unorderedEquals(['a.org', 'b.org', '@org-private/p.org']),
      );
      final graph = lastGraph!.value;
      expect(graph.nodes.containsKey('p'), isTrue);
      expect(graph.partOf('@org-private/p.org')!.name, 'org-private');
      expect(graph.partOf('a.org')!.name, 'org');
      // p links to a: found across the folders, and not dangling.
      expect(graph.links.any((l) => l.source == 'p' && l.dest == 'a'), isTrue);
      expect(graph.danglingLinks.where((l) => l.source == 'p'), isEmpty);
      // The Emacs paths of the folders: not set, so each folder's own.
      expect(index.db.parts.map((p) => p.root), [
        '/notes/org/roam',
        '/notes/org-private',
      ]);
    });

    testWidgets('the Emacs folder is set for each folder', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(
        tester,
        access,
        viewSettings: MemoryViewSettingsStore(
          const ViewSettings(
            emacsRoamDirectory: '/emacs/org/roam',
            emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
          ),
        ),
      );
      expect(index.db.parts.map((p) => p.root), [
        '/emacs/org/roam',
        '/emacs/private',
      ]);
      expect(index.rebuilds, 1);
    });

    testWidgets('an id in both folders is reported', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {
          ...someTexts,
          '@org-private/p.org': ':PROPERTIES:\n:ID: a\n:END:\n#+title: A2\n',
        },
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      final graph = lastGraph!.value;
      expect(graph.duplicateIds.keys, contains('a'));
      expect(
        graph.duplicateIds['a'],
        unorderedEquals(['a.org', '@org-private/p.org']),
      );
    });

    testWidgets('a folder added later is scanned, and removed again', (
      tester,
    ) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        privateFiles: privateNotes(),
        picked2: privateFolder,
      );
      final index = await start(tester, access);
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));

      await openFolderSheet(tester);
      await tapText(tester, 'Add notes folder');
      await tester.pumpAndSettle();
      expect(
        index.db.storedFiles().keys,
        unorderedEquals(['a.org', 'b.org', '@org-private/p.org']),
      );

      // The sheet stays open over the scan.
      await tapText(tester, 'Remove');
      await tester.pumpAndSettle();
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));
      expect(access.more, isEmpty);
    });

    testWidgets('a further folder that cannot be listed is named, the rest '
        'is indexed', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: someTexts,
        more: [
          const ChosenFolder(
            uri: 'content://tree/gone',
            name: 'gone',
            hasAccess: false,
          ),
        ],
      );
      final index = await start(tester, access);
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));
      await openFolderSheet(tester);
      expect(find.textContaining('Not read: gone'), findsOneWidget);
    });
  });

  group('review round 1 of #335', () {
    tearDown(() => UnsavedText.mark(_editor, false));

    testWidgets('a note of the first folder under @<name>/ keeps its path '
        'when a folder of that name is added', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: [
          ...someFiles(),
          const FolderFile(
            path: 'roam/@org-private',
            uri: 'content://pa',
            isDirectory: true,
          ),
          const FolderFile(
            path: 'roam/@org-private/p.org',
            uri: 'content://pp',
            modified: 1,
          ),
        ],
        texts: {
          ...someTexts,
          'roam/@org-private/p.org':
              ':PROPERTIES:\n:ID: mine\n:END:\n#+title: Mine\n',
          '@org-private 2/p.org': ':PROPERTIES:\n:ID: p\n:END:\n#+title: P\n',
        },
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(tester, access);
      final graph = lastGraph!.value;
      // Both notes, each in its own folder.
      expect(graph.nodes['mine']!.file, '@org-private/p.org');
      expect(graph.nodes['p']!.file, '@org-private 2/p.org');
      expect(graph.partOf('@org-private/p.org')!.name, 'org');
      expect(graph.partOf('@org-private 2/p.org')!.name, 'org-private');
      expect(
        index.db.storedFiles().keys,
        containsAll(['@org-private/p.org', '@org-private 2/p.org']),
      );
    });

    testWidgets('an edit of a first-folder note under @<name>/ is written '
        'in its own directory', (tester) async {
      // The chosen folder is roam/ itself, so its directories have the
      // same paths as the notes.
      const roam = ChosenFolder(
        uri: 'content://tree/roam',
        name: 'roam',
        hasAccess: true,
        canWrite: true,
      );
      const clients = ChosenFolder(
        uri: 'content://tree/clients',
        name: 'clients',
        hasAccess: true,
        canWrite: true,
      );
      final access =
          FakeTwoFolders(
              saved: roam,
              files: [
                const FolderFile(
                  path: '@clients',
                  uri: 'content://pc',
                  isDirectory: true,
                ),
                const FolderFile(
                  path: '@clients/work.org',
                  uri: 'content://w',
                  modified: 1,
                ),
              ],
              texts: {
                '@clients/work.org':
                    ':PROPERTIES:\n:ID: w\n:END:\n#+title: W\n',
              },
              more: [clients],
            )
            ..otherFiles = {
              clients.uri: [
                const FolderFile(
                  path: 'other.org',
                  uri: 'content://o',
                  modified: 1,
                ),
              ],
            };
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      final base = await store.read('@clients/work.org');
      final result = await store.replace(
        '@clients/work.org',
        base!,
        '${base.text}more\n',
      );
      expect(result, isA<Saved>());
      expect(access.replaced.single, ('content://pc', 'work.org'));
    });

    testWidgets('an unreadable desktop folder (FileSystemException) is named, '
        'the rest is indexed and it can be removed', (tester) async {
      final access =
          FakeTwoFolders(
              saved: org,
              files: someFiles(),
              texts: someTexts,
              more: [privateFolder],
              privateFiles: privateNotes(),
            )
            ..privateListError = const FileSystemException(
              'Directory listing failed',
              '/p/secret',
            );
      final index = await start(tester, access);
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));
      await openFolderSheet(tester);
      expect(find.textContaining('Not read: org-private'), findsOneWidget);
      expect(find.textContaining('/p/secret'), findsOneWidget);
      await tapText(tester, 'Remove');
      await tester.pumpAndSettle();
      expect(access.more, isEmpty);
      expect(find.textContaining('Not read: org-private'), findsNothing);
    });

    testWidgets('a note of a writable further folder can be edited when the '
        'first folder is read-only', (tester) async {
      final access = FakeTwoFolders(
        saved: org, // read-only
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      final base = await store.read('@org-private/p.org');
      final result = await store.replace(
        '@org-private/p.org',
        base!,
        '${base.text}x\n',
      );
      expect(result, isA<Saved>());
      expect(access.replaced.single, (privateFolder.uri, 'p.org'));
    });

    testWidgets('a read-only further folder refuses the edit, and "choose it '
        'again" picks that folder', (tester) async {
      const readOnly = ChosenFolder(
        uri: 'content://tree/private',
        name: 'org-private',
        hasAccess: true,
      );
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [readOnly],
        privateFiles: privateNotes(),
        picked2: privateFolder,
      );
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      final base = await store.read('@org-private/p.org');
      expect(
        await store.replace('@org-private/p.org', base!, 'x'),
        isA<NoWriteAccessToEdit>(),
      );
      expect(
        await store.delete('@org-private/p.org', base),
        isA<NoWriteAccessToEdit>(),
      );
      await lastWriter!.allowWriting();
      await tester.pumpAndSettle();
      expect(access.regrantCalls, 1);
      expect(access.addCalls, 0);
      expect(access.pickCalls, 0);
      // A first-folder note is still writable.
      final a = await store.read('a.org');
      expect(await store.replace('a.org', a!, '${a.text}x\n'), isA<Saved>());
    });

    testWidgets('the edit history of a further folder\'s note is keyed by '
        'that folder, the first folder\'s as before', (tester) async {
      const work = ChosenFolder(
        uri: 'content://tree/work-notes',
        name: 'notes',
        hasAccess: true,
        canWrite: true,
      );
      const personal = ChosenFolder(
        uri: 'content://tree/personal-notes',
        name: 'notes',
        hasAccess: true,
        canWrite: true,
      );
      final access =
          FakeTwoFolders(
              saved: org,
              files: someFiles(),
              texts: someTexts,
              more: [work, personal],
            )
            ..uriTexts = {
              'content://wa': ':PROPERTIES:\n:ID: w\n:END:\n#+title: W\n',
              'content://pa': ':PROPERTIES:\n:ID: p\n:END:\n#+title: P\n',
            }
            ..otherFiles = {
              work.uri: [
                const FolderFile(
                  path: 'agenda.org',
                  uri: 'content://wa',
                  modified: 1,
                ),
              ],
              personal.uri: [
                const FolderFile(
                  path: 'agenda.org',
                  uri: 'content://pa',
                  modified: 1,
                ),
              ],
            };
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      expect(store.historyKey('a.org'), 'content://tree/org\na.org');
      expect(store.historyKey(''), 'content://tree/org\n');
      expect(
        store.historyKey('@notes/agenda.org'),
        'content://tree/work-notes\nagenda.org',
      );
      final personalKey = store.historyKey('@notes 2/agenda.org');
      expect(personalKey, 'content://tree/personal-notes\nagenda.org');

      // Without the work folder, the personal one takes its prefix; its
      // notes keep their history.
      await openFolderSheet(tester);
      await tester.ensureVisible(find.text('Remove').first);
      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      expect(lastGraph!.value.nodes['p']!.file, '@notes/agenda.org');
      expect(store.historyKey('@notes/agenda.org'), personalKey);
    });

    testWidgets('a further folder that cannot be listed for a moment keeps '
        'the index of the others', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(tester, access);
      expect(index.rebuilds, 1);
      final read = access.readPaths.length;

      access.privateListError = PlatformException(code: 'gone');
      await openFolderSheet(tester);
      await tapText(tester, 'Scan again');
      await tester.pumpAndSettle();
      // Not rebuilt: the first folder's notes were not read again (the
      // node on show may be read for the view).
      expect(index.rebuilds, 1);
      expect(access.readPaths.sublist(read), isNot(contains('roam/b.org')));
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));
      expect(find.textContaining('Not read: org-private'), findsOneWidget);

      // Back: only its own notes are read.
      final before = access.readPaths.length;
      access.privateListError = null;
      await tapText(tester, 'Scan again');
      await tester.pumpAndSettle();
      expect(index.rebuilds, 1);
      expect(access.readPaths.sublist(before), contains('@org-private/p.org'));
      expect(access.readPaths.sublist(before), isNot(contains('roam/b.org')));
      expect(
        index.db.storedFiles().keys,
        unorderedEquals(['a.org', 'b.org', '@org-private/p.org']),
      );
    });

    testWidgets('a further folder whose Emacs folder is inside the first '
        'one\'s is not read, and the first folder keeps its notes', (
      tester,
    ) async {
      final access = FakeTwoFolders(
        saved: org,
        files: [
          ...someFiles(),
          const FolderFile(
            path: 'roam/private',
            uri: 'content://rp',
            isDirectory: true,
          ),
          const FolderFile(
            path: 'roam/private/x.org',
            uri: 'content://rx',
            modified: 1,
          ),
        ],
        texts: {
          ...someTexts,
          ...privateTexts,
          'roam/private/x.org': ':PROPERTIES:\n:ID: x\n:END:\n#+title: X\n',
        },
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(
        tester,
        access,
        viewSettings: MemoryViewSettingsStore(
          const ViewSettings(
            emacsRoamDirectory: '/emacs/org',
            emacsRoamDirectories: {
              'content://tree/private': '/emacs/org/private',
            },
          ),
        ),
      );
      expect(lastGraph!.value.nodes['x']!.file, 'private/x.org');
      // The further folder stays a part, with a root no file is in.
      expect(index.db.parts.map((p) => p.root), [
        '/emacs/org',
        unusedRoot('/emacs/org/private'),
      ]);
      await openFolderSheet(tester);
      expect(find.textContaining('Not read: org-private'), findsOneWidget);
      expect(find.textContaining('overlaps /emacs/org'), findsOneWidget);
    });

    testWidgets('an image in a note of a further folder is found in that '
        'folder', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: [
          ...someFiles(),
          const FolderFile(path: 'roam/img/a.png', uri: 'content://first-a'),
        ],
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: [
          ...privateNotes(),
          const FolderFile(path: 'img/a.png', uri: 'content://private-a'),
        ],
      );
      await start(tester, access);
      final files = lastFiles!;
      expect(files.reaches('@org-private/img/a.png'), isTrue);
      expect(files.find('@org-private/img/a.png')!.uri, 'content://private-a');
      expect(files.find('img/a.png')!.uri, 'content://first-a');
    });

    testWidgets('no folder is added or removed while an editor has text not '
        'saved', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        privateFiles: privateNotes(),
        picked2: privateFolder,
      );
      await start(tester, access);
      UnsavedText.mark(_editor, true);
      await openFolderSheet(tester);
      await tapText(tester, 'Add notes folder');
      await tester.pumpAndSettle();
      expect(access.addCalls, 0);
      expect(access.more, isEmpty);
      expect(find.textContaining('not saved yet'), findsOneWidget);
    });

    testWidgets('a folder inside another is refused with a message, the '
        'graph stays', (tester) async {
      final access = _RefusingFolders(
        saved: org,
        files: someFiles(),
        texts: someTexts,
      );
      await start(tester, access);
      await openFolderSheet(tester);
      await tapText(tester, 'Add notes folder');
      await tester.pumpAndSettle();
      expect(find.textContaining('is inside org'), findsOneWidget);
      // Not a failed scan: the sheet and the graph stay.
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Add notes folder'), findsOneWidget);
      expect(lastGraph!.value.nodes.keys, containsAll(['a', 'b']));
    });

    testWidgets('removing a further folder forgets its Emacs folder', (
      tester,
    ) async {
      final settings = MemoryViewSettingsStore(
        const ViewSettings(
          emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
        ),
      );
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access, viewSettings: settings);
      await openFolderSheet(tester);
      await tapText(tester, 'Remove');
      await tester.pumpAndSettle();
      expect(settings.settings.emacsRoamDirectories, isEmpty);
    });
  });

  testWidgets('removing a further folder drops its places for new notes '
      '(#342 review)', (tester) async {
    final settings = MemoryViewSettingsStore(
      const ViewSettings(
        notePlaces: [
          NotePlace(''),
          NotePlace('@org-private/general'),
          NotePlace('work', ['internal']),
        ],
      ),
    );
    final access = FakeTwoFolders(
      saved: org,
      files: someFiles(),
      texts: {...someTexts, ...privateTexts},
      more: [privateFolder],
      privateFiles: privateNotes(),
    );
    await start(tester, access, viewSettings: settings);
    await openFolderSheet(tester);
    final remove = find.descendant(
      of: find.byKey(const ValueKey('more-folder-content://tree/private')),
      matching: find.text('Remove'),
    );
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(access.more, isEmpty);
    expect(settings.settings.notePlaces, const [
      NotePlace(''),
      NotePlace('work', ['internal']),
    ]);
  });

  testWidgets('removing a further folder that is not read drops its places '
      'too (#342 review round 2)', (tester) async {
    final settings = MemoryViewSettingsStore(
      const ViewSettings(
        notePlaces: [NotePlace(''), NotePlace('@gone/general')],
      ),
    );
    final access = FakeTwoFolders(
      saved: org,
      files: someFiles(),
      texts: someTexts,
      more: [
        const ChosenFolder(
          uri: 'content://tree/gone',
          name: 'gone',
          hasAccess: false,
        ),
      ],
    );
    await start(tester, access, viewSettings: settings);
    await openFolderSheet(tester);
    final remove = find.descendant(
      of: find.byKey(const ValueKey('unread-folder-content://tree/gone')),
      matching: find.text('Remove'),
    );
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(settings.settings.notePlaces, const [NotePlace('')]);
  });

  testWidgets('a note file named @… in roam/ itself is still written '
      '(#342 review round 2)', (tester) async {
    final access = FakeTwoFolders(
      saved: writableOrg,
      files: someFiles(),
      texts: someTexts,
    );
    await start(tester, access);
    final result = await lastWriter!.create(
      '@draft.org',
      ':PROPERTIES:\n:ID: d\n:END:\n#+title: D\n',
    );
    await tester.pumpAndSettle();
    expect(result, isA<Created>());
    expect(access.created.single.$2, '@draft.org');
  });

  group('review round 3 of #335', () {
    tearDown(() => UnsavedText.mark(_editor, false));

    for (final cancel in [false, true]) {
      testWidgets(
        'after a ${cancel ? 'cancelled' : 'refused'} pick, "choose it again" '
        'still asks for the refused further folder',
        (tester) async {
          const readOnly = ChosenFolder(
            uri: 'content://tree/private',
            name: 'org-private',
            hasAccess: true,
          );
          final access = FakeTwoFolders(
            saved: writableOrg,
            files: someFiles(),
            texts: {...someTexts, ...privateTexts},
            more: [readOnly],
            privateFiles: privateNotes(),
            // Refused: another folder is picked (the platform throws
            // other_folder). Cancelled: nothing is picked.
            picked2: cancel ? null : writableOrg,
          );
          await start(tester, access);
          final store = lastWriter!.editor!.store;
          final base = await store.read('@org-private/p.org');
          expect(
            await store.replace('@org-private/p.org', base!, 'x'),
            isA<NoWriteAccessToEdit>(),
          );
          await lastWriter!.allowWriting();
          await tester.pumpAndSettle();
          expect(access.regrantCalls, 1);

          // The second try: the refused folder again, not the first folder.
          access.picked2 = privateFolder;
          await lastWriter!.allowWriting();
          await tester.pumpAndSettle();
          expect(access.regrantCalls, 2);
          expect(access.pickCalls, 0);
          expect(
            await store.replace('@org-private/p.org', base, '${base.text}x\n'),
            isA<Saved>(),
          );
        },
      );
    }

    testWidgets('choosing another of the graph\'s folders again does not '
        'count for the refused one', (tester) async {
      const readOnly = ChosenFolder(
        uri: 'content://tree/private',
        name: 'org-private',
        hasAccess: true,
      );
      const other = ChosenFolder(
        uri: 'content://tree/other',
        name: 'other',
        hasAccess: true,
        canWrite: true,
      );
      final access =
          FakeTwoFolders(
              saved: writableOrg,
              files: someFiles(),
              texts: {...someTexts, ...privateTexts},
              more: [readOnly, other],
              privateFiles: privateNotes(),
            )
            ..otherFiles = {other.uri: const []}
            ..regrantGives = other;
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      final base = await store.read('@org-private/p.org');
      UnsavedText.mark(_editor, true);
      expect(
        await store.replace('@org-private/p.org', base!, '${base.text}x\n'),
        isA<NoWriteAccessToEdit>(),
      );
      await lastWriter!.allowWriting();
      await tester.pumpAndSettle();
      expect(access.regrantCalls, 1);
      expect(
        find.text('Choose org-private again to allow writing to it.'),
        findsOneWidget,
      );
      expect(
        await store.replace('@org-private/p.org', base, '${base.text}x\n'),
        isA<NoWriteAccessToEdit>(),
      );
    });
  });

  group('review round 2 of #335', () {
    tearDown(() => UnsavedText.mark(_editor, false));

    test('a default root inside another root does not hang', () async {
      final roots = await Isolate.run(
        () => distinctRoots(['/notes', '/notes/private'], set: [true, false]),
      ).timeout(const Duration(seconds: 10));
      expect(roots, ['/notes', null]);
      expect(distinctRoots(['/home/u/org', '/home/u/org/private']), [
        '/home/u/org',
        null,
      ]);
      // A default that contains another root still gets a suffix.
      expect(distinctRoots(['/notes/org/roam', '/notes/org']), [
        '/notes/org/roam',
        '/notes/org 2',
      ]);
    });

    testWidgets('a further folder whose default root is inside the first '
        'one\'s is not read, and the scan ends', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(
        tester,
        access,
        viewSettings: MemoryViewSettingsStore(
          const ViewSettings(emacsRoamDirectory: '/notes'),
        ),
      );
      expect(lastGraph!.value.nodes.keys, containsAll(['a', 'b']));
      expect(lastGraph!.value.nodes.containsKey('p'), isFalse);
      await openFolderSheet(tester);
      expect(find.textContaining('Not read: org-private'), findsOneWidget);
    });

    testWidgets('a read-only further folder chosen again can be written, '
        'while the refused editor holds its text', (tester) async {
      const readOnly = ChosenFolder(
        uri: 'content://tree/private',
        name: 'org-private',
        hasAccess: true,
      );
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [readOnly],
        privateFiles: privateNotes(),
        picked2: privateFolder, // the same folder, now writable
      );
      await start(tester, access);
      final store = lastWriter!.editor!.store;
      final base = await store.read('@org-private/p.org');
      // The editor whose save is refused has text not saved.
      UnsavedText.mark(_editor, true);
      expect(
        await store.replace('@org-private/p.org', base!, '${base.text}x\n'),
        isA<NoWriteAccessToEdit>(),
      );
      await lastWriter!.allowWriting();
      await tester.pumpAndSettle();
      expect(access.more.single.canWrite, isTrue);
      expect(access.more, hasLength(1));
      expect(
        await store.replace('@org-private/p.org', base, '${base.text}x\n'),
        isA<Saved>(),
      );
    });

    test('an image link with .. stays in the note\'s own folder', () {
      expect(linkedImagePath('@p/sub/n.org', '../img/a.png'), '@p/img/a.png');
      expect(linkedImagePath('@p/n.org', '../img/a.png'), '@p/../img/a.png');
      expect(linkedImagePath('@p/n.org', './a.png'), '@p/a.png');
      expect(linkedImagePath('sub/n.org', '../a.png'), 'a.png');
    });

    testWidgets('an image above a further folder\'s roam/ is found in that '
        'folder, not in the first', (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: [
          ...someFiles(),
          const FolderFile(path: 'roam/img/x.png', uri: 'content://first-x'),
        ],
        texts: {...someTexts, '@org-private/n.org': '#+title: N\n'},
        more: [privateFolder],
        privateFiles: [
          const FolderFile(
            path: 'roam',
            uri: 'content://pr',
            isDirectory: true,
          ),
          const FolderFile(
            path: 'roam/n.org',
            uri: 'content://pn',
            modified: 1,
          ),
          const FolderFile(path: 'img/x.png', uri: 'content://private-x'),
        ],
      );
      await start(tester, access);
      final path = linkedImagePath('@org-private/n.org', '../img/x.png')!;
      final files = lastFiles!;
      expect(files.reaches(path), isTrue);
      expect(files.find(path)!.uri, 'content://private-x');
    });

    test('roots are compared without case on Windows', () {
      expect(rootsOverlap('C:/Org', 'c:/org/x', caseInsensitive: true), isTrue);
      expect(rootsOverlap('C:/Org', 'c:/org', caseInsensitive: true), isTrue);
      expect(
        rootsOverlap('C:/Org', 'c:/org/x', caseInsensitive: false),
        isFalse,
      );
    });

    test('a folder whose root overlaps stays a part, so the prefixes of the '
        'others stay', () {
      ChosenFolder folder(String uri, String name) =>
          ChosenFolder(uri: uri, name: name, hasAccess: true);
      PartRoot rootOf(ChosenFolder f, String roam) => switch (f.uri) {
        'u1' => (root: '/e/org/x', set: true),
        _ => (root: '/notes/${f.name}', set: false),
      };
      final plan = planFolders(
        first: folder('u0', 'org'),
        firstRoot: (root: '/e/org', set: true),
        reserved: const {},
        more: [
          (folder: folder('u1', 'a'), entries: const [], error: null),
          (folder: folder('u2', 'a'), entries: const [], error: null),
        ],
        rootOf: rootOf,
      );
      expect(plan.uris, ['u0', 'u1', 'u2']);
      expect(plan.parts.map((p) => p.prefix), ['', '@a/', '@a 2/']);
      expect(plan.unread.single.folder.uri, 'u1');
      expect(plan.further.single.folder.uri, 'u2');
      // No stored path is ever told to be in the part not read.
      final db = RoamDatabase.inMemory(root: plan.root);
      expect(db.parts[1].relative('/e/org/x/n.org'), isNull);
    });
  });

  group('parts and roots (#335 review)', () {
    test('a prefix is never the first part of a first-folder path', () {
      expect(reservedPrefixes(['@a/x.org', 'b.org', '@b', 'c/@d/e.org']), {
        '@a',
        '@b',
      });
      final parts = assignParts(
        ['org', 'a', 'a'],
        ['/1', '/2', '/3'],
        reserved: {'@a', '@a 2'},
      );
      expect(parts.map((p) => p.prefix), ['', '@a 3/', '@a 4/']);
    });

    test('roots: a set one that overlaps is refused, a default one moved', () {
      expect(rootsOverlap('/a', '/a/b'), isTrue);
      expect(rootsOverlap('/a', '/ab'), isFalse);
      expect(distinctRoots(['/e/org', '/e/org/private'], set: [true, true]), [
        '/e/org',
        null,
      ]);
      expect(distinctRoots(['/notes/org/roam', '/notes/org']), [
        '/notes/org/roam',
        '/notes/org 2',
      ]);
      // The first folder's root stays, even when it is a default.
      expect(
        distinctRoots(['/notes/org', '/notes/org/x'], set: [false, true]),
        ['/notes/org', null],
      );
    });

    test('the roots of a marker, by folder', () {
      final parts = assignParts(['org', 'p'], ['/notes/org/roam', '/notes/p']);
      expect(markedRoots(foldersKey(['u1', 'u2']), encodeParts(parts)), {
        'u1': '/notes/org/roam',
        'u2': '/notes/p',
      });
      expect(markedRoots('u1', '/notes/org/roam'), {'u1': '/notes/org/roam'});
    });

    test('an Emacs folder that overlaps another folder\'s is not saved', () {
      const settings = ViewSettings(
        emacsRoamDirectory: '/emacs/org',
        emacsRoamDirectories: {'u2': '/emacs/private'},
      );
      expect(
        overlappingRoot(settings, '/emacs/org/x', folderUri: 'u3'),
        '/emacs/org',
      );
      expect(overlappingRoot(settings, '/emacs', folderUri: 'u3'), isNotNull);
      expect(
        overlappingRoot(settings, '/emacs/private/', folderUri: 'u2'),
        isNull,
      );
      expect(
        overlappingRoot(settings, '/emacs/other', folderUri: 'u2'),
        isNull,
      );
      // The first folder's own setting is checked against the others.
      expect(overlappingRoot(settings, '/emacs/private/sub'), '/emacs/private');
      expect(overlappingRoot(settings, ''), isNull);
    });

    test('IDs used twice are still reported when nothing is read again', () {
      final db = RoamDatabase.inMemory(
        root: encodeParts(assignParts(['org', 'p'], ['/o', '/p'])),
      );
      Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));
      final listing = {'a.org': 1, '@p/a2.org': 1};
      final first = indexer.updateIndex(db, listing, {
        'a.org': bytes(':PROPERTIES:\n:ID: a\n:END:\n#+title: A\n'),
        '@p/a2.org': bytes(':PROPERTIES:\n:ID: a\n:END:\n#+title: A2\n'),
      });
      expect(first.duplicateIds, {
        'a': ['a.org', '@p/a2.org'],
      });
      // A restart: unchanged files are not read.
      expect(indexer.updateIndex(db, listing, {}).duplicateIds, {
        'a': ['a.org', '@p/a2.org'],
      });
      // The second file loses the ID: no longer reported.
      final fixed = indexer.updateIndex(db, listing, {
        '@p/a2.org': bytes(':PROPERTIES:\n:ID: a2\n:END:\n#+title: A2\n'),
      });
      expect(fixed.duplicateIds, isEmpty);
    });
  });

  group('the files of a further folder', () {
    final part = assignParts(['org', 'org-private'], ['/a', '/b'])[1];

    test('the notes are those of roam/ or of the folder itself', () {
      final plain = partFiles(part, privateFolder, privateNotes());
      expect(plain.roamPrefix, '');
      expect(plain.files.keys, ['@org-private/p.org']);
      expect(plain.files['@org-private/p.org']!.path, '@org-private/p.org');
      expect(plain.dirs['@org-private'], privateFolder.uri);

      final withRoam = partFiles(part, privateFolder, [
        const FolderFile(path: 'roam', uri: 'content://r', isDirectory: true),
        const FolderFile(
          path: 'roam/sub',
          uri: 'content://s',
          isDirectory: true,
        ),
        const FolderFile(path: 'roam/sub/q.org', uri: 'content://q'),
        const FolderFile(path: 'other.org', uri: 'content://o'),
      ]);
      expect(withRoam.roamPrefix, 'roam/');
      expect(withRoam.files.keys, ['@org-private/sub/q.org']);
      expect(withRoam.dirs, {
        '@org-private': 'content://r',
        '@org-private/sub': 'content://s',
      });
    });

    test(
      'the same exclude rules: daily/, Syncthing files, conflict copies',
      () {
        final files = partFiles(part, privateFolder, [
          const FolderFile(path: 'daily/d.org', uri: 'content://1'),
          const FolderFile(path: 'n.org', uri: 'content://2'),
          const FolderFile(
            path: 'n.sync-conflict-20260101-000000-ABC.org',
            uri: 'content://3',
          ),
          const FolderFile(path: 'n.org~', uri: 'content://4'),
        ]);
        expect(files.files.keys, ['@org-private/n.org']);
        expect(files.conflicts, [
          '@org-private/n.sync-conflict-20260101-000000-ABC.org',
        ]);
      },
    );

    test('roots that would be the same are made different', () {
      expect(distinctRoots(['/a', '/b', '/a']), ['/a', '/b', '/a 2']);
    });
  });

  test('the Emacs folder of a further folder (#303, #334)', () {
    const settings = ViewSettings(
      emacsRoamDirectory: '/emacs/roam',
      emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
    );
    expect(
      settings.emacsRootOf('content://tree/org', first: true),
      '/emacs/roam',
    );
    expect(
      settings.emacsRootOf('content://tree/private', first: false),
      '/emacs/private',
    );
    expect(settings.emacsRootOf('content://tree/other', first: false), '');
  });

  group('new notes in a place (#330)', () {
    String note(String id) => ':PROPERTIES:\n:ID: $id\n:END:\n#+title: $id\n';

    testWidgets('a new note goes into a further folder\'s subfolder, made '
        'on the way, and is indexed there', (tester) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      final result = await lastWriter!.create(
        '@org-private/general/n.org',
        note('n'),
      );
      await tester.pumpAndSettle();
      expect(result, isA<Created>());
      expect((result as Created).path, '@org-private/general/n.org');
      // Into the second folder, not the first.
      expect(access.created, isEmpty);
      expect(access.createdPrivate.single, ('content://pdir/general', 'n.org'));
      expect(lastGraph!.value.nodes['n']?.file, '@org-private/general/n.org');
    });

    testWidgets('a new note goes into a subfolder of the first folder\'s '
        'roam/', (tester) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      final result = await lastWriter!.create('work/w.org', note('w'));
      await tester.pumpAndSettle();
      expect(result, isA<Created>());
      expect(access.created.single, ('content://dir/roam/work', 'w.org'));
      expect(access.createdPrivate, isEmpty);
      expect(lastGraph!.value.nodes['w']?.file, 'work/w.org');
    });

    testWidgets('a read-only further folder refuses a new note; choosing it '
        'again picks that folder', (tester) async {
      const readOnly = ChosenFolder(
        uri: 'content://tree/private',
        name: 'org-private',
        hasAccess: true,
      );
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [readOnly],
        privateFiles: privateNotes(),
        picked2: privateFolder,
      );
      await start(tester, access);
      expect(
        await lastWriter!.create('@org-private/n.org', note('n')),
        isA<NoWriteAccess>(),
      );
      expect(access.createdPrivate, isEmpty);
      await lastWriter!.allowWriting();
      await tester.pumpAndSettle();
      expect(access.regrantCalls, 1);
      expect(access.pickCalls, 0);
      expect(
        await lastWriter!.create('@org-private/n.org', note('n')),
        isA<Created>(),
      );
    });

    testWidgets('a path that leaves the folder\'s notes is refused', (
      tester,
    ) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      for (final path in ['@org-private/../x.org', '../x.org']) {
        expect(
          await lastWriter!.create(path, note('x')),
          isA<CreateFailed>(),
          reason: path,
        );
      }
      expect(access.created, isEmpty);
      expect(access.createdPrivate, isEmpty);
    });

    testWidgets('a place in a folder that is not read is refused, not made '
        'in the first folder (#342 review)', (tester) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: const [],
        privateFiles: privateNotes(),
      );
      await start(tester, access);
      expect(
        await lastWriter!.create('@org-private/general/n.org', note('n')),
        isA<CreateFailed>(),
      );
      expect(access.created, isEmpty);
      expect(
        access.files.where((f) => f.path.contains('@org-private')),
        isEmpty,
      );
    });

    testWidgets('places are added, tagged, made default and removed in '
        '"Folder and index"', (tester) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: [
          ...someFiles(),
          const FolderFile(
            path: 'roam/work',
            uri: 'content://rw',
            isDirectory: true,
          ),
        ],
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: [
          ...privateNotes(),
          const FolderFile(
            path: 'general',
            uri: 'content://pg',
            isDirectory: true,
          ),
        ],
      );
      final store = MemoryViewSettingsStore();
      await start(tester, access, viewSettings: store);
      await openFolderSheet(tester);
      expect(find.text('New notes go to roam/.'), findsOneWidget);

      Future<void> add(String dir) async {
        await tester.ensureVisible(
          find.byKey(const ValueKey('note-place-add')),
        );
        await tester.tap(find.byKey(const ValueKey('note-place-add')));
        await tester.pumpAndSettle();
        // daily/ of the second folder is not offered.
        expect(
          find.byKey(const ValueKey('note-place-choice-@org-private/daily')),
          findsNothing,
        );
        await tester.tap(find.byKey(ValueKey('note-place-choice-$dir')));
        await tester.pumpAndSettle();
      }

      await add('work');
      await add('@org-private/general');
      expect(store.settings.notePlaces, const [
        NotePlace('work'),
        NotePlace('@org-private/general'),
      ]);

      await tester.ensureVisible(
        find.byKey(const ValueKey('note-place-tags-work')),
      );
      await tester.tap(find.byKey(const ValueKey('note-place-tags-work')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-place-tags-field')),
        ':internal:',
      );
      await tester.tap(find.byKey(const ValueKey('note-place-tags-save')));
      await tester.pumpAndSettle();
      expect(
        store.settings.notePlaces.first,
        const NotePlace('work', ['internal']),
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('note-place-default-@org-private/general')),
      );
      await tester.tap(
        find.byKey(const ValueKey('note-place-default-@org-private/general')),
      );
      await tester.pumpAndSettle();
      expect(store.settings.notePlaces.first.path, '@org-private/general');
      expect(lastWriter!.placeFor(null)?.path, '@org-private/general');

      await tester.ensureVisible(
        find.byKey(const ValueKey('note-place-remove-work')),
      );
      await tester.tap(find.byKey(const ValueKey('note-place-remove-work')));
      await tester.pumpAndSettle();
      expect(store.settings.notePlaces, const [
        NotePlace('@org-private/general'),
      ]);
    });

    testWidgets('the writer has the places set on this device', (tester) async {
      final access = FakeTwoFolders(
        saved: writableOrg,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      const places = [
        NotePlace('', ['internal']),
        NotePlace('@org-private/general'),
        NotePlace('@org-private/private', ['private']),
      ];
      await start(
        tester,
        access,
        viewSettings: MemoryViewSettingsStore(
          ViewSettings.withDefaults().copyWith(notePlaces: places),
        ),
      );
      expect(lastWriter!.places(), places);
      expect(lastWriter!.placeFor('@org-private/private/p.org'), places[2]);
      expect(lastWriter!.placeFor('a.org'), places[0]);
      expect(lastWriter!.placeFor(null), places[0]);
    });
  });
}

/// The owner of the text not saved in the test that needs one.
final _editor = Object();

/// A folder access whose picker for a further folder gives one inside the
/// first folder, as `FolderAccess.kt` and `DesktopFolderAccess` refuse it.
class _RefusingFolders extends FakeTwoFolders {
  _RefusingFolders({super.saved, super.files, super.texts});

  @override
  Future<ChosenFolder?> addFolder() async {
    addCalls++;
    throw PlatformException(
      code: 'overlaps',
      message:
          'private is inside org or contains it. Choose folders that '
          'are not inside each other.',
    );
  }
}

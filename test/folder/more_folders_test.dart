import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/folder/folder_access.dart';
import 'package:roam_graph_mobile/graph/notes_parts.dart';
import 'package:roam_graph_mobile/folder/more_parts.dart';
import 'package:roam_graph_mobile/folder/org_files.dart';
import 'package:roam_graph_mobile/settings/view_settings.dart';

import '../widget_test.dart';

const privateFolder = ChosenFolder(
    uri: 'content://tree/private',
    name: 'org-private',
    hasAccess: true,
    canWrite: true);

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

  @override
  Future<List<FolderFile>> listFiles(ChosenFolder folder) {
    if (folder.uri == privateFolder.uri) return Future.value(privateFiles);
    return super.listFiles(folder);
  }

  @override
  Future<List<ChosenFolder>> savedMoreFolders() async => more;

  @override
  Future<ChosenFolder?> addFolder() async {
    final added = picked2;
    if (added != null) more = [...more, added];
    return added;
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
  '@org-private/p.org': ':PROPERTIES:\n:ID: p\n:END:\n#+title: P\n'
      '[[id:a][to a]]\n',
};

void main() {
  group('further notes folders (#334)', () {
    test('one folder is its own URI, as before; several are one line', () {
      expect(foldersKey(['content://tree/org']), 'content://tree/org');
      expect(foldersKey(['a', 'b']), '["a","b"]');
    });

    testWidgets('the notes of both folders are in one graph, a link crosses',
        (tester) async {
      final access = FakeTwoFolders(
        saved: org,
        files: someFiles(),
        texts: {...someTexts, ...privateTexts},
        more: [privateFolder],
        privateFiles: privateNotes(),
      );
      final index = await start(tester, access);

      // a, b and p; the journal of the second folder stays out.
      expect(index.db.storedFiles().keys,
          unorderedEquals(['a.org', 'b.org', '@org-private/p.org']));
      final graph = lastGraph!.value;
      expect(graph.nodes.containsKey('p'), isTrue);
      expect(graph.partOf('@org-private/p.org')!.name, 'org-private');
      expect(graph.partOf('a.org')!.name, 'org');
      // p links to a: found across the folders, and not dangling.
      expect(graph.links.any((l) => l.source == 'p' && l.dest == 'a'), isTrue);
      expect(graph.danglingLinks.where((l) => l.source == 'p'), isEmpty);
      // The Emacs paths of the folders: not set, so each folder's own.
      expect(index.db.parts.map((p) => p.root),
          ['/notes/org/roam', '/notes/org-private']);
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
        viewSettings: MemoryViewSettingsStore(const ViewSettings(
          emacsRoamDirectory: '/emacs/org/roam',
          emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
        )),
      );
      expect(index.db.parts.map((p) => p.root),
          ['/emacs/org/roam', '/emacs/private']);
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
      expect(graph.duplicateIds['a'],
          unorderedEquals(['a.org', '@org-private/p.org']));
    });

    testWidgets('a folder added later is scanned, and removed again',
        (tester) async {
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
      expect(index.db.storedFiles().keys,
          unorderedEquals(['a.org', 'b.org', '@org-private/p.org']));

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
              uri: 'content://tree/gone', name: 'gone', hasAccess: false),
        ],
      );
      final index = await start(tester, access);
      expect(index.db.storedFiles().keys, unorderedEquals(['a.org', 'b.org']));
      await openFolderSheet(tester);
      expect(find.textContaining('Not read: gone'), findsOneWidget);
    });
  });

  group('the files of a further folder', () {
    final part =
        assignParts(['org', 'org-private'], ['/a', '/b'])[1];

    test('the notes are those of roam/ or of the folder itself', () {
      final plain = partFiles(part, privateFolder, privateNotes());
      expect(plain.roamPrefix, '');
      expect(plain.files.keys, ['@org-private/p.org']);
      expect(plain.files['@org-private/p.org']!.path, '@org-private/p.org');
      expect(plain.dirs['@org-private'], privateFolder.uri);

      final withRoam = partFiles(part, privateFolder, [
        const FolderFile(path: 'roam', uri: 'content://r', isDirectory: true),
        const FolderFile(path: 'roam/sub', uri: 'content://s', isDirectory: true),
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

    test('the same exclude rules: daily/, Syncthing files, conflict copies',
        () {
      final files = partFiles(part, privateFolder, [
        const FolderFile(path: 'daily/d.org', uri: 'content://1'),
        const FolderFile(path: 'n.org', uri: 'content://2'),
        const FolderFile(
            path: 'n.sync-conflict-20260101-000000-ABC.org', uri: 'content://3'),
        const FolderFile(path: 'n.org~', uri: 'content://4'),
      ]);
      expect(files.files.keys, ['@org-private/n.org']);
      expect(files.conflicts,
          ['@org-private/n.sync-conflict-20260101-000000-ABC.org']);
    });

    test('roots that would be the same are made different', () {
      expect(distinctRoots(['/a', '/b', '/a']), ['/a', '/b', '/a 2']);
    });
  });

  test('the Emacs folder of a further folder (#303, #334)', () {
    const settings = ViewSettings(
      emacsRoamDirectory: '/emacs/roam',
      emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
    );
    expect(settings.emacsRootOf('content://tree/org', first: true),
        '/emacs/roam');
    expect(settings.emacsRootOf('content://tree/private', first: false),
        '/emacs/private');
    expect(settings.emacsRootOf('content://tree/other', first: false), '');
  });
}

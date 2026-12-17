import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/graph/elisp.dart';
import 'package:roam_graph_mobile/graph/indexer.dart';
import 'package:roam_graph_mobile/graph/notes_parts.dart';
import 'package:roam_graph_mobile/graph/org_roam_parser.dart';
import 'package:roam_graph_mobile/graph/roam_db.dart';

Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));

String note(String id, String title, [String body = '']) =>
    ':PROPERTIES:\n:ID: $id\n:END:\n#+title: $title\n$body';

/// The absolute paths in the database's `files` table.
List<String> storedFiles(RoamDatabase db) => [
      for (final row in db.dumpTables()['files']!)
        decodeElispString(row[0]! as String),
    ]..sort();

void main() {
  group('parts (#334)', () {
    test('the first part has no prefix; the others get @name/', () {
      final parts = assignParts(
          ['roam', 'org-private', 'roam'], ['/w/roam', '/p', '/q']);
      expect(parts[0].prefix, '');
      expect(parts[1].prefix, '@org-private/');
      // The same name twice stays two parts.
      expect(parts[2].prefix, '@roam/');
      expect(assignParts(['a', 'x/y', 'x_y'], ['/a', '/b', '/c'])
          .map((p) => p.prefix)
          .toList(), ['', '@x_y/', '@x_y 2/']);
    });

    test('a path belongs to the part whose prefix it has, else the first',
        () {
      final parts = assignParts(['work', 'private'], ['/w', '/p']);
      expect(partOfPath(parts, 'a.org')!.name, 'work');
      expect(partOfPath(parts, 'sub/a.org')!.name, 'work');
      expect(partOfPath(parts, '@private/a.org')!.name, 'private');
      expect(partOfPath(const [], 'a.org'), isNull);
    });

    test('one part is its plain root; several are one line and come back',
        () {
      final one = assignParts(['roam'], ['/w/roam']);
      expect(encodeParts(one), '/w/roam');
      expect(decodeParts('/w/roam').single.root, '/w/roam');
      final two = assignParts(['work', 'private'], ['/w', '/p']);
      final spec = encodeParts(two);
      expect(spec.contains('\n'), isFalse);
      expect(decodeParts(spec), two);
      // What is not a list of parts is a plain root.
      expect(decodeParts('parts:{').single.root, 'parts:{');
    });
  });

  group('two folders in one graph (#334)', () {
    late RoamDatabase db;
    final parts = assignParts(
        ['work', 'private'], ['/emacs/work/roam', '/emacs/private']);

    setUp(() => db = RoamDatabase.inMemory(root: encodeParts(parts)));
    tearDown(() => db.close());

    test('notes of both folders are indexed into one database', () {
      final graph = updateIndex(db, {
        'a.org': 1,
        '@private/p.org': 1,
      }, {
        'a.org': bytes(note('a', 'Work A')),
        '@private/p.org': bytes(note('p', 'Private P')),
      });
      expect(graph.nodes.keys, {'a', 'p'});
      expect(graph.files, ['@private/p.org', 'a.org']);
      // Each file is stored below its own folder's root.
      expect(storedFiles(db),
          ['/emacs/private/p.org', '/emacs/work/roam/a.org']);
    });

    test('each note knows its part', () {
      final graph = updateIndex(db, {
        'a.org': 1,
        'sub/b.org': 1,
        '@private/p.org': 1,
      }, {
        'a.org': bytes(note('a', 'A')),
        'sub/b.org': bytes(note('b', 'B')),
        '@private/p.org': bytes(note('p', 'P')),
      });
      expect(graph.parts, parts);
      expect(graph.partOf(graph.nodes['a']!.file)!.name, 'work');
      expect(graph.partOf(graph.nodes['b']!.file)!.name, 'work');
      expect(graph.partOf(graph.nodes['p']!.file)!.name, 'private');
    });

    test('an id: link resolves across folders, both ways', () {
      final graph = updateIndex(db, {
        'a.org': 1,
        '@private/p.org': 1,
      }, {
        'a.org': bytes(note('a', 'A', '[[id:p][to private]]\n')),
        '@private/p.org': bytes(note('p', 'P', '[[id:a][to work]]\n')),
      });
      expect(graph.danglingLinks, isEmpty);
      expect({for (final l in graph.links) '${l.source}>${l.dest}'},
          {'a>p', 'p>a'});
      expect(graph.partOf(graph.nodes['a']!.file)!.name, 'work');
      expect(graph.partOf(graph.nodes['p']!.file)!.name, 'private');
    });

    test('an id found in two folders is reported, not merged', () {
      final graph = updateIndex(db, {
        'a.org': 1,
        '@private/p.org': 1,
      }, {
        'a.org': bytes(note('same', 'In work')),
        '@private/p.org': bytes(note('same', 'In private')),
      });
      expect(graph.duplicateIds.keys, ['same']);
      expect(graph.duplicateIds['same'], unorderedEquals(
          ['a.org', '@private/p.org']));
      // The database keeps one node, as org-roam does.
      expect(graph.nodes.length, 1);
    });

    test('a file name used in both folders is two notes', () {
      final graph = updateIndex(db, {
        'same.org': 1,
        '@private/same.org': 1,
      }, {
        'same.org': bytes(note('w', 'W')),
        '@private/same.org': bytes(note('p', 'P')),
      });
      expect(graph.nodes.keys, {'w', 'p'});
      expect(graph.duplicateIds, isEmpty);
      expect(storedFiles(db),
          ['/emacs/private/same.org', '/emacs/work/roam/same.org']);
    });

    test('a changed note is read again by its own path', () {
      updateIndex(db, {'@private/p.org': 1},
          {'@private/p.org': bytes(note('p', 'P'))});
      expect(filesToRead(db, {'@private/p.org': 1}), isEmpty);
      expect(filesToRead(db, {'@private/p.org': 2}), ['@private/p.org']);
      final graph = updateIndex(db, {'@private/p.org': 2},
          {'@private/p.org': bytes(note('p', 'Renamed'))});
      expect(graph.nodes['p']!.title, 'Renamed');
    });

    test('the Emacs path of each folder is the root of its files', () {
      // The same two folders with other Emacs paths: another database root,
      // and every file below the root of its own folder.
      final other = assignParts(['work', 'private'],
          ['/laptop/org/roam', '/laptop/org-private']);
      final db2 = RoamDatabase.inMemory(root: encodeParts(other));
      addTearDown(db2.close);
      updateIndex(db2, {
        'a.org': 1,
        '@private/p.org': 1,
      }, {
        'a.org': bytes(note('a', 'A')),
        '@private/p.org': bytes(note('p', 'P')),
      });
      expect(storedFiles(db2),
          ['/laptop/org-private/p.org', '/laptop/org/roam/a.org']);
    });

    test('the FILE property of a note is its absolute path in its folder',
        () {
      // The file is read with its path in the app, and the absolute path
      // the index gives it: below the root of its own folder.
      final file = parseRoamFile('@private/p.org', note('p', 'P'),
          absolute: db.absolutePath('@private/p.org'));
      expect(file.path, '@private/p.org');
      expect(file.nodes.single.properties, contains('/emacs/private/p.org'));
      expect(file.nodes.single.properties, isNot(contains('@private')));
    });
  });
}

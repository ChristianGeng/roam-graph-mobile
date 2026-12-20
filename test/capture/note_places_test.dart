import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roam_graph_mobile/capture/capture_screen.dart';
import 'package:roam_graph_mobile/capture/note_places.dart';
import 'package:roam_graph_mobile/folder/note_places_section.dart';
import 'package:roam_graph_mobile/graph/org_roam_parser.dart';
import 'package:roam_graph_mobile/graph/roam_graph.dart';
import 'package:roam_graph_mobile/settings/view_settings.dart';

const places = [
  NotePlace('', ['internal']),
  NotePlace('@other/general'),
  NotePlace('@other/private', ['private']),
];

/// A writer that keeps what it is given to write.
NoteWriter recordingWriter(
  Map<String, String> written, {
  List<NotePlace> places = places,
}) => NoteWriter(
  create: (path, text) async {
    written[path] = text;
    return Created(path);
  },
  createFile: (path, bytes) async {
    written[path] = '<${bytes.length} bytes>';
    return Created(path);
  },
  allowWriting: () async {},
  places: () => places,
);

/// A graph with a work note and a private one.
RoamGraph twoParts() => RoamGraph.fromFiles([
  parseRoamFile('w.org', ':PROPERTIES:\n:ID: w\n:END:\n#+title: W\n'),
  parseRoamFile(
    '@other/private/p.org',
    ':PROPERTIES:\n:ID: p\n:END:\n#+title: P\n',
  ),
]);

Future<void> openCapture(
  WidgetTester tester,
  NoteWriter writer, {
  ({String id, String title})? linkTo,
  bool linkByDefault = true,
  KeptRecording? recording,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: CaptureScreen(
        writer: writer,
        graph: twoParts(),
        linkTo: linkTo,
        linkByDefault: linkByDefault,
        recording: recording,
        now: () => DateTime(2026, 12, 20, 12),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester, String title) async {
  await tester.enterText(find.byKey(const ValueKey('capture-title')), title);
  await tester.pump();
  await tester.tap(find.byTooltip('Save'));
  await tester.pumpAndSettle();
}

void main() {
  group('places for new notes (#330)', () {
    test('paths are cleaned; leaving the notes or a late @ is refused', () {
      expect(cleanPlacePath(' /work//ideas/ '), 'work/ideas');
      expect(cleanPlacePath('./'), '');
      expect(cleanPlacePath('@other/general'), '@other/general');
      expect(cleanPlacePath('a/../b'), isNull);
      expect(cleanPlacePath('a/@other'), isNull);
      expect(cleanPlacePath(r'a\b'), isNull);
      expect(cleanPlacePath('c:/x'), isNull);
    });

    test('tags are split on spaces, commas and colons, each once', () {
      expect(cleanTags(' :internal: work, internal'), ['internal', 'work']);
      expect(mergeTags(['a', 'b'], ['b', 'c']), ['a', 'b', 'c']);
    });

    test('a note\'s place: the closest that holds it, else the default', () {
      expect(notePlaceFor(const [], 'a.org'), isNull);
      expect(notePlaceFor(places, '@other/private/sub/p.org'), places[2]);
      expect(notePlaceFor(places, '@other/general/g.org'), places[1]);
      expect(notePlaceFor(places, 'sub/w.org'), places[0]);
      // roam/ does not hold a further folder's notes: the default then.
      const noPart = [NotePlace('inbox'), NotePlace('')];
      expect(notePlaceFor(noPart, '@other/x.org'), noPart[0]);
      expect(notePlaceFor(noPart, 'x.org'), noPart[1]);
      expect(notePlaceFor(places, null), places[0]);
      expect(places[1].fileOf('n.org'), '@other/general/n.org');
      expect(places[0].fileOf('n.org'), 'n.org');
      expect(places[0].label, 'roam/');
    });

    test('the setting is saved and read again; bad entries are dropped', () {
      final settings = ViewSettings.withDefaults().copyWith(notePlaces: places);
      final again = ViewSettings.fromJson(settings.toJson());
      expect(again.notePlaces, places);
      expect(again, settings);
      expect(
        ViewSettings.withDefaults().toJson().containsKey('notePlaces'),
        isFalse,
      );
      final read = ViewSettings.fromJson({
        'notePlaces': [
          {
            'path': 'a',
            'tags': [':x:', 'y,y'],
          },
          {'path': '../out'},
          {
            'path': 'a',
            'tags': ['other'],
          },
          'not a place',
        ],
      });
      expect(read.notePlaces, [
        const NotePlace('a', ['x', 'y']),
      ]);
    });

    test('the folders offered as places: hidden ones and daily/ left out', () {
      expect(
        placeDirectories(
          roamPrefix: 'roam/',
          firstDirs: [
            '',
            'roam',
            'roam/work',
            'roam/daily',
            'roam/.x',
            // A place would not keep these (#342 review).
            'roam/a:b',
            'roam/work/@x',
            'journal',
          ],
          furtherDirs: [
            ['@other', '@other/general', '@other/daily', '@other/.git'],
          ],
        ),
        ['', 'work', '@other', '@other/general'],
      );
    });

    testWidgets('no places: no choice, the note goes to roam/ as before', (
      tester,
    ) async {
      final written = <String, String>{};
      await openCapture(tester, recordingWriter(written, places: const []));
      expect(find.byKey(const ValueKey('capture-place')), findsNothing);
      await save(tester, 'Plain');
      expect(written.keys.single, '20261220120000-plain.org');
      expect(written.values.single, isNot(contains('#+filetags')));
    });

    testWidgets('the default place, with its tags merged into the user\'s', (
      tester,
    ) async {
      final written = <String, String>{};
      await openCapture(tester, recordingWriter(written));
      expect(find.text('roam/  :internal:'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('capture-tags')),
        'idea, internal',
      );
      await save(tester, 'Work idea');
      expect(written.keys.single, '20261220120000-work_idea.org');
      expect(written.values.single, contains('#+filetags: :idea:internal:\n'));
    });

    testWidgets('from a private note, its place is chosen at first', (
      tester,
    ) async {
      final written = <String, String>{};
      await openCapture(
        tester,
        recordingWriter(written),
        linkTo: (id: 'p', title: 'P'),
      );
      expect(find.text('@other/private/  :private:'), findsOneWidget);
      await save(tester, 'Secret');
      expect(written.keys.single, '@other/private/20261220120000-secret.org');
      expect(written.values.single, contains('#+filetags: :private:\n'));
    });

    testWidgets('a place picked in the list is used', (tester) async {
      final written = <String, String>{};
      await openCapture(tester, recordingWriter(written));
      await tester.tap(find.byKey(const ValueKey('capture-place')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('@other/general/').last);
      await tester.pumpAndSettle();
      await save(tester, 'General');
      expect(written.keys.single, '@other/general/20261220120000-general.org');
      expect(written.values.single, isNot(contains('#+filetags')));
    });

    testWidgets('a shared text that does not link by default goes to the '
        'default place', (tester) async {
      final written = <String, String>{};
      await openCapture(
        tester,
        recordingWriter(written),
        linkTo: (id: 'p', title: 'P'),
        linkByDefault: false,
      );
      await save(tester, 'Shared');
      expect(written.keys.single, '20261220120000-shared.org');
    });

    testWidgets('a kept recording goes next to the note, linked by its name', (
      tester,
    ) async {
      final written = <String, String>{};
      await openCapture(
        tester,
        recordingWriter(written),
        linkTo: (id: 'p', title: 'P'),
        recording: KeptRecording(
          extension: 'm4a',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('capture-keep-recording')));
      await tester.pump();
      await save(tester, 'Memo');
      expect(written.keys, [
        '@other/private/20261220120000-memo.m4a',
        '@other/private/20261220120000-memo.org',
      ]);
      expect(
        written['@other/private/20261220120000-memo.org'],
        contains('[[file:20261220120000-memo.m4a][Recording]]'),
      );
    });

    testWidgets('after the recording is written, the place cannot change '
        '(#342 review)', (tester) async {
      final written = <String, String>{};
      var first = true;
      final writer = NoteWriter(
        create: (path, text) async {
          if (first) {
            first = false;
            return const FileExists();
          }
          written[path] = text;
          return Created(path);
        },
        createFile: (path, bytes) async {
          written[path] = '<${bytes.length} bytes>';
          return Created(path);
        },
        allowWriting: () async {},
        places: () => places,
      );
      await openCapture(
        tester,
        writer,
        linkTo: (id: 'p', title: 'P'),
        recording: KeptRecording(
          extension: 'm4a',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('capture-keep-recording')));
      await tester.pump();
      await save(tester, 'Memo');
      // The note was not written, the recording was: the place is fixed.
      expect(written.keys, ['@other/private/20261220120000-memo.m4a']);
      final field = tester.widget<DropdownButtonFormField<NotePlace>>(
        find.byType(DropdownButtonFormField<NotePlace>),
      );
      expect(field.onChanged, isNull);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/settings/view_settings.dart';

void main() {
  group('the Emacs folder of each notes folder (#334)', () {
    test('settings saved before several folders migrate without a step', () {
      // The old file has the one value; it stays the first folder's.
      final old = ViewSettings.fromJson({'emacsRoamDirectory': '/emacs/roam'});
      expect(old.emacsRoamDirectory, '/emacs/roam');
      expect(old.emacsRoamDirectories, isEmpty);
      expect(old.emacsRootOf('content://tree/org', first: true),
          '/emacs/roam');
      expect(old.emacsRootOf('content://tree/private', first: false), '');
      // Written again, a setting without further folders has no new key.
      expect(old.toJson().containsKey('emacsRoamDirectories'), isFalse);
    });

    test('the values of further folders are saved and read back', () {
      const settings = ViewSettings(
        emacsRoamDirectory: '/emacs/roam',
        emacsRoamDirectories: {'content://tree/private': '/emacs/private'},
      );
      final back = ViewSettings.fromJson(settings.toJson());
      expect(back.emacsRoamDirectories,
          {'content://tree/private': '/emacs/private'});
      expect(back, settings);
      expect(back.hashCode, settings.hashCode);
      expect(
          back.copyWith(emacsRoamDirectories: const {}) == settings, isFalse);
    });

    test('a bad saved value is dropped, as for the first folder', () {
      final settings = ViewSettings.fromJson({
        'emacsRoamDirectories': {
          'a': '/emacs/a/',
          'b': 3,
          'c': '/x\n/y',
          'd': '  ',
        },
      });
      expect(settings.emacsRoamDirectories, {'a': '/emacs/a'});
      expect(ViewSettings.fromJson({'emacsRoamDirectories': 'x'})
              .emacsRoamDirectories,
          isEmpty);
    });
  });
}

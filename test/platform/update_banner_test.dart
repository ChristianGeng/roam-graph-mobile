import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/platform/update_check.dart';
import 'package:roam_graph_mobile/platform/update_notification.dart';

GitHubRelease _release() => GitHubRelease(
  tagName: 'v9.9.9',
  name: '9.9.9',
  body: '',
  htmlUrl: 'https://example.org/releases/v9.9.9',
  publishedAt: DateTime(2026, 12, 20),
  isPrerelease: false,
  isDraft: false,
);

/// A screen like the AI chat: a list, and an input field at the bottom.
Widget _chatLike({required VoidCallback onView}) => MaterialApp(
  home: Scaffold(
    appBar: AppBar(title: const Text('Chat')),
    body: Builder(
      builder: (context) => Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                TextButton(
                  key: const ValueKey('show'),
                  onPressed: () => showUpdateBanner(
                    ScaffoldMessenger.of(context),
                    _release(),
                    onView: onView,
                  ),
                  child: const Text('show'),
                ),
              ],
            ),
          ),
          const TextField(key: ValueKey('input')),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('the update notice leaves the input field at the bottom free '
      '(#340)', (tester) async {
    await tester.pumpWidget(_chatLike(onView: () {}));
    await tester.tap(find.byKey(const ValueKey('show')));
    await tester.pumpAndSettle();

    final banner = find.byKey(const ValueKey('update-banner'));
    expect(banner, findsOneWidget);
    expect(find.text('Update available: 9.9.9'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    final input = tester.getRect(find.byKey(const ValueKey('input')));
    expect(tester.getRect(banner).overlaps(input), isFalse);
    expect(tester.getRect(banner).top, lessThan(input.top));
    // The field still takes a tap and text while the notice is shown.
    await tester.tap(find.byKey(const ValueKey('input')));
    await tester.enterText(find.byKey(const ValueKey('input')), 'hello');
    expect(find.text('hello'), findsOneWidget);

    // It stays a while without covering anything, then closes by itself,
    // so on a short screen it never crowds out the input for long.
    await tester.pump(updateBannerTime - const Duration(seconds: 1));
    expect(banner, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });

  testWidgets('"Later" hides the notice', (tester) async {
    var viewed = 0;
    await tester.pumpWidget(_chatLike(onView: () => viewed++));
    await tester.tap(find.byKey(const ValueKey('show')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('update-banner-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('update-banner')), findsNothing);
    expect(viewed, 0);
  });

  testWidgets('"View" opens the release and hides the notice', (tester) async {
    var viewed = 0;
    await tester.pumpWidget(_chatLike(onView: () => viewed++));
    await tester.tap(find.byKey(const ValueKey('show')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('update-banner-view')));
    await tester.pumpAndSettle();
    expect(viewed, 1);
    expect(find.byKey(const ValueKey('update-banner')), findsNothing);
  });

  testWidgets('a second notice replaces the first', (tester) async {
    await tester.pumpWidget(_chatLike(onView: () {}));
    await tester.tap(find.byKey(const ValueKey('show')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('show')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('update-banner')), findsOneWidget);
    // The first banner's timer is gone: the second one stays its full time.
    await tester.pump(updateBannerTime - const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('update-banner')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });
}

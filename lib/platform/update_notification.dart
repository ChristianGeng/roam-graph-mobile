/// The one update checker of the app, shared by the start screen and the
/// About page, and the widget that checks for updates on start (#247).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'update_check.dart';

/// Gives the app's single [UpdateChecker] to the screens below it.
class UpdateCheckerScope extends InheritedWidget {
  const UpdateCheckerScope({
    super.key,
    required this.checker,
    required super.child,
  });

  final UpdateChecker checker;

  /// The checker of the app, or null outside a [UpdateCheckerScope].
  static UpdateChecker? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UpdateCheckerScope>()?.checker;

  @override
  bool updateShouldNotify(UpdateCheckerScope oldWidget) =>
      checker != oldWidget.checker;
}

/// Checks for updates on start and shows a notice when one is available.
///
/// Place near the root of the app, inside an [UpdateCheckerScope]. Waits
/// for [loaded] (the settings) before checking, so a saved opt-out
/// applies; the checker itself re-reads the settings anyway.
class UpdateCheckerWidget extends StatefulWidget {
  const UpdateCheckerWidget({
    super.key,
    required this.checker,
    required this.child,
    this.onUpdateAvailable,
    this.loaded,
  });

  final UpdateChecker checker;
  final Widget child;
  final ValueChanged<GitHubRelease>? onUpdateAvailable;
  final Future<void>? loaded;

  @override
  State<UpdateCheckerWidget> createState() => _UpdateCheckerWidgetState();
}

class _UpdateCheckerWidgetState extends State<UpdateCheckerWidget> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded ?? Future.value();
    loaded.then((_) {
      if (mounted) _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates() async {
    if (_checked) return;
    _checked = true;
    final result = await widget.checker.checkForUpdates();
    if (result.available && result.release != null && mounted) {
      final release = result.release!;
      final onUpdateAvailable = widget.onUpdateAvailable;
      if (onUpdateAvailable != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) onUpdateAvailable(release);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shows that [release] is available, as a banner at the top of the current
/// screen with "View" and "Later" (#340).
///
/// A banner pushes the screen's content down instead of covering it. The
/// earlier snack bar sat at the bottom and, having an action, never timed
/// out (Flutter's `SnackBar.persist` defaults to true then), so it covered
/// the chat's input field until it was dismissed. "Later" hides the banner;
/// the next start checks again, and the About page keeps the status. The
/// banner also closes by itself after [updateBannerTime], so on a short
/// screen with the keyboard open it never crowds out the input for long.
void showUpdateBanner(
  ScaffoldMessengerState messenger,
  GitHubRelease release, {
  required VoidCallback onView,
}) {
  messenger.hideCurrentMaterialBanner();
  final controller = messenger.showMaterialBanner(
    MaterialBanner(
      key: const ValueKey('update-banner'),
      content: Text('Update available: ${release.name}'),
      leading: const Icon(Icons.system_update_alt),
      actions: [
        TextButton(
          key: const ValueKey('update-banner-later'),
          onPressed: messenger.hideCurrentMaterialBanner,
          child: const Text('Later'),
        ),
        TextButton(
          key: const ValueKey('update-banner-view'),
          onPressed: () {
            messenger.hideCurrentMaterialBanner();
            onView();
          },
          child: const Text('View'),
        ),
      ],
    ),
  );
  final timer = Timer(updateBannerTime, controller.close);
  // Answered or replaced earlier: the timer must not close another banner.
  controller.closed.then((_) => timer.cancel());
}

/// How long the update banner stays when it is not answered (#341).
const updateBannerTime = Duration(seconds: 30);

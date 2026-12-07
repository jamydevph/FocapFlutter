import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/widgets/focap_notice_dialog.dart';
import 'package:focapflutter/core/widgets/route_placeholder.dart';
import 'package:focapflutter/ui/settings/settings_view_model.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const offlineTitle = "You're offline";
  static const offlineMessage =
      'Connect to the internet or Wi-Fi to log out. '
      'Your sessions need to be saved first.';
  static const sessionTitle = 'End your focus session first';
  static const sessionMessage =
      "You can't log out or delete your account during a session. "
      'End the session, then try again.';
  static const saveFailedMessage =
      "Couldn't save your sessions, so you're still logged in. Try again.";
  static const failedMessage = "Couldn't log out. Try again.";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggingOut = ref.watch(settingsViewModelProvider);
    return RoutePlaceholder(
      title: 'Settings',
      path: AppRoutes.settings,
      links: [
        RouteLink(
          'Edit → Edit profile',
          () => context.push(AppRoutes.editProfile),
        ),
        RouteLink(
          'Accessibility → Permission',
          () => context.go(AppRoutes.permissions),
        ),
        RouteLink(
          loggingOut ? 'Logging out…' : 'Log out',
          () => _logOut(context, ref),
        ),
        if (kDebugMode)
          RouteLink('Debug tools', () => context.push(AppRoutes.debug)),
      ],
    );
  }

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(settingsViewModelProvider.notifier).logOut();
    if (!context.mounted) return;
    switch (result) {
      case LogoutResult.offline:
        await showFocapNotice(
          context,
          title: offlineTitle,
          message: offlineMessage,
        );
      case LogoutResult.sessionRunning:
        await showFocapNotice(
          context,
          title: sessionTitle,
          message: sessionMessage,
        );
      case LogoutResult.saveFailed:
        _showError(context, saveFailedMessage);
      case LogoutResult.failed:
        _showError(context, failedMessage);
      case LogoutResult.loggedOut || null:
        break;
    }
  }

  void _showError(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
}

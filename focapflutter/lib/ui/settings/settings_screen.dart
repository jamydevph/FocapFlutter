import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/permissions/accessibility_status.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/theme/theme_mode_provider.dart';
import 'package:focapflutter/core/widgets/focap_notice_dialog.dart';
import 'package:focapflutter/data/repositories/account_deletion_repository.dart';
import 'package:focapflutter/ui/auth/widgets/auth_layout.dart';
import 'package:focapflutter/ui/settings/delete_account_sheet.dart';
import 'package:focapflutter/ui/settings/settings_view_model.dart';
import 'package:focapflutter/ui/settings/settings_widgets.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const offlineTitle = "You're offline";
  static const offlineMessage =
      'Connect to the internet or Wi-Fi to log out. '
      'Your sessions need to be saved first.';
  static const deleteOfflineMessage =
      'Connect to the internet or Wi-Fi to delete your account.';
  static const sessionTitle = 'End your focus session first';
  static const sessionMessage =
      "You can't log out or delete your account during a session. "
      'End the session, then try again.';
  static const saveFailedMessage =
      "Couldn't save your sessions, so you're still logged in. Try again.";
  static const failedMessage = "Couldn't log out. Try again.";
  static const deleteFailedMessage =
      "Couldn't delete your account. You're still logged in. Try again.";
  static const privacyMessage = "Couldn't open the privacy policy.";
  static const openFailedMessage = "Couldn't open Android settings.";
  static const footer =
      'Focap is a self-control tool. You can always end a session early.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final insets = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = AuthLayout.sideFor(
      width - insets.left - insets.right,
      AuthLayout.sideMargin,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: ColoredBox(
        color: colors.bg,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                insets.left + side,
                insets.top + 28,
                insets.right + side,
                insets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Settings',
                      style: FocapText.titleSmall.copyWith(
                        fontSize: 28,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SettingsAccountCard(
                    card: ref.watch(accountCardProvider),
                    onEdit: () => context.push(AppRoutes.editProfile),
                  ),
                  const SizedBox(height: 16),
                  _Preferences(
                    onError: (message) => _showError(context, message),
                  ),
                  const SizedBox(height: 16),
                  _Actions(
                    onPrivacy: () => _openPrivacyPolicy(context, ref),
                    onLogOut: () => _logOut(context, ref),
                    onDelete: () => _deleteAccount(context, ref),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    footer,
                    style: FocapText.label.copyWith(
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                      color: colors.soft,
                    ),
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 16),
                    SettingsCard(
                      children: [
                        SettingsActionRow(
                          label: 'Debug tools',
                          icon: Icons.bug_report_outlined,
                          divider: false,
                          onTap: () => context.push(AppRoutes.debug),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: insets.top,
              child: ColoredBox(color: colors.bg),
            ),
          ],
        ),
      ),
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

  Future<void> _openPrivacyPolicy(BuildContext context, WidgetRef ref) async {
    final opened = await ref
        .read(settingsViewModelProvider.notifier)
        .openPrivacyPolicy();
    if (!opened && context.mounted) _showError(context, privacyMessage);
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final viewModel = ref.read(deleteAccountViewModelProvider.notifier);
    if (viewModel.deleting) return;
    final check = await viewModel.check();
    if (!context.mounted) return;
    switch (check) {
      case DeleteCheck.sessionRunning:
        await showFocapNotice(
          context,
          title: sessionTitle,
          message: sessionMessage,
        );
        return;
      case DeleteCheck.offline:
        await _showDeleteOffline(context);
        return;
      case DeleteCheck.signedOut:
        return;
      case DeleteCheck.allowed:
        break;
    }
    if (!context.mounted) return;
    final outcome = await showDeleteAccountSheet(context);
    if (!context.mounted) return;
    switch (outcome) {
      case DeleteOutcome.offline:
        await _showDeleteOffline(context);
      case DeleteOutcome.sessionRunning:
        await showFocapNotice(
          context,
          title: sessionTitle,
          message: sessionMessage,
        );
      case DeleteOutcome.failed:
        _showError(context, deleteFailedMessage);
      case DeleteOutcome.deleted ||
          DeleteOutcome.wrongPassword ||
          DeleteOutcome.tooManyAttempts ||
          null:
        break;
    }
  }

  Future<void> _showDeleteOffline(BuildContext context) => showFocapNotice(
    context,
    title: offlineTitle,
    message: deleteOfflineMessage,
  );

  static void _showError(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
}

class _Preferences extends ConsumerWidget {
  const _Preferences({required this.onError});

  final ValueChanged<String> onError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accessibilityOn = ref.watch(accessibilityEnabledProvider);
    final endSound = ref.watch(endSoundProvider);
    final access = ref.watch(alarmAccessProvider);
    final alarms = ref.read(alarmAccessProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);

    final SoundNote? note;
    if (!endSound || access == null) {
      note = null;
    } else if (!access.notificationsOn) {
      note = SoundNote(
        message: 'Notifications are off.',
        link: 'Turn on notifications',
        onTap: () => _open(alarms.openNotificationSettings),
      );
    } else if (!access.exactTiming) {
      note = SoundNote(
        message: 'Can ring a few minutes late.',
        link: 'Allow exact timing',
        onTap: () => _open(alarms.openExactAlarmSettings),
      );
    } else {
      note = null;
    }

    return SettingsCard(
      children: [
        SettingsAccessibilityRow(
          on: accessibilityOn,
          onTap: () {
            if (accessibilityOn) {
              _open(
                ref
                    .read(permissionRepositoryProvider)
                    .openAccessibilitySettings,
              );
            } else {
              context.go(AppRoutes.permissions);
            }
          },
        ),
        SettingsSoundRow(
          on: endSound,
          note: note,
          onChanged: (value) {
            unawaited(ref.read(endSoundProvider.notifier).set(value));
            if (value) unawaited(alarms.refresh());
          },
        ),
        SettingsThemeRow(
          mode: themeMode,
          onChanged: ref.read(themeModeProvider.notifier).set,
        ),
      ],
    );
  }

  Future<void> _open(Future<bool> Function() open) async {
    if (!await open()) onError(SettingsScreen.openFailedMessage);
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({
    required this.onPrivacy,
    required this.onLogOut,
    required this.onDelete,
  });

  final VoidCallback onPrivacy;
  final VoidCallback onLogOut;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggingOut = ref.watch(settingsViewModelProvider);
    final deleting = ref.watch(deleteAccountViewModelProvider);
    return SettingsCard(
      children: [
        SettingsActionRow(
          label: 'Privacy policy',
          icon: Icons.chevron_right_rounded,
          onTap: onPrivacy,
        ),
        SettingsActionRow(
          label: loggingOut ? 'Logging out…' : 'Log out',
          icon: Icons.logout_rounded,
          onTap: loggingOut || deleting ? null : onLogOut,
        ),
        SettingsActionRow(
          label: 'Delete account',
          danger: true,
          divider: false,
          onTap: loggingOut || deleting ? null : onDelete,
        ),
      ],
    );
  }
}

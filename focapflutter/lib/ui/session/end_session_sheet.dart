import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/session/active_session.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/ui/session/session_view_model.dart';

enum EndSessionOutcome { kept, ended, failed }

Future<EndSessionOutcome> confirmAndEndSession(
  BuildContext context,
  WidgetRef ref,
  FocusSession session,
) async {
  final apps = ref.read(installedAppsByPackageProvider).value ?? const {};
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    barrierColor: const Color(0x9905060E),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (context) => EndSessionSheet(
      message: SessionText.unlockSentence(session.selectedPackages, apps),
    ),
  );
  if (confirmed != true) return EndSessionOutcome.kept;
  final ended = await ref.read(activeSessionProvider.notifier).end();
  return ended ? EndSessionOutcome.ended : EndSessionOutcome.failed;
}

class EndSessionSheet extends StatelessWidget {
  const EndSessionSheet({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      top: false,
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 28, 22, 30 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'End this session early?',
                style: FocapText.titleSmall.copyWith(
                  fontSize: 22,
                  letterSpacing: -0.088,
                  height: 1.5,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: FocapText.body.copyWith(
                fontSize: 14,
                height: 1.5,
                color: colors.soft,
              ),
            ),
            const SizedBox(height: 30),
            SessionSheetButton(
              label: 'Keep focusing',
              height: 54,
              fill: colors.accent,
              foreground: colors.onAccent,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(height: 10),
            SessionSheetButton(
              label: 'End session',
              height: 50,
              fill: colors.block,
              foreground: colors.blockText,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}

class SessionSheetButton extends StatelessWidget {
  const SessionSheetButton({
    required this.label,
    required this.height,
    required this.fill,
    required this.foreground,
    required this.onPressed,
    super.key,
  });

  final String label;
  final double height;
  final Color fill;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Material(
          color: fill,
          borderRadius: FocapShape.button,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: FocapText.row.copyWith(color: foreground),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

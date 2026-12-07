import 'package:flutter/material.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';

Future<void> showFocapNotice(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  useRootNavigator: true,
  barrierColor: const Color(0x9905060E),
  builder: (context) => FocapNoticeDialog(title: title, message: message),
);

class FocapNoticeDialog extends StatelessWidget {
  const FocapNoticeDialog({
    required this.title,
    required this.message,
    super.key,
  });

  final String title;
  final String message;

  static const double radius = 24;
  static const double buttonHeight = 54;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Dialog(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(radius)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: FocapText.titleSmall.copyWith(
                  fontSize: 22,
                  letterSpacing: -0.4,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: FocapText.body.copyWith(fontSize: 14, color: colors.soft),
            ),
            const SizedBox(height: 20),
            Semantics(
              button: true,
              child: Material(
                color: colors.accent,
                borderRadius: FocapShape.button,
                child: InkWell(
                  borderRadius: FocapShape.button,
                  onTap: () => Navigator.of(context).pop(),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: buttonHeight),
                    child: Center(
                      child: Text(
                        'OK',
                        style: FocapText.row.copyWith(color: colors.onAccent),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

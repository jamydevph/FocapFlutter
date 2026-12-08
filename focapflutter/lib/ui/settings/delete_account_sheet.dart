import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_text_field.dart';
import 'package:focapflutter/data/repositories/account_deletion_repository.dart';
import 'package:focapflutter/ui/session/end_session_sheet.dart';
import 'package:focapflutter/ui/settings/settings_view_model.dart';

Future<DeleteOutcome?> showDeleteAccountSheet(BuildContext context) =>
    showModalBottomSheet<DeleteOutcome>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: context.colors.surface,
      barrierColor: const Color(0x9905060E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => const DeleteAccountSheet(),
    );

class DeleteAccountSheet extends ConsumerStatefulWidget {
  const DeleteAccountSheet({super.key});

  static const message =
      'This erases your account, sessions and app choices for good. '
      'Enter your password to confirm.';
  static const emptyPassword = 'Enter your password.';
  static const wrongPassword = "That password isn't right. Try again.";
  static const tooManyAttempts =
      'Too many tries. Wait a few minutes, then try again.';

  @override
  ConsumerState<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends ConsumerState<DeleteAccountSheet> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = DeleteAccountSheet.emptyPassword);
      return;
    }
    setState(() => _error = null);
    final outcome = await ref
        .read(deleteAccountViewModelProvider.notifier)
        .delete(password);
    if (!mounted || outcome == null) return;
    switch (outcome) {
      case DeleteOutcome.wrongPassword:
        setState(() => _error = DeleteAccountSheet.wrongPassword);
      case DeleteOutcome.tooManyAttempts:
        setState(() => _error = DeleteAccountSheet.tooManyAttempts);
      case DeleteOutcome.deleted ||
          DeleteOutcome.offline ||
          DeleteOutcome.sessionRunning ||
          DeleteOutcome.failed:
        Navigator.of(context).pop(outcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final deleting = ref.watch(deleteAccountViewModelProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !deleting,
      child: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(22, 28, 22, 30 + bottom + keyboard),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Delete your account?',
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
                DeleteAccountSheet.message,
                style: FocapText.body.copyWith(
                  fontSize: 14,
                  height: 1.5,
                  color: colors.soft,
                ),
              ),
              const SizedBox(height: 10),
              FocapTextField(
                label: 'Password',
                controller: _password,
                obscureText: true,
                enabled: !deleting,
                error: _error,
                errorSpacing: 8,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _delete(),
              ),
              const SizedBox(height: 10),
              SessionSheetButton(
                label: 'Keep my account',
                height: 54,
                fill: colors.accent,
                foreground: colors.onAccent,
                onPressed: deleting ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 10),
              SessionSheetButton(
                label: deleting ? 'Deleting…' : 'Delete account',
                height: 50,
                fill: colors.block,
                foreground: colors.blockText,
                onPressed: deleting ? null : _delete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

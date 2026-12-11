import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_text_field.dart';
import 'package:focapflutter/data/repositories/profile_repository.dart';
import 'package:focapflutter/ui/edit_profile/edit_profile_view_model.dart';
import 'package:focapflutter/ui/session/end_session_sheet.dart';

Future<ProfileSaveOutcome?> showConfirmPasswordSheet(BuildContext context) =>
    showModalBottomSheet<ProfileSaveOutcome>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: context.colors.surface,
      barrierColor: const Color(0x9905060E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => const ConfirmPasswordSheet(),
    );

class ConfirmPasswordSheet extends ConsumerStatefulWidget {
  const ConfirmPasswordSheet({super.key});

  static const message = 'Enter your password to save your new email.';

  @override
  ConsumerState<ConfirmPasswordSheet> createState() =>
      _ConfirmPasswordSheetState();
}

class _ConfirmPasswordSheetState extends ConsumerState<ConfirmPasswordSheet> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = EditProfileMessages.emptyPassword);
      return;
    }
    setState(() => _error = null);
    final outcome = await ref
        .read(editProfileViewModelProvider.notifier)
        .save(password: password);
    if (!mounted || outcome == null) return;
    switch (outcome) {
      case ProfileSaveOutcome.wrongPassword:
        setState(() => _error = EditProfileMessages.wrongPassword);
      case ProfileSaveOutcome.tooManyAttempts:
        setState(() => _error = EditProfileMessages.tooManyAttempts);
      case ProfileSaveOutcome.saved ||
          ProfileSaveOutcome.linkSent ||
          ProfileSaveOutcome.offline ||
          ProfileSaveOutcome.timedOut ||
          ProfileSaveOutcome.emailInUse ||
          ProfileSaveOutcome.invalidEmail ||
          ProfileSaveOutcome.linkFailed ||
          ProfileSaveOutcome.signedOut ||
          ProfileSaveOutcome.failed:
        Navigator.of(context).pop(outcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final saving = ref.watch(
      editProfileViewModelProvider.select((state) => state.saving),
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !saving,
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
                  "Confirm it's you",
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
                ConfirmPasswordSheet.message,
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
                enabled: !saving,
                error: _error,
                errorSpacing: 8,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _confirm(),
              ),
              const SizedBox(height: 10),
              SessionSheetButton(
                label: saving ? 'Saving…' : 'Confirm',
                height: 54,
                fill: colors.accent,
                foreground: colors.onAccent,
                onPressed: saving ? null : _confirm,
              ),
              const SizedBox(height: 10),
              SessionSheetButton(
                label: 'Cancel',
                height: 50,
                fill: Colors.transparent,
                foreground: colors.ink,
                onPressed: saving ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

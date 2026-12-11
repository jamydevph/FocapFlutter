import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/router/pop_or_go.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_error_row.dart';
import 'package:focapflutter/core/widgets/focap_notice_dialog.dart';
import 'package:focapflutter/core/widgets/focap_primary_button.dart';
import 'package:focapflutter/core/widgets/focap_text_field.dart';
import 'package:focapflutter/data/repositories/profile_repository.dart';
import 'package:focapflutter/data/repositories/profile_repository_provider.dart';
import 'package:focapflutter/ui/auth/widgets/auth_layout.dart';
import 'package:focapflutter/ui/edit_profile/confirm_password_sheet.dart';
import 'package:focapflutter/ui/edit_profile/edit_profile_view_model.dart';
import 'package:go_router/go_router.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  static const offlineTitle = "You're offline";
  static const offlineMessage =
      'Connect to the internet or Wi-Fi to save your changes.';
  static const linkSentTitle = 'Check your new email';
  static const linkSentMessage =
      'We sent a link to your new address. Your email changes once you tap it.';

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _heroSpec = AuthHeroSpec(
    height: 250,
    top: 20,
    insetGap: 20,
    ringSize: 260,
    ringRight: -90,
    ringTop: -40,
  );

  late final Map<EditProfileField, TextEditingController> _controllers;
  final _focus = {
    for (final field in EditProfileField.values) field: FocusNode(),
  };

  @override
  void initState() {
    super.initState();
    final state = ref.read(editProfileViewModelProvider);
    _controllers = {
      EditProfileField.firstName: TextEditingController(text: state.firstName),
      EditProfileField.lastName: TextEditingController(text: state.lastName),
      EditProfileField.email: TextEditingController(text: state.email),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool get _forced => ref.read(nameRequiredProvider);

  void _back() => popOrGo(context, AppRoutes.settings);

  void _openSettings() => context.go(AppRoutes.settings);

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final forced = _forced;
    final viewModel = ref.read(editProfileViewModelProvider.notifier);
    final start = await viewModel.start();
    if (!mounted) return;
    final ProfileSaveOutcome? outcome;
    switch (start) {
      case EditProfileStart.busy:
        return;
      case EditProfileStart.invalid:
        final invalid = ref
            .read(editProfileViewModelProvider)
            .firstInvalidField;
        if (invalid != null) _focus[invalid]!.requestFocus();
        return;
      case EditProfileStart.offline:
        outcome = ProfileSaveOutcome.offline;
      case EditProfileStart.needsPassword:
        outcome = await showConfirmPasswordSheet(context);
      case EditProfileStart.ready:
        outcome = await viewModel.save();
    }
    if (!mounted || outcome == null) return;
    await _handle(outcome, forced: forced);
  }

  Future<void> _handle(
    ProfileSaveOutcome outcome, {
    required bool forced,
  }) async {
    switch (outcome) {
      case ProfileSaveOutcome.saved:
        if (forced) {
          context.go(AppRoutes.dashboard);
        } else {
          popOrGo(context, AppRoutes.settings);
        }
      case ProfileSaveOutcome.linkSent:
        TextInput.finishAutofillContext();
        await showFocapNotice(
          context,
          title: EditProfileScreen.linkSentTitle,
          message: EditProfileScreen.linkSentMessage,
        );
        if (!mounted) return;
        if (forced) {
          context.go(AppRoutes.settings);
        } else {
          popOrGo(context, AppRoutes.settings);
        }
      case ProfileSaveOutcome.offline:
        await showFocapNotice(
          context,
          title: EditProfileScreen.offlineTitle,
          message: EditProfileScreen.offlineMessage,
        );
        if (!mounted || !forced) return;
        ref.read(nameRequiredProvider.notifier).releaseForThisRun();
        context.go(AppRoutes.dashboard);
      case ProfileSaveOutcome.timedOut ||
          ProfileSaveOutcome.failed ||
          ProfileSaveOutcome.emailInUse ||
          ProfileSaveOutcome.invalidEmail ||
          ProfileSaveOutcome.linkFailed ||
          ProfileSaveOutcome.wrongPassword ||
          ProfileSaveOutcome.tooManyAttempts ||
          ProfileSaveOutcome.signedOut:
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editProfileViewModelProvider);
    final forced = ref.watch(nameRequiredProvider);
    final viewModel = ref.read(editProfileViewModelProvider.notifier);

    return PopScope(
      canPop: !state.saving,
      child: AuthLayout(
        heroSpec: _heroSpec,
        hero: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (forced)
              _SettingsLinkRow(onTap: state.saving ? null : _openSettings)
            else
              AuthBackButton(onPressed: state.saving ? null : _back),
            const SizedBox(
              height: 32 - (AuthLayout.minTapTarget - AuthBackButton.size),
            ),
            AuthHeroText(
              title: 'Edit profile',
              subtitle: 'Update your name and email.',
              titleStyle: FocapText.title.copyWith(fontSize: 30),
              subtitleStyle: FocapText.body.copyWith(fontSize: 14),
            ),
          ],
        ),
        card: AutofillGroup(
          onDisposeAction: AutofillContextAction.cancel,
          child: _EditProfileForm(
            state: state,
            controllers: _controllers,
            focus: _focus,
            viewModel: viewModel,
            onSubmit: _save,
          ),
        ),
        button: FocapPrimaryButton(
          label: 'Save changes',
          busyLabel: 'Saving your changes',
          busy: state.saving,
          onPressed: _save,
        ),
      ),
    );
  }
}

class _SettingsLinkRow extends StatelessWidget {
  const _SettingsLinkRow({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AuthLayout.minTapTarget,
      child: Align(
        alignment: Alignment.topRight,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: FocapColors.onHero,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(
              AuthLayout.minTapTarget,
              AuthLayout.minTapTarget,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'Settings',
            style: FocapText.row.copyWith(
              fontSize: 14,
              color: onTap == null
                  ? FocapColors.onHero.withValues(alpha: 0.5)
                  : FocapColors.onHero,
            ),
          ),
        ),
      ),
    );
  }
}

class _EditProfileForm extends StatelessWidget {
  const _EditProfileForm({
    required this.state,
    required this.controllers,
    required this.focus,
    required this.viewModel,
    required this.onSubmit,
  });

  static const _gap = 14.0;
  static const _minNameFieldWidth = 120.0;
  static const _cardPadding = 20.0;
  static const emailNote =
      "Changing your email? We'll send a link to the new address to confirm it.";

  final EditProfileState state;
  final Map<EditProfileField, TextEditingController> controllers;
  final Map<EditProfileField, FocusNode> focus;
  final EditProfileViewModel viewModel;
  final VoidCallback onSubmit;

  bool _namesSideBySide(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final insets = MediaQuery.paddingOf(context);
    final side = AuthLayout.sideFor(
      width - insets.left - insets.right,
      AuthLayout.sideMargin,
    );
    final cardInner =
        width - insets.left - insets.right - 2 * side - 2 * _cardPadding;
    final fieldWidth = (cardInner - _gap) / 2;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return fieldWidth / scale >= _minNameFieldWidth;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final failure = state.failureMessage;
    final enabled = !state.saving;
    final sideBySide = _namesSideBySide(context);

    void next(EditProfileField field) => focus[field]!.requestFocus();

    final firstName = FocapTextField(
      label: 'First name',
      hint: 'Naruto',
      controller: controllers[EditProfileField.firstName]!,
      focusNode: focus[EditProfileField.firstName],
      error: state.firstNameError,
      errorSpacing: _gap,
      enabled: enabled,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.givenName],
      onChanged: viewModel.firstNameChanged,
      onSubmitted: (_) => next(EditProfileField.lastName),
    );
    final lastName = FocapTextField(
      label: 'Last name',
      hint: 'Uzumaki',
      controller: controllers[EditProfileField.lastName]!,
      focusNode: focus[EditProfileField.lastName],
      error: state.lastNameError,
      errorSpacing: _gap,
      enabled: enabled,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.familyName],
      onChanged: viewModel.lastNameChanged,
      onSubmitted: (_) => next(EditProfileField.email),
    );

    return AuthFormCard(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sideBySide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: firstName),
                const SizedBox(width: _gap),
                Expanded(child: lastName),
              ],
            )
          else ...[
            firstName,
            const SizedBox(height: _gap),
            lastName,
          ],
          const SizedBox(height: _gap),
          FocapTextField(
            label: 'Email',
            hint: 'you@example.com',
            controller: controllers[EditProfileField.email]!,
            focusNode: focus[EditProfileField.email],
            error: state.emailError,
            errorSpacing: _gap,
            enabled: enabled,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            onChanged: viewModel.emailChanged,
            onSubmitted: (_) => onSubmit(),
          ),
          const SizedBox(height: _gap),
          Text(
            emailNote,
            style: FocapText.body.copyWith(fontSize: 13, color: colors.soft),
          ),
          if (failure != null) ...[
            const SizedBox(height: _gap),
            FocapErrorRow(failure),
          ],
        ],
      ),
    );
  }
}

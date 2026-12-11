import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/profile_repository.dart';
import 'package:focapflutter/data/repositories/profile_repository_provider.dart';
import 'package:focapflutter/ui/auth/auth_validation.dart';

enum EditProfileField { firstName, lastName, email }

enum EditProfileStart { invalid, offline, needsPassword, ready, busy }

abstract final class EditProfileMessages {
  static const timedOut =
      "Couldn't save your changes in time. Check your connection and try again.";
  static const failed = "Couldn't save your changes. Try again.";
  static const emailInUse =
      'Your name is saved, but that email is already used by another account.';
  static const invalidEmail =
      "Your name is saved, but that email can't be used. Check it and try again.";
  static const linkFailed =
      "Your name is saved, but the link couldn't be sent. Try again.";
  static const emptyPassword = 'Enter your password.';
  static const wrongPassword = "That password isn't right. Try again.";
  static const tooManyAttempts =
      'Too many tries. Wait a few minutes, then try again.';
}

@immutable
class EditProfileState {
  const EditProfileState({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.originalEmail,
    this.showErrors = false,
    this.saving = false,
    this.failureMessage,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String originalEmail;
  final bool showErrors;
  final bool saving;
  final String? failureMessage;

  String get trimmedFirstName => AuthValidation.normalizeName(firstName);
  String get trimmedLastName => AuthValidation.normalizeName(lastName);
  String get trimmedEmail => email.trim();

  bool get emailChanged =>
      trimmedEmail.toLowerCase() != originalEmail.trim().toLowerCase();

  String? _check(String? Function() rule) => showErrors ? rule() : null;

  String? get firstNameError =>
      _check(() => AuthValidation.requiredName(trimmedFirstName, 'first'));

  String? get lastNameError =>
      _check(() => AuthValidation.requiredName(trimmedLastName, 'last'));

  String? get emailError => _check(() => AuthValidation.email(trimmedEmail));

  EditProfileField? get firstInvalidField {
    if (firstNameError != null) return EditProfileField.firstName;
    if (lastNameError != null) return EditProfileField.lastName;
    if (emailError != null) return EditProfileField.email;
    return null;
  }

  bool get isValid =>
      AuthValidation.requiredName(trimmedFirstName, 'first') == null &&
      AuthValidation.requiredName(trimmedLastName, 'last') == null &&
      AuthValidation.email(trimmedEmail) == null;

  EditProfileState copyWith({
    String? firstName,
    String? lastName,
    String? email,
    bool? showErrors,
    bool? saving,
    String? failureMessage,
    bool clearFailure = false,
  }) => EditProfileState(
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    email: email ?? this.email,
    originalEmail: originalEmail,
    showErrors: showErrors ?? this.showErrors,
    saving: saving ?? this.saving,
    failureMessage: clearFailure ? null : failureMessage ?? this.failureMessage,
  );
}

class EditProfileViewModel extends Notifier<EditProfileState> {
  @override
  EditProfileState build() {
    final names = ref.read(accountRepositoryProvider).savedNames;
    final email = ref.read(profileRepositoryProvider).currentEmail ?? '';
    return EditProfileState(
      firstName: names.firstName ?? '',
      lastName: names.lastName ?? '',
      email: email,
      originalEmail: email,
    );
  }

  void firstNameChanged(String value) =>
      state = state.copyWith(firstName: value, clearFailure: true);

  void lastNameChanged(String value) =>
      state = state.copyWith(lastName: value, clearFailure: true);

  void emailChanged(String value) =>
      state = state.copyWith(email: value, clearFailure: true);

  Future<EditProfileStart> start() async {
    if (state.saving) return EditProfileStart.busy;
    state = state.copyWith(showErrors: true, clearFailure: true);
    if (!state.isValid) return EditProfileStart.invalid;
    final profile = ref.read(profileRepositoryProvider);
    state = state.copyWith(saving: true);
    var online = false;
    try {
      online = await profile.isOnline();
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'edit profile',
          context: ErrorDescription('while checking the connection'),
        ),
      );
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
    if (!ref.mounted) return EditProfileStart.busy;
    if (!online) return EditProfileStart.offline;
    return state.emailChanged
        ? EditProfileStart.needsPassword
        : EditProfileStart.ready;
  }

  Future<ProfileSaveOutcome?> save({String? password}) async {
    if (state.saving) return null;
    final profile = ref.read(profileRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = state.copyWith(saving: true, clearFailure: true);
    ProfileSaveOutcome outcome;
    try {
      outcome = await profile.save(
        firstName: state.trimmedFirstName,
        lastName: state.trimmedLastName,
        newEmail: state.emailChanged ? state.trimmedEmail : null,
        password: password,
      );
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'edit profile',
          context: ErrorDescription('while saving the profile'),
        ),
      );
      outcome = ProfileSaveOutcome.failed;
    }
    if (ref.mounted) {
      state = state.copyWith(
        saving: false,
        failureMessage: _messageFor(outcome),
      );
    }
    keepAlive.close();
    return outcome;
  }

  String? _messageFor(ProfileSaveOutcome outcome) => switch (outcome) {
    ProfileSaveOutcome.timedOut => EditProfileMessages.timedOut,
    ProfileSaveOutcome.failed => EditProfileMessages.failed,
    ProfileSaveOutcome.emailInUse => EditProfileMessages.emailInUse,
    ProfileSaveOutcome.invalidEmail => EditProfileMessages.invalidEmail,
    ProfileSaveOutcome.linkFailed => EditProfileMessages.linkFailed,
    ProfileSaveOutcome.saved ||
    ProfileSaveOutcome.linkSent ||
    ProfileSaveOutcome.offline ||
    ProfileSaveOutcome.wrongPassword ||
    ProfileSaveOutcome.tooManyAttempts ||
    ProfileSaveOutcome.signedOut => null,
  };
}

final editProfileViewModelProvider =
    NotifierProvider.autoDispose<EditProfileViewModel, EditProfileState>(
      EditProfileViewModel.new,
    );

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_redirect.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/data/models/session_status.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';

class ActiveSession extends AsyncNotifier<FocusSession?> {
  static const retryDelay = Duration(seconds: 5);

  Timer? _dueTimer;
  var _settling = false;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<FocusSession?> build() async {
    final signedIn = ref.watch(isSignedInProvider);
    final lifecycle = AppLifecycleListener(onResume: _checkDue);
    ref.onDispose(() {
      _dueTimer?.cancel();
      lifecycle.dispose();
    });
    if (!signedIn) return null;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return null;
    final session = await ref.read(sessionRepositoryProvider).running(user.uid);
    if (session == null) return null;
    if (_now() >= session.endsAt) return _complete(session);
    _schedule(session);
    return session;
  }

  Future<bool> end() async {
    final session = state.value;
    if (session == null) return true;
    try {
      await ref.read(sessionRepositoryProvider).end(session);
    } on Object catch (error, stack) {
      _report(error, stack, 'ending a session');
      return false;
    }
    if (!ref.mounted) return true;
    _dueTimer?.cancel();
    state = const AsyncData(null);
    return true;
  }

  void _schedule(FocusSession session) {
    _dueTimer?.cancel();
    final wait = Duration(milliseconds: session.endsAt - _now());
    _dueTimer = Timer(wait.isNegative ? Duration.zero : wait, _checkDue);
  }

  void _checkDue() {
    final session = state.value;
    if (session == null || _settling) return;
    if (_now() < session.endsAt) {
      _schedule(session);
      return;
    }
    unawaited(_completeNow(session));
  }

  Future<void> _completeNow(FocusSession session) async {
    final settled = await _complete(session);
    if (ref.mounted && state.value?.id == session.id) {
      state = AsyncData(settled);
    }
  }

  Future<FocusSession?> _complete(FocusSession session) async {
    _settling = true;
    try {
      final repository = ref.read(sessionRepositoryProvider);
      final stored = await repository.byId(session.id);
      if (stored == null || stored.status != SessionStatus.active) return null;
      await repository.complete(stored);
      return null;
    } on Object catch (error, stack) {
      _report(error, stack, 'completing a session');
      _dueTimer?.cancel();
      _dueTimer = Timer(retryDelay, _checkDue);
      return session;
    } finally {
      _settling = false;
    }
  }

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'active session',
          context: ErrorDescription('while $action'),
        ),
      );
}

final activeSessionProvider =
    AsyncNotifierProvider<ActiveSession, FocusSession?>(ActiveSession.new);

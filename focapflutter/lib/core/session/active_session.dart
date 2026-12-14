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
  var _backgrounded = false;
  var _epoch = 0;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<FocusSession?> build() async {
    final signedIn = ref.watch(isSignedInProvider);
    final auth = ref.watch(authRepositoryProvider);
    final loadedUid = auth.currentUser?.uid;
    final userChanges = auth.authStateChanges.listen((user) {
      if (user != null && user.uid != loadedUid) ref.invalidateSelf();
    });
    final lifecycle = AppLifecycleListener(
      onHide: _markBackgrounded,
      onPause: _markBackgrounded,
      onResume: () => unawaited(_resumed()),
    );
    ref.onDispose(() {
      _dueTimer?.cancel();
      lifecycle.dispose();
      unawaited(userChanges.cancel());
    });
    final epoch = ++_epoch;
    if (!signedIn) return null;
    return _load(epoch);
  }

  Future<FocusSession?> _load(int epoch) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return null;
    final repository = ref.read(sessionRepositoryProvider);
    await repository.releaseOtherUsersSession(user.uid);
    final session = await repository.reconcile(user.uid);
    if (epoch != _epoch) return session;
    if (session == null) {
      _dueTimer?.cancel();
      return null;
    }
    if (_now() >= session.endsAt) return _complete(session);
    _schedule(session);
    return session;
  }

  void _markBackgrounded() => _backgrounded = true;

  Future<void> _resumed() async {
    final cameBack = _backgrounded;
    _backgrounded = false;
    if (!ref.read(isSignedInProvider) || _settling || state.isLoading) return;
    final epoch = _epoch;
    final FocusSession? session;
    try {
      session = await _load(epoch);
    } on Object catch (error, stack) {
      _report(error, stack, 'reconciling on resume');
      _checkDue();
      return;
    }
    if (!ref.mounted || epoch != _epoch) return;
    if (state.value != session) state = AsyncData(session);
    if (cameBack && session != null) {
      ref.read(sessionJumpProvider.notifier).jump();
    }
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
    _epoch++;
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
    _epoch++;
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

class SessionJump extends Notifier<int> {
  @override
  int build() => 0;

  void jump() => state++;
}

final sessionJumpProvider = NotifierProvider<SessionJump, int>(SessionJump.new);

final nativeSessionRunningProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final endsAt = await ref
      .read(sessionRepositoryProvider)
      .nativeSessionEndsAt();
  if (endsAt == null) return false;
  final wait = endsAt - DateTime.now().millisecondsSinceEpoch;
  final timer = Timer(
    Duration(milliseconds: wait < 0 ? 0 : wait + 500),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return true;
});

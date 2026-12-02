import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_redirect.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/data/models/session_status.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/domain/session_rules.dart';
import 'package:intl/intl.dart';

final historyProvider =
    AsyncNotifierProvider<HistoryViewModel, List<FocusSession>>(
      HistoryViewModel.new,
    );

class HistoryViewModel extends AsyncNotifier<List<FocusSession>> {
  var _generation = 0;

  @override
  Future<List<FocusSession>> build() async {
    final signedIn = ref.watch(isSignedInProvider);
    _generation++;
    if (!signedIn) return const [];
    final subscription = ref
        .watch(sessionRepositoryProvider)
        .changes
        .listen((_) => unawaited(_reload()));
    ref.onDispose(subscription.cancel);
    return _load();
  }

  Future<void> retry() async {
    state = const AsyncLoading();
    await _reload();
  }

  Future<List<FocusSession>> _load() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return const [];
    return ref.read(sessionRepositoryProvider).finished(user.uid);
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final sessions = await _load();
      if (ref.mounted && generation == _generation) {
        state = AsyncData(sessions);
      }
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'history',
          context: ErrorDescription('while loading finished sessions'),
        ),
      );
      if (ref.mounted && generation == _generation) {
        state = AsyncError(error, stack);
      }
    }
  }
}

@immutable
class HistoryDay {
  const HistoryDay(this.label, this.sessions);

  final String label;
  final List<FocusSession> sessions;
}

enum HistoryKind { completed, cancelled, failed }

abstract final class HistoryText {
  static List<HistoryDay> group(List<FocusSession> sessions, DateTime now) {
    final days = <HistoryDay>[];
    DateTime? current;
    var bucket = <FocusSession>[];
    for (final session in sessions) {
      final day = _day(DateTime.fromMillisecondsSinceEpoch(session.startedAt));
      if (current != null && day != current) {
        days.add(HistoryDay(dayLabel(current, now), List.unmodifiable(bucket)));
        bucket = [];
      }
      current = day;
      bucket.add(session);
    }
    if (current != null) {
      days.add(HistoryDay(dayLabel(current, now), List.unmodifiable(bucket)));
    }
    return days;
  }

  static String dayLabel(DateTime day, DateTime now) {
    final today = _day(now);
    final date = _day(day);
    if (date == today) return 'Today';
    if (date == DateTime(today.year, today.month, today.day - 1)) {
      return 'Yesterday';
    }
    if (date.year == today.year) return DateFormat('EEE, MMM d').format(date);
    return DateFormat('EEE, MMM d, y').format(date);
  }

  static HistoryKind kind(FocusSession session) => switch (session.status) {
    SessionStatus.cancelled => HistoryKind.cancelled,
    SessionStatus.failed => HistoryKind.failed,
    _ => HistoryKind.completed,
  };

  static int tileMinutes(FocusSession session) =>
      kind(session) == HistoryKind.failed
      ? session.durationMinutes
      : SessionRules.focusedMinutes(session);

  static String chip(HistoryKind kind) => switch (kind) {
    HistoryKind.completed => 'Completed',
    HistoryKind.cancelled => 'Cancelled',
    HistoryKind.failed => 'Didn’t start',
  };

  static String title(FocusSession session, {required bool use24}) {
    final start = DateTime.fromMillisecondsSinceEpoch(session.startedAt);
    final endedAt = session.endedAt;
    if (kind(session) == HistoryKind.failed || endedAt == null) {
      return _time(start, use24: use24);
    }
    final end = DateTime.fromMillisecondsSinceEpoch(endedAt);
    if (use24) {
      return '${_time(start, use24: true)} – ${_time(end, use24: true)}';
    }
    final sameHalf =
        DateFormat('a').format(start) == DateFormat('a').format(end);
    final from = sameHalf
        ? DateFormat('h:mm').format(start)
        : _time(start, use24: false);
    return '$from – ${_time(end, use24: false)}';
  }

  static String subtitle(FocusSession session) => switch (kind(session)) {
    HistoryKind.completed => '${apps(session.appCount)} blocked',
    HistoryKind.cancelled =>
      'Planned ${session.durationMinutes} min · ${apps(session.appCount)}',
    HistoryKind.failed => reason(session.endReason),
  };

  static String reason(SessionEndReason? reason) =>
      reason == SessionEndReason.accessibilityOff
      ? 'Accessibility was off'
      : 'Couldn’t start';

  static String apps(int count) => count == 1 ? '1 app' : '$count apps';

  static String spoken(FocusSession session, {required bool use24}) {
    final minutes = tileMinutes(session);
    final length = minutes == 1 ? '1 minute' : '$minutes minutes';
    final what = kind(session) == HistoryKind.failed
        ? '$length planned'
        : '$length focused';
    final time = title(session, use24: use24).replaceAll(' – ', ' to ');
    return '${chip(kind(session))}, $what, $time, ${subtitle(session)}';
  }

  static String _time(DateTime time, {required bool use24}) =>
      (use24 ? DateFormat('HH:mm') : DateFormat('h:mm a')).format(time);

  static DateTime _day(DateTime time) =>
      DateTime(time.year, time.month, time.day);
}

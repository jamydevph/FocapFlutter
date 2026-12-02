import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_error_row.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/ui/auth/widgets/auth_layout.dart';
import 'package:focapflutter/ui/history/history_view_model.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshDayLabels);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _refreshDayLabels() {
    if (!mounted) return;
    setState(() {});
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(
      next.difference(now) + const Duration(seconds: 1),
      _refreshDayLabels,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final insets = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = AuthLayout.sideFor(
      width - insets.left - insets.right,
      AuthLayout.sideMargin,
    );
    final history = ref.watch(historyProvider);
    final sessions = history.value;
    final days = sessions == null
        ? const <HistoryDay>[]
        : HistoryText.group(sessions, DateTime.now());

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
            _scrollView(history, sessions, days, insets, side),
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

  Widget _scrollView(
    AsyncValue<List<FocusSession>> history,
    List<FocusSession>? sessions,
    List<HistoryDay> days,
    EdgeInsets insets,
    double side,
  ) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            insets.left + side,
            insets.top + 28,
            insets.right + side,
            20,
          ),
          sliver: const SliverToBoxAdapter(child: _Title()),
        ),
        if (history.hasError && sessions == null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              insets.left + side,
              0,
              insets.right + side,
              insets.bottom + 20,
            ),
            sliver: SliverToBoxAdapter(
              child: _LoadError(
                onRetry: () => ref.read(historyProvider.notifier).retry(),
              ),
            ),
          )
        else if (sessions != null && sessions.isEmpty && !history.isLoading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                insets.left + side,
                0,
                insets.right + side,
                insets.bottom + 20,
              ),
              child: const _Empty(),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              insets.left + side,
              0,
              insets.right + side,
              insets.bottom + 20,
            ),
            sliver: SliverList.separated(
              itemCount: days.length,
              separatorBuilder: (_, _) => const SizedBox(height: 20),
              itemBuilder: (context, index) => _Day(days[index]),
            ),
          ),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'History',
            style: FocapText.titleSmall.copyWith(
              fontSize: 28,
              color: colors.ink,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Every session, newest first.',
          style: FocapText.body.copyWith(fontSize: 14, color: colors.soft),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No sessions yet',
            textAlign: TextAlign.center,
            style: FocapText.row.copyWith(fontSize: 18, color: colors.ink),
          ),
          const SizedBox(height: 8),
          Text(
            'Your finished focus sessions will show up here.',
            textAlign: TextAlign.center,
            style: FocapText.body.copyWith(fontSize: 14, color: colors.soft),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FocapErrorRow('Couldn’t load your history.'),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.day);

  final HistoryDay day;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            day.label,
            style: FocapText.row.copyWith(fontSize: 13, color: colors.soft),
          ),
        ),
        for (final session in day.sessions) ...[
          const SizedBox(height: 10),
          _SessionCard(session),
        ],
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard(this.session);

  final FocusSession session;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final kind = HistoryText.kind(session);
    final (tileFill, tileText) = switch (kind) {
      HistoryKind.completed => (colors.accentSoft, colors.accentText),
      HistoryKind.cancelled => (colors.grey, colors.ink),
      HistoryKind.failed => (colors.grey, colors.greyText),
    };
    final (chipFill, chipText) = switch (kind) {
      HistoryKind.completed => (colors.ok, colors.okText),
      HistoryKind.cancelled => (colors.block, colors.blockText),
      HistoryKind.failed => (colors.grey, colors.greyText),
    };

    return Semantics(
      container: true,
      label: HistoryText.spoken(session, use24: use24),
      child: ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: FocapShape.softShadow(brightness),
          ),
          child: Row(
            children: [
              _MinutesTile(
                minutes: HistoryText.tileMinutes(session),
                fill: tileFill,
                text: tileText,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      HistoryText.title(session, use24: use24),
                      style: FocapText.row.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      HistoryText.subtitle(session),
                      style: FocapText.body.copyWith(
                        fontSize: 12,
                        color: colors.soft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Chip(
                label: HistoryText.chip(kind),
                fill: chipFill,
                text: chipText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MinutesTile extends StatelessWidget {
  const _MinutesTile({
    required this.minutes,
    required this.fill,
    required this.text,
  });

  final int minutes;
  final Color fill;
  final Color text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$minutes',
              style: FocapText.row.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1,
                color: text,
              ),
            ),
            Text(
              'min',
              style: FocapText.row.copyWith(fontSize: 10, color: text),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.fill, required this.text});

  static const chipMaxTextScale = 1.3;

  final String label;
  final Color fill;
  final Color text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: chipMaxTextScale),
        style: FocapText.row.copyWith(fontSize: 12, color: text),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_error_row.dart';
import 'package:focapflutter/core/widgets/tabular_text.dart';
import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/ui/auth/widgets/auth_layout.dart';
import 'package:focapflutter/ui/dashboard/dashboard_view_model.dart';
import 'package:focapflutter/ui/dashboard/duration_sheet.dart';
import 'package:go_router/go_router.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  late final _lifecycle = AppLifecycleListener(
    onResume: () => ref.invalidate(dashboardGreetingProvider),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openApps(BuildContext context) => context.push(AppRoutes.apps);

  Future<void> _start() async {
    final outcome = await ref.read(startFocusProvider.notifier).start();
    if (!mounted) return;
    switch (outcome) {
      case StartOutcome.started:
        await context.push(AppRoutes.session);
      case StartOutcome.refused:
        context.go(AppRoutes.permissions);
      case StartOutcome.failed || null:
        break;
    }
  }

  Future<void> _openCustom() async {
    final duration = ref.read(selectedDurationProvider.notifier);
    ref.read(startFocusProvider.notifier).clearFailure();
    final picked = await showDurationSheet(
      context,
      initial: ref.read(selectedDurationProvider),
    );
    if (picked != null && mounted) duration.select(picked);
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
    final minutes = ref.watch(selectedDurationProvider);
    final apps = ref.watch(blockedAppsProvider);
    final appCount = apps.value?.count ?? 0;
    final start = ref.watch(startFocusProvider);
    final startFailure = start.failureMessage;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: ColoredBox(
        color: colors.bg,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            insets.left + side,
            insets.top + 20,
            insets.right + side,
            insets.bottom + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onAvatar: () => context.go(AppRoutes.settings)),
              const SizedBox(height: 20),
              _HeroCard(
                minutes: minutes,
                canStart: appCount > 0,
                starting: start.starting,
                onStart: _start,
              ),
              if (startFailure != null) ...[
                const SizedBox(height: 12),
                FocapErrorRow(startFailure),
              ],
              const SizedBox(height: 20),
              Text(
                'Duration',
                style: FocapText.row.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 10),
              _DurationChips(
                selected: minutes,
                onPreset: (minutes) {
                  ref.read(startFocusProvider.notifier).clearFailure();
                  ref.read(selectedDurationProvider.notifier).select(minutes);
                },
                onCustom: _openCustom,
              ),
              const SizedBox(height: 20),
              _BlockedAppsCard(
                summary: apps.value,
                failed: apps.hasError && !apps.hasValue,
                onTap: () => _openApps(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.onAvatar});

  final VoidCallback onAvatar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final greeting = ref.watch(dashboardGreetingProvider);
    final initial = ref.watch(dashboardInitialProvider);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (greeting != null)
                Text(
                  greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FocapText.bodySmall.copyWith(color: colors.soft),
                ),
              Semantics(
                header: true,
                child: Text(
                  'Let’s focus',
                  style: FocapText.titleSmall.copyWith(
                    fontSize: 22,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'Settings',
          onTap: onAvatar,
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: AuthLayout.minTapTarget,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  boxShadow: FocapShape.softShadow(
                    Theme.of(context).brightness,
                  ),
                ),
                child: Material(
                  color: colors.surface,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  child: InkWell(
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    onTap: onAvatar,
                    child: SizedBox.square(
                      dimension: 46,
                      child: Center(
                        child: Text(
                          initial,
                          style: FocapText.row.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.minutes,
    required this.canStart,
    required this.starting,
    required this.onStart,
  });

  final int minutes;
  final bool canStart;
  final bool starting;
  final VoidCallback onStart;

  static const _status = Color(0xFFD6D8F0);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      child: ColoredBox(
        color: colors.hero,
        child: Stack(
          children: [
            Positioned(
              right: -70,
              top: -70,
              child: _Ring(
                size: 256,
                width: 18,
                color: const Color(0xFF8B85FF).withValues(alpha: 0.18),
              ),
            ),
            Positioned(
              right: 20,
              top: 30,
              child: _Ring(
                size: 122,
                width: 1,
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              color: _status,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(dimension: 6),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Idle · nothing blocked',
                              style: FocapText.label.copyWith(color: _status),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: 'Session length, ${FocusDurations.spoken(minutes)}',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Session length',
                          style: FocapText.bodySmall.copyWith(
                            color: FocapColors.onHeroSoft,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: TabularText(
                            FocusDurations.clock(minutes),
                            style: FocapText.timer.copyWith(
                              fontSize: 56,
                              height: 1.05,
                              color: FocapColors.onHero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StartButton(
                    busy: starting,
                    onTap: canStart && !starting ? onStart : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.width, required this.color});

  final double size;
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: width),
        ),
      ),
    ),
  );
}

class _StartButton extends StatelessWidget {
  const _StartButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(16));
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: busy
          ? 'Starting the session'
          : enabled
          ? 'Start focus'
          : 'Start focus, pick an app first',
      onTap: onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || busy ? 1 : 0.5,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.45),
                offset: const Offset(0, 10),
                blurRadius: 24,
              ),
            ],
          ),
          child: Material(
            color: colors.accent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: busy
                    ? Center(
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: colors.onAccent,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CustomPaint(
                            size: const Size.square(18),
                            painter: _PlayPainter(colors.onAccent),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Start focus',
                              style: FocapText.row.copyWith(
                                fontSize: 16,
                                color: colors.onAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationChips extends StatelessWidget {
  const _DurationChips({
    required this.selected,
    required this.onPreset,
    required this.onCustom,
  });

  final int selected;
  final ValueChanged<int> onPreset;
  final VoidCallback onCustom;

  static const _gap = 8.0;
  static const _perRow = 4;

  @override
  Widget build(BuildContext context) {
    final custom = !FocusDurations.presets.contains(selected);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(
          64.0,
          (constraints.maxWidth - _gap * (_perRow - 1)) / _perRow,
        );
        return Wrap(
          spacing: _gap,
          runSpacing: 10,
          children: [
            for (final preset in FocusDurations.presets)
              _Chip(
                width: width,
                label: FocusDurations.chipLabel(preset),
                semanticsLabel: FocusDurations.spoken(preset),
                selected: preset == selected,
                onTap: () => onPreset(preset),
              ),
            _Chip(
              width: width,
              label: 'Custom',
              semanticsLabel: custom
                  ? 'Custom, ${FocusDurations.spoken(selected)}'
                  : 'Custom',
              selected: custom,
              onTap: onCustom,
            ),
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.width,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(14));
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected
              ? null
              : FocapShape.softShadow(Theme.of(context).brightness),
        ),
        child: Material(
          color: selected ? colors.accentSoft : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected
                ? BorderSide(color: colors.accent, width: 2)
                : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width, minHeight: 46),
              child: SizedBox(
                width: width,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: FocapText.row.copyWith(
                          fontSize: 14,
                          color: selected ? colors.accentText : colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BlockedAppsCard extends StatelessWidget {
  const _BlockedAppsCard({
    required this.summary,
    required this.failed,
    required this.onTap,
  });

  final BlockedAppsSummary? summary;
  final bool failed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(22));
    final count = summary?.count ?? 0;
    final title = switch (count) {
      _ when failed => 'Couldn’t load your picks',
      0 => 'No apps picked yet',
      1 => '1 app blocked',
      _ => '$count apps blocked',
    };
    final subtitle = failed
        ? 'Tap to open your apps'
        : count == 0
        ? 'Pick the apps to block during focus'
        : (summary?.messengerStaysOpen ?? false)
        ? 'Messenger and the rest stay open'
        : 'Everything else stays open';
    final badges = summary?.badges ?? const <AppInfo>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: FocapShape.softShadow(Theme.of(context).brightness),
      ),
      child: Material(
        color: colors.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Semantics(
            button: true,
            label: '$title. $subtitle',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  if (badges.isNotEmpty) ...[
                    _Badges(apps: badges),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: FocapText.row.copyWith(color: colors.ink),
                        ),
                        Text(
                          subtitle,
                          style: FocapText.label.copyWith(
                            fontWeight: FontWeight.w400,
                            color: colors.soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  CustomPaint(
                    size: const Size.square(20),
                    painter: _ChevronPainter(colors.soft),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges({required this.apps});

  final List<AppInfo> apps;

  static const _size = 40.0;
  static const _overlap = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cacheWidth = (_size * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox(
      width: _size + (apps.length - 1) * (_size - _overlap),
      height: _size,
      child: Stack(
        children: [
          for (final (index, app) in apps.indexed)
            Positioned(
              left: index * (_size - _overlap),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: const BorderRadius.all(Radius.circular(13)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(11)),
                    child: SizedBox.square(
                      dimension: _size - 4,
                      child: app.icon.isEmpty
                          ? ColoredBox(color: colors.accentSoft)
                          : Image.memory(
                              app.icon,
                              cacheWidth: cacheWidth,
                              gaplessPlayback: true,
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayPainter extends CustomPainter {
  const _PlayPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 18;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(5.25 * scale, 3.4 * scale)
      ..lineTo(5.25 * scale, 14.6 * scale)
      ..lineTo(15.4 * scale, 9 * scale)
      ..close();
    canvas
      ..drawPath(path, paint)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * scale
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_PlayPainter oldDelegate) => oldDelegate.color != color;
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 20;
    canvas.drawPath(
      Path()
        ..moveTo(7.5 * scale, 5 * scale)
        ..lineTo(12.5 * scale, 10 * scale)
        ..lineTo(7.5 * scale, 15 * scale),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 / 3 * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}

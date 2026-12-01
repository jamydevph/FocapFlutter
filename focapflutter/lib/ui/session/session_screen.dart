import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/session/active_session.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/core/widgets/focap_error_row.dart';
import 'package:focapflutter/core/widgets/tabular_text.dart';
import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/ui/dashboard/dashboard_view_model.dart';
import 'package:focapflutter/ui/session/end_session_sheet.dart';
import 'package:focapflutter/ui/session/session_ring.dart';
import 'package:focapflutter/ui/session/session_view_model.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key});

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  static const mint = Color(0xFF6FE0B5);
  static const tileFill = Color(0x0FFFFFFF);
  static const appsText = Color(0xFFD6D8F0);
  static const endFailedMessage = 'Couldn’t end the session. Try again.';

  var _ending = false;
  String? _failure;
  var _leaving = false;

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(AppRoutes.dashboard);
    });
  }

  Future<void> _end(FocusSession session) async {
    if (_ending) return;
    setState(() {
      _ending = true;
      _failure = null;
    });
    final outcome = await confirmAndEndSession(context, ref, session);
    if (!mounted) return;
    setState(() {
      _ending = false;
      if (outcome == EndSessionOutcome.failed) _failure = endFailedMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final active = ref.watch(activeSessionProvider);
    final apps = ref.watch(installedAppsByPackageProvider).value ?? const {};
    final session = active.value;
    if (!active.isLoading && session == null) _leave();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: colors.heroDeep,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) context.go(AppRoutes.history);
        },
        child: Scaffold(
          backgroundColor: colors.heroDeep,
          body: session == null
              ? const SizedBox.expand()
              : _Countdown(
                  session: session,
                  builder: (context, left) => _SessionBody(
                    session: session,
                    left: left,
                    apps: apps,
                    ending: _ending,
                    failure: _failure,
                    onEnd: () => _end(session),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown({required this.session, required this.builder});

  final FocusSession session;
  final Widget Function(BuildContext context, Duration left) builder;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _tick;

  Duration get _left {
    final millis =
        widget.session.endsAt - DateTime.now().millisecondsSinceEpoch;
    return Duration(milliseconds: math.max(0, millis));
  }

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  void _scheduleTick() {
    _tick?.cancel();
    final left = _left;
    if (left == Duration.zero) return;
    final toNextSecond = left.inMilliseconds % 1000;
    _tick = Timer(
      Duration(milliseconds: toNextSecond == 0 ? 1000 : toNextSecond),
      () {
        if (!mounted) return;
        setState(() {});
        _scheduleTick();
      },
    );
  }

  @override
  void didUpdateWidget(_Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.endsAt != widget.session.endsAt) _scheduleTick();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _left);
}

class _SessionBody extends StatelessWidget {
  const _SessionBody({
    required this.session,
    required this.left,
    required this.apps,
    required this.ending,
    required this.failure,
    required this.onEnd,
  });

  final FocusSession session;
  final Duration left;
  final Map<String, AppInfo> apps;
  final bool ending;
  final String? failure;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final total = session.endsAt - session.startedAt;
    final fraction = total <= 0 ? 0.0 : left.inMilliseconds / total;
    final length = FocusDurations.spoken(session.durationMinutes);
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final format = use24 ? DateFormat.Hm() : DateFormat.jm();
    String clock(int millis) =>
        format.format(DateTime.fromMillisecondsSinceEpoch(millis));

    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              math.max(40, insets.top + 12),
              20,
              32 + insets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: _StatusPill()),
                const SizedBox(height: 56),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SessionRing(
                      fraction: fraction,
                      child: Semantics(
                        label:
                            '${SessionText.spokenCountdown(left)} left of $length',
                        excludeSemantics: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TabularText(
                              SessionText.countdown(left),
                              style: FocapText.timer.copyWith(
                                height: 1,
                                color: FocapColors.onHero,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'left of $length',
                              maxLines: 1,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.3),
                              style: FocapText.bodySmall.copyWith(
                                color: FocapColors.onHeroSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 36),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _Tile('Started', clock(session.startedAt))),
                    const SizedBox(width: 8),
                    Expanded(child: _Tile('Ends', clock(session.endsAt))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Tile(
                        'Blocking',
                        SessionText.appCount(session.appCount),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _AppsCard(packages: session.selectedPackages, apps: apps),
                const Spacer(),
                const SizedBox(height: 24),
                if (failure != null) ...[
                  FocapErrorRow(failure!),
                  const SizedBox(height: 12),
                ],
                _EndButton(onPressed: ending ? null : onEnd),
                const SizedBox(height: 10),
                Text(
                  'You can close Focap. Blocking keeps going.',
                  textAlign: TextAlign.center,
                  style: FocapText.label.copyWith(
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: FocapColors.onHeroSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          color: Color(0x246FE0B5),
          shape: StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: _SessionScreenState.mint,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(dimension: 8),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Focus mode on',
                  style: FocapText.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _SessionScreenState.mint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _SessionScreenState.tileFill,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FocapText.label.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: FocapColors.onHeroSoft,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: FocapText.row.copyWith(
                      height: 1.5,
                      color: FocapColors.onHero,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppsCard extends StatelessWidget {
  const _AppsCard({required this.packages, required this.apps});

  final List<String> packages;
  final Map<String, AppInfo> apps;

  static const badgeCount = 3;
  static const badge = 34.0;
  static const overlap = 6.0;

  @override
  Widget build(BuildContext context) {
    final shown = packages.take(badgeCount).toList();
    final names = SessionText.appNames(packages, apps);
    return Semantics(
      container: true,
      label: '$names blocked. Everything else stays open',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _SessionScreenState.tileFill,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: badge + (shown.length - 1) * (badge - overlap),
                  height: badge,
                  child: Stack(
                    children: [
                      for (var i = 0; i < shown.length; i++)
                        Positioned(
                          left: i * (badge - overlap),
                          child: _AppBadge(
                            app: apps[shown[i]],
                            package: shown[i],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Everything else stays open',
                    style: FocapText.bodySmall.copyWith(
                      color: _SessionScreenState.appsText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppBadge extends StatelessWidget {
  const _AppBadge({required this.app, required this.package});

  final AppInfo? app;
  final String package;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = app?.icon;
    final label = app?.label ?? package;
    final monogram = label.characters.take(2).toString();
    return Container(
      width: _AppsCard.badge,
      height: _AppsCard.badge,
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.heroDeep, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: icon != null && icon.isNotEmpty
          ? Image.memory(
              icon,
              fit: BoxFit.cover,
              cacheWidth: 96,
              gaplessPlayback: true,
            )
          : Center(
              child: Text(
                monogram,
                style: FocapText.label.copyWith(
                  fontWeight: FontWeight.w700,
                  color: FocapColors.onHero,
                ),
              ),
            ),
    );
  }
}

class _EndButton extends StatelessWidget {
  const _EndButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'End session',
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Material(
          color: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: FocapShape.button,
            side: BorderSide(color: FocapColors.onHero, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Center(
              child: Text(
                'End session',
                style: FocapText.row.copyWith(color: FocapColors.onHero),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

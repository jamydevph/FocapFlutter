import 'package:flutter/material.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/ui/dashboard/dashboard_view_model.dart';

Future<int?> showDurationSheet(BuildContext context, {required int initial}) =>
    showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      barrierColor: const Color(0x8C0B0C14),
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => _DurationSheet(initial: initial),
    );

class _DurationSheet extends StatefulWidget {
  const _DurationSheet({required this.initial});

  final int initial;

  @override
  State<_DurationSheet> createState() => _DurationSheetState();
}

class _DurationSheetState extends State<_DurationSheet> {
  late int _minutes = widget.initial.clamp(
    FocusDurations.min,
    FocusDurations.max,
  );

  void _set(int minutes) => setState(
    () => _minutes = minutes.clamp(FocusDurations.min, FocusDurations.max),
  );

  void _minus() {
    if (_minutes <= FocusDurations.sheetMin) {
      _set(FocusDurations.min);
      return;
    }
    _set(_roundDown(_minutes - 1));
  }

  void _plus() {
    if (_minutes < FocusDurations.sheetMin) {
      _set(FocusDurations.sheetMin);
      return;
    }
    _set(_roundDown(_minutes) + FocusDurations.step);
  }

  int _roundDown(int minutes) => minutes - minutes % FocusDurations.step;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final insets = MediaQuery.paddingOf(context);
    final atMin = _minutes <= FocusDurations.min;
    final atMax = _minutes >= FocusDurations.max;
    final sliderValue = _minutes
        .clamp(FocusDurations.sheetMin, FocusDurations.max)
        .toDouble();

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22 + insets.left,
          12,
          22 + insets.right,
          30,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.line,
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                ),
                child: const SizedBox(width: 40, height: 5),
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(
                'Custom duration',
                style: FocapText.titleSmall.copyWith(
                  fontSize: 22,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Anywhere from 5 minutes to 4 hours.',
              style: FocapText.bodySmall.copyWith(color: colors.soft),
            ),
            const SizedBox(height: 20),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: const BorderRadius.all(Radius.circular(22)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    _StepButton(
                      label: '−',
                      semanticsLabel: 'Five minutes less',
                      filled: false,
                      onTap: atMin ? null : _minus,
                      shadow: FocapShape.softShadow(brightness),
                    ),
                    Expanded(
                      child: Semantics(
                        label: FocusDurations.spoken(_minutes),
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$_minutes',
                                maxLines: 1,
                                style: FocapText.title.copyWith(
                                  fontSize: 48,
                                  height: 1.5,
                                  color: colors.ink,
                                ),
                              ),
                            ),
                            Text(
                              FocusDurations.spoken(_minutes),
                              textAlign: TextAlign.center,
                              style: FocapText.label.copyWith(
                                color: colors.soft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _StepButton(
                      label: '+',
                      semanticsLabel: 'Five minutes more',
                      filled: true,
                      onTap: atMax ? null : _plus,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                activeTrackColor: colors.accent,
                inactiveTrackColor: colors.off,
                thumbColor: colors.accent,
                overlayColor: colors.accent.withValues(alpha: 0.12),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                trackShape: const RoundedRectSliderTrackShape(),
                activeTickMarkColor: Colors.transparent,
                inactiveTickMarkColor: Colors.transparent,
                showValueIndicator: ShowValueIndicator.never,
                padding: EdgeInsets.zero,
              ),
              child: Slider(
                value: sliderValue,
                min: FocusDurations.sheetMin.toDouble(),
                max: FocusDurations.max.toDouble(),
                divisions:
                    (FocusDurations.max - FocusDurations.sheetMin) ~/
                    FocusDurations.step,
                semanticFormatterCallback: (_) =>
                    FocusDurations.spoken(_minutes),
                onChanged: (value) => _set(value.round()),
              ),
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final mark in const ['5m', '1h', '2h', '3h', '4h'])
                    Text(
                      mark,
                      style: FocapText.label.copyWith(
                        fontSize: 11,
                        color: colors.soft,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _SheetButton(
                    label: 'Cancel',
                    filled: false,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetButton(
                    label: 'Set $_minutes min',
                    filled: true,
                    onTap: () => Navigator.of(context).pop(_minutes),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.semanticsLabel,
    required this.filled,
    required this.onTap,
    this.shadow,
  });

  final String label;
  final String semanticsLabel;
  final bool filled;
  final VoidCallback? onTap;
  final List<BoxShadow>? shadow;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: radius, boxShadow: shadow),
          child: Material(
            color: filled ? colors.accent : colors.surface,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: SizedBox.square(
                dimension: 52,
                child: Center(
                  child: Text(
                    label,
                    style: FocapText.body.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w500,
                      color: filled ? colors.onAccent : colors.ink,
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

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      child: Material(
        color: filled ? colors.accent : colors.bg,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: FocapText.row.copyWith(
                    color: filled ? colors.onAccent : colors.ink,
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

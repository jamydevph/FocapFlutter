import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';

class StartSwitchesSection extends ConsumerWidget {
  const StartSwitchesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final switches = ref.watch(startDebugSwitchesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Start switches',
          style: FocapText.row.copyWith(color: colors.ink),
        ),
        Text(
          'Each one is used up by the next Start focus.',
          style: FocapText.bodySmall.copyWith(color: colors.soft),
        ),
        for (final (label, flag) in [
          ('Fail next start', switches.failNextStart),
          ('Refuse next start', switches.refuseNextStart),
        ])
          ValueListenableBuilder<bool>(
            valueListenable: flag,
            builder: (context, on, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                label,
                style: FocapText.body.copyWith(color: colors.ink),
              ),
              value: on,
              onChanged: (value) => flag.value = value,
            ),
          ),
      ],
    );
  }
}

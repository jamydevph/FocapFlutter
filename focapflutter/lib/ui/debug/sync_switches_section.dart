import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/data/repositories/sync_repository_provider.dart';

class SyncSwitchesSection extends ConsumerWidget {
  const SyncSwitchesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final switches = ref.watch(syncDebugSwitchesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Sync switches', style: FocapText.row.copyWith(color: colors.ink)),
        Text(
          'Each one stays on until Focap is killed, even across Log out.',
          style: FocapText.bodySmall.copyWith(color: colors.soft),
        ),
        for (final (label, flag) in [
          ('Fail history pull', switches.failHistoryPull),
          ('Fail sync pushes', switches.failSyncPushes),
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

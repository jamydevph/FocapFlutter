import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/data/repositories/profile_repository_provider.dart';

class ProfileSwitchesSection extends ConsumerWidget {
  const ProfileSwitchesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final hold = ref.watch(profileDebugSwitchesProvider).holdProfileSaves;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Profile switches',
          style: FocapText.row.copyWith(color: colors.ink),
        ),
        Text(
          'Stays on until Focap is killed. A held save sends nothing.',
          style: FocapText.bodySmall.copyWith(color: colors.soft),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: hold,
          builder: (context, on, _) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Hold profile saves',
              style: FocapText.body.copyWith(color: colors.ink),
            ),
            value: on,
            onChanged: (value) => hold.value = value,
          ),
        ),
      ],
    );
  }
}

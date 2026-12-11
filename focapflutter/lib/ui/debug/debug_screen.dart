import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_routes.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_shape.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/ui/debug/debug_view_model.dart';
import 'package:focapflutter/ui/debug/profile_switches_section.dart';
import 'package:focapflutter/ui/debug/session_rules_debug_section.dart';
import 'package:focapflutter/ui/debug/start_switches_section.dart';
import 'package:focapflutter/ui/debug/sync_switches_section.dart';
import 'package:go_router/go_router.dart';

class DebugScreen extends ConsumerWidget {
  const DebugScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final state = ref.watch(debugViewModelProvider);
    final viewModel = ref.read(debugViewModelProvider.notifier);
    final event = state.lastAccessibilityEvent;
    final service = state.accessibilityService;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Debug tools'),
        actions: [
          TextButton(
            onPressed: () => context.push(AppRoutes.debugTokens),
            child: const Text('Tokens'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'Blocker: ${state.platformName}',
              style: FocapText.row.copyWith(color: colors.ink),
            ),
            const SizedBox(height: 4),
            Text(
              'Accessibility service: ${service ?? 'checking…'}',
              style: FocapText.row.copyWith(
                color: service == 'on' ? colors.okText : colors.danger,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'accessibilityChanged: ${event ?? 'no event yet'}',
              style: FocapText.bodySmall.copyWith(color: colors.soft),
            ),
            const SizedBox(height: 4),
            Text(
              'Account: ${state.account}',
              style: FocapText.bodySmall.copyWith(color: colors.soft),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: state.signingOut ? null : viewModel.signOut,
                child: const Text('Sign out'),
              ),
            ),
            Text(
              'Local data: ${state.localData}',
              style: FocapText.bodySmall.copyWith(color: colors.soft),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: state.writingLocalData
                      ? null
                      : viewModel.toggleTestSelection,
                  child: const Text('Toggle Calendar pick'),
                ),
                TextButton(
                  onPressed: state.writingLocalData
                      ? null
                      : viewModel.writeDummySession,
                  child: const Text('Write a dummy session'),
                ),
                TextButton(
                  onPressed: state.writingLocalData
                      ? null
                      : () =>
                            viewModel.leavePendingSession(nativeStarted: true),
                  child: const Text('Leave pending, native started'),
                ),
                TextButton(
                  onPressed: state.writingLocalData
                      ? null
                      : () =>
                            viewModel.leavePendingSession(nativeStarted: false),
                  child: const Text('Leave pending, no native'),
                ),
                TextButton(
                  onPressed: state.writingLocalData ? null : viewModel.pushNow,
                  child: const Text('Push sessions now'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const StartSwitchesSection(),
            const SizedBox(height: 8),
            const SyncSwitchesSection(),
            const SizedBox(height: 8),
            const ProfileSwitchesSection(),
            const SizedBox(height: 8),
            const SessionRulesDebugSection(),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: state.running.isEmpty ? viewModel.runAll : null,
                child: const Text('Run every check'),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Calls that open a system screen run only on their own tap.',
              style: FocapText.bodySmall.copyWith(color: colors.soft),
            ),
            const SizedBox(height: 16),
            for (final call in DebugViewModel.calls)
              _CallTile(
                call: call,
                result: state.results[call.name],
                running: state.running.contains(call.name),
                onRun: () => viewModel.run(call),
              ),
            if (state.results.containsKey(
              DebugViewModel.installedAppsCall,
            )) ...[
              const SizedBox(height: 14),
              Text(
                'Installed apps (${state.installedApps.length})',
                style: FocapText.row.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 8),
              for (final app in state.installedApps) _AppRow(app: app),
            ],
          ],
        ),
      ),
    );
  }
}

class _CallTile extends StatelessWidget {
  const _CallTile({
    required this.call,
    required this.result,
    required this.running,
    required this.onRun,
  });

  final DebugCall call;
  final String? result;
  final bool running;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final failed = result?.startsWith('error') ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        borderRadius: FocapShape.button,
        child: InkWell(
          borderRadius: FocapShape.button,
          onTap: running ? null : onRun,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        call.name,
                        style: FocapText.row.copyWith(color: colors.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        running ? 'running…' : result ?? 'not run',
                        style: FocapText.bodySmall.copyWith(
                          color: failed ? colors.danger : colors.soft,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.play_arrow_rounded, color: colors.accentText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({required this.app});

  final AppInfo app;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final iconCacheWidth = (36 * MediaQuery.devicePixelRatioOf(context))
        .round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 36,
            child: app.icon.isEmpty
                ? Icon(Icons.apps_rounded, color: colors.soft)
                : Image.memory(
                    app.icon,
                    gaplessPlayback: true,
                    cacheWidth: iconCacheWidth,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FocapText.row.copyWith(color: colors.ink),
                ),
                Text(
                  app.packageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FocapText.bodySmall.copyWith(color: colors.soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:focapflutter/core/theme/app_colors.dart';
import 'package:focapflutter/core/theme/app_typography.dart';
import 'package:focapflutter/ui/settings/settings_view_model.dart';

class SettingsCard extends StatelessWidget {
  const SettingsCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surface,
      borderRadius: const BorderRadius.all(Radius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class SettingsAccountCard extends StatelessWidget {
  const SettingsAccountCard({
    required this.card,
    required this.onEdit,
    super.key,
  });

  final AccountCard card;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final subtitle = card.subtitle;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      child: Material(
        color: colors.hero,
        child: Stack(
          children: [
            Positioned(
              top: -60,
              right: -60,
              child: IgnorePointer(
                child: Container(
                  width: 188,
                  height: 188,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0x2E8B85FF),
                      width: 14,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 8, 18),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(18),
                        ),
                      ),
                      child: Text(
                        card.initial,
                        style: FocapText.row.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: colors.onAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          card.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FocapText.row.copyWith(
                            fontSize: 17,
                            height: 1.5,
                            color: FocapColors.onHero,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FocapText.bodySmall.copyWith(
                              color: FocapColors.onHeroSoft,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Edit profile',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onEdit,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Center(
                          child: Text(
                            'Edit',
                            style: FocapText.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                              color: FocapColors.onHeroSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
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

class _RowIcon extends StatelessWidget {
  const _RowIcon({
    required this.icon,
    required this.fill,
    required this.foreground,
  });

  final IconData icon;
  final Color fill;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Icon(icon, size: 18, color: foreground),
      ),
    );
  }
}

BoxDecoration _divider(BuildContext context) => BoxDecoration(
  border: Border(bottom: BorderSide(color: context.colors.hairline)),
);

TextStyle _rowLabel(BuildContext context) => FocapText.row.copyWith(
  fontWeight: FontWeight.w500,
  height: 1.5,
  color: context.colors.ink,
);

class SettingsAccessibilityRow extends StatelessWidget {
  const SettingsAccessibilityRow({
    required this.on,
    required this.onTap,
    super.key,
  });

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fill = on ? colors.ok : colors.block;
    final foreground = on ? colors.okText : colors.blockText;
    return DecoratedBox(
      decoration: _divider(context),
      child: Semantics(
        button: true,
        label: 'Accessibility, ${on ? 'on' : 'off'}',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                _RowIcon(
                  icon: Icons.accessibility_new_rounded,
                  fill: fill,
                  foreground: foreground,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Accessibility', style: _rowLabel(context)),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: const BorderRadius.all(Radius.circular(999)),
                  ),
                  child: Text(
                    on ? 'On' : 'Off',
                    style: FocapText.label.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                      color: foreground,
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

@immutable
class SoundNote {
  const SoundNote({
    required this.message,
    required this.link,
    required this.onTap,
  });

  final String message;
  final String link;
  final VoidCallback onTap;
}

class SettingsSoundRow extends StatelessWidget {
  const SettingsSoundRow({
    required this.on,
    required this.note,
    required this.onChanged,
    super.key,
  });

  final bool on;
  final SoundNote? note;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final note = this.note;
    final small = FocapText.label.copyWith(height: 1.5);
    return DecoratedBox(
      decoration: _divider(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            _RowIcon(
              icon: Icons.notifications_none_rounded,
              fill: colors.accentSoft,
              foreground: colors.accentText,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Session-end sound', style: _rowLabel(context)),
                  if (note != null) ...[
                    Text(
                      note.message,
                      style: small.copyWith(
                        fontWeight: FontWeight.w400,
                        color: colors.soft,
                      ),
                    ),
                    Semantics(
                      link: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: note.onTap,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            note.link,
                            style: small.copyWith(color: colors.accentText),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            FocapSwitch(
              value: on,
              label: 'Session-end sound',
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class FocapSwitch extends StatelessWidget {
  const FocapSwitch({
    required this.value,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      onTap: () => onChanged(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 46,
              height: 28,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: value ? colors.accent : colors.off,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
              ),
              child: const SizedBox(
                width: 22,
                height: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFFFFFFF),
                    shape: BoxShape.circle,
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

class SettingsThemeRow extends StatelessWidget {
  const SettingsThemeRow({
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = [
    (ThemeMode.light, 'Light'),
    (ThemeMode.dark, 'Dark'),
    (ThemeMode.system, 'Auto'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          _RowIcon(
            icon: Icons.contrast_rounded,
            fill: colors.accentSoft,
            foreground: colors.accentText,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('Theme', style: _rowLabel(context))),
          const SizedBox(width: 12),
          Flexible(
            flex: 0,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (index, (option, label))
                        in _options.indexed) ...[
                      if (index > 0) const SizedBox(width: 2),
                      _ThemeSegment(
                        label: label,
                        selected: option == mode,
                        onTap: () => onChanged(option),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  const _ThemeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Theme $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.surface : null,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
            ),
            child: Text(
              label,
              style: FocapText.label.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: selected ? colors.ink : colors.soft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsActionRow extends StatelessWidget {
  const SettingsActionRow({
    required this.label,
    required this.onTap,
    super.key,
    this.icon,
    this.danger = false,
    this.divider = true,
  });

  final String label;
  final IconData? icon;
  final bool danger;
  final bool divider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = this.icon;
    return DecoratedBox(
      decoration: divider ? _divider(context) : const BoxDecoration(),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      label,
                      style: danger
                          ? FocapText.row.copyWith(
                              height: 1.5,
                              color: colors.danger,
                            )
                          : _rowLabel(context),
                    ),
                  ),
                ),
                if (icon != null) Icon(icon, size: 18, color: colors.soft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

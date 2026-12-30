import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_switch.dart';
import '../../../../core/widgets/segmented_control.dart';

class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 40),
      child: Text(
        label,
        style: AppTextStyles.label(AppColors.secondary(brightness)),
      ),
    );
  }
}

class SettingsInlineRow<T> extends StatelessWidget {
  const SettingsInlineRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.semanticLabel,
  });

  final NunuGlyph icon;
  final String label;
  final T value;
  final List<SegmentedItem<T>> items;
  final ValueChanged<T> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final labelText = Text(
      label,
      maxLines: stacked ? null : 1,
      softWrap: stacked,
      style: AppTextStyles.bodyLarge(AppColors.ink(brightness)),
    );
    final control = SegmentedControl<T>(
      value: value,
      items: items,
      onChanged: onChanged,
      semanticLabel: semanticLabel,
      width: stacked ? null : 184,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(16, stacked ? 8 : 0, 16, stacked ? 8 : 0),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      NunuIcon(icon, size: 22, color: AppColors.secondary(brightness)),
                      const SizedBox(width: 10),
                      Expanded(child: labelText),
                    ],
                  ),
                  const SizedBox(height: 8),
                  control,
                ],
              )
            : Row(
                children: [
                  NunuIcon(icon, size: 22, color: AppColors.secondary(brightness)),
                  const SizedBox(width: 10),
                  Expanded(child: labelText),
                  control,
                ],
              ),
      ),
    );
  }
}

class SettingsStackedSensitivityRow<T> extends StatelessWidget {
  const SettingsStackedSensitivityRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.semanticLabel,
  });

  final NunuGlyph icon;
  final String label;
  final T value;
  final List<SegmentedItem<T>> items;
  final ValueChanged<T> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 108),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 28),
              child: Row(
                children: [
                  NunuIcon(icon, size: 22, color: AppColors.secondary(brightness)),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      style: AppTextStyles.bodyLarge(AppColors.ink(brightness)),
                    ),
                  ),
                ],
              ),
            ),
            // Track is 44, centred in the 48 hit box, so the track starts at 50.
            SizedBox(height: MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 8 : 6),
            SegmentedControl<T>(
              value: value,
              items: items,
              onChanged: onChanged,
              semanticLabel: semanticLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  final NunuGlyph icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
        child: Row(
          children: [
            NunuIcon(icon, size: 22, color: AppColors.secondary(brightness)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyLarge(AppColors.ink(brightness)),
                  ),
                  Text(
                    subtitle,
                    style: AppTextStyles.label(AppColors.secondary(brightness))
                        .copyWith(
                      fontWeight: FontWeight.w400,
                      fontVariations: const [FontVariation('wght', 400)],
                    ),
                  ),
                ],
              ),
            ),
            NunuSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: semanticLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPrivacyRow extends StatelessWidget {
  const SettingsPrivacyRow({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Semantics(
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: NunuCard(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  NunuIcon(
                    NunuGlyph.shield,
                    size: 22,
                    color: AppColors.secondary(brightness),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      style: AppTextStyles.bodyLarge(AppColors.ink(brightness)),
                    ),
                  ),
                  NunuIcon(
                    NunuGlyph.chevronForward,
                    size: 22,
                    color: AppColors.secondary(brightness),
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

class SettingsGroupedCard extends StatelessWidget {
  const SettingsGroupedCard({super.key, required this.children, this.height});

  final List<Widget> children;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xl),
      child: NunuCard(
        child: height == null
            ? body
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: height!),
                child: body,
              ),
      ),
    );
  }
}
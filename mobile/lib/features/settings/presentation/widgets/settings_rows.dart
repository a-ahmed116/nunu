import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_switch.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../../core/widgets/segmented_control.dart';

class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        label,
        style: AppTextStyles.copy(
          AppColors.of(context).ink,
          15,
          weight: 600,
          height: 1.27,
        ),
      ),
    );
  }
}

class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.children,
    required this.gap,
    this.vertical = 10,
    this.bottom,
  });

  final List<Widget> children;
  final double gap;
  final double vertical;
  final double? bottom;

  @override
  Widget build(BuildContext context) {
    return NunuCard(
      padding: EdgeInsets.fromLTRB(16, vertical, 16, bottom ?? vertical),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      ),
    );
  }
}

class SettingsRowLabel extends StatelessWidget {
  const SettingsRowLabel({super.key, required this.icon, required this.label});

  final NunuGlyph icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.of(context).ink;
    return Row(
      children: [
        NunuIcon(icon, size: 22, color: ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.copy(ink, 16, height: 1.35),
          ),
        ),
      ],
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
    required this.width,
  });

  final NunuGlyph icon;
  final String label;
  final T value;
  final List<SegmentedItem<T>> items;
  final ValueChanged<T> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    final heading = SettingsRowLabel(icon: icon, label: label);
    Widget control(double? width) => SegmentedControl<T>(
      value: value,
      items: items,
      onChanged: onChanged,
      semanticLabel: label,
      width: width,
    );
    if (context.largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [heading, const SizedBox(height: 8), control(null)],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final space = constraints.maxWidth - width;
        return Row(
          children: [
            Expanded(child: heading),
            const SizedBox(width: 8),
            control(space < 100 ? constraints.maxWidth - 108 : width),
          ],
        );
      },
    );
  }
}

class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final NunuGlyph icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(child: SettingsRowLabel(icon: icon, label: title)),
          const SizedBox(width: 8),
          NunuSwitch(value: value, onChanged: onChanged, semanticLabel: title),
        ],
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
    return NunuTap(
      label: label,
      onPressed: onPressed,
      child: NunuCard(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: SettingsRowLabel(
                    icon: NunuGlyph.shield,
                    label: label,
                  ),
                ),
                NunuIcon(
                  NunuGlyph.chevronForward,
                  size: 20,
                  color: AppColors.of(context).ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

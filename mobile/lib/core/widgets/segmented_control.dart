import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/large_text.dart';

class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.semanticLabel,
    this.width,
  });

  final T value;
  final List<SegmentedItem<T>> items;
  final ValueChanged<T> onChanged;
  final String semanticLabel;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    if (context.largeText) {
      return Semantics(
        label: semanticLabel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _Segment(
                hitHeight: math.max(AppSpacing.minTouch, 22 * scale + 16),
                pillHeight: math.max(44.0, 22 * scale + 12),
                label: items[i].label,
                selected: items[i].value == value,
                fillTrack: true,
                onTap: () => onChanged(items[i].value),
              ),
            ],
          ],
        ),
      );
    }
    const trackHeight = 44.0;
    const pillHeight = 44.0;
    const hitHeight = AppSpacing.minTouch;
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: width,
        height: hitHeight,
        child: Center(
          child: Container(
            width: width,
            height: trackHeight,
            decoration: BoxDecoration(
              color: AppColors.of(context).segment,
              borderRadius: BorderRadius.circular(trackHeight / 2),
            ),
            child: Row(
              children: [
                for (final item in items)
                  Expanded(
                    child: OverflowBox(
                      maxHeight: hitHeight,
                      child: _Segment(
                        hitHeight: hitHeight,
                        pillHeight: pillHeight,
                        label: item.label,
                        selected: item.value == value,
                        fillTrack: false,
                        onTap: () => onChanged(item.value),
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

class SegmentedItem<T> {
  const SegmentedItem({required this.value, required this.label});

  final T value;
  final String label;
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.hitHeight,
    required this.pillHeight,
    required this.fillTrack,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double hitHeight;
  final double pillHeight;
  final bool fillTrack;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: hitHeight,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: pillHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? palette.primary
                    : fillTrack
                    ? palette.segment
                    : null,
                borderRadius: BorderRadius.circular(pillHeight / 2),
              ),
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: AppTextStyles.copy(
                  selected ? palette.onPrimary : palette.ink,
                  14,
                  weight: 600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

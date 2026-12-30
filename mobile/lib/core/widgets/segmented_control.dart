import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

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
    final brightness = Theme.of(context).brightness;
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: width,
        height: AppSpacing.minTouch,
        child: Center(
          child: Container(
            width: width,
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.track(brightness),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                for (final item in items)
                  Expanded(
                    child: OverflowBox(
                      maxHeight: AppSpacing.minTouch,
                      child: _Segment(
                        label: item.label,
                        selected: item.value == value,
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
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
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
          height: AppSpacing.minTouch,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.selected(brightness) : null,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: selected
                    ? AppTextStyles.labelStrong(AppColors.onSelected(brightness))
                    : AppTextStyles.label(AppColors.ink(brightness)).copyWith(
                        fontWeight: FontWeight.w400,
                        fontVariations: const [FontVariation('wght', 400)],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

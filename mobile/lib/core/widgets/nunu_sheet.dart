import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NunuSheet extends StatelessWidget {
  const NunuSheet({
    super.key,
    required this.child,
    this.semanticLabel,
    this.showHandle = true,
    this.onHandleTap,
  });

  final Widget child;
  final String? semanticLabel;
  final bool showHandle;
  final VoidCallback? onHandleTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      container: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 0, 17, 17),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.sheet,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppSpacing.sheetRadius),
              bottom: Radius.circular(AppSpacing.sheetRadiusBottom),
            ),
            border: Border.all(color: AppColors.sheetBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showHandle)
                GestureDetector(
                  onTap: onHandleTap,
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox(
                    height: 40,
                    width: 120,
                    child: Center(
                      child: SizedBox(
                        width: 36,
                        height: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.handle,
                            borderRadius: BorderRadius.all(Radius.circular(2)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

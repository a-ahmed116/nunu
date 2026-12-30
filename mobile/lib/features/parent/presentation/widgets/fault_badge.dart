import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/nunu_icons.dart';

class FaultBadge extends StatelessWidget {
  const FaultBadge({super.key, required this.glyph, this.scale = 1});

  final NunuGlyph glyph;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = 72 * scale;
    return Center(
      child: Transform.translate(
        offset: Offset(-4 * scale, -13.5 * scale),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.groundDark,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.amberDark, width: 2),
          ),
          child: NunuIcon(glyph, size: 34 * scale, color: AppColors.amberDark),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'nunu_icons.dart';

class FaultBadge extends StatelessWidget {
  const FaultBadge({super.key, required this.glyph});

  final NunuGlyph glyph;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        child: Transform.translate(
          offset: const Offset(-4, -13.5),
          child: Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.groundDark,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.amberDark, width: 2),
            ),
            child: NunuIcon(glyph, size: 34, color: AppColors.amberDark),
          ),
        ),
      ),
    );
  }
}

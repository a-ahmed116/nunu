import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../svg_path.dart';
import 'design.dart';

void paintBaby(Canvas canvas, double x, double y, double scale) {
  canvas.save();
  canvas.translate(x, y);
  canvas.scale(scale);
  canvas.fill('M-30 6C-34 40-22 66 0 66S34 40 30 6Z', AppColors.white);
  canvas.line('M-29 24C-10 34 14 32 30 16', AppColors.coral, 4);
  canvas.dot(-10, 46, 3, AppColors.coral);
  canvas.dot(8, 50, 3, AppColors.coral);
  canvas.dot(2, 38, 3, AppColors.coral);
  canvas.dot(0, -8, 25, AppColors.babySkin);
  canvas.line('M-6-32c4-8 12-6 10 0', AppColors.babyHair, 4);
  canvas.line('M-14-8q5 5 9 0M5-8q5 5 9 0', AppColors.ink, 2.6);
  canvas.line('M-4 3q4 4 8 0', AppColors.ink, 2.4);
  final cheek = AppColors.cheek.withValues(alpha: 0.55);
  canvas.dot(-16, 0, 4, cheek);
  canvas.dot(16, 0, 4, cheek);
  canvas.restore();
}

void paintCrib(Canvas canvas, double x, double y, double w, double h) {
  canvas.box(x + 8, y + h - 26, w - 16, 16, 6, AppColors.cream);
  for (var i = 0; i < 7; i++) {
    final barX = (x + 14 + i * (w - 28) / 6).roundToDouble();
    canvas.drawLine(
      Offset(barX, y + 16),
      Offset(barX, y + h - 12),
      strokePaint(AppColors.white, 5),
    );
  }
  canvas.drawPath(
    svgPath('M${x + 6} ${y + 14}H${x + w - 6}M${x + 6} ${y + h - 10}H${x + w - 6}'),
    strokePaint(AppColors.white, 9),
  );
  canvas.drawPath(
    svgPath('M${x + 6} ${y - 10}V${y + h + 8}M${x + w - 6} ${y - 10}V${y + h + 8}'),
    strokePaint(AppColors.white, 10),
  );
}

void paintBabyPhone(Canvas canvas, double x, double y) {
  canvas.box(x, y, 24, 42, 6, AppColors.ink);
  canvas.dot(x + 12, y + 10, 4, AppColors.white);
  canvas.drawLine(
    Offset(x - 4, y + 46),
    Offset(x + 28, y + 46),
    strokePaint(AppColors.ink, 7),
  );
}

void paintParent(Canvas canvas, double x, double y, double scale) {
  canvas.save();
  canvas.translate(x, y);
  canvas.scale(scale);
  canvas.fill('M-58-6c0-34 18-54 58-54s58 20 58 54v66h-116Z', AppColors.coral);
  canvas.box(-72, 6, 28, 58, 14, AppColors.coral);
  canvas.box(44, 6, 28, 58, 14, AppColors.coral);
  canvas.fill('M-34 64c-2-38 6-54 34-54s36 16 34 54Z', AppColors.shirt);
  canvas.dot(0, -14, 24, AppColors.parentSkin);
  canvas.fill(
    'M-25-12c-4-24 10-34 26-34 18 0 28 14 24 34-6-4-10-10-12-16-10 6-24 8-32 6-2 4-3 8-6 10Z',
    AppColors.parentHair,
  );
  canvas.line('M-11-8v2M9-8v2', AppColors.ink, 4);
  canvas.line('M-6 0q5 5 10 0', AppColors.ink, 2.6);
  canvas.box(-13, 26, 26, 36, 6, AppColors.ink);
  canvas.box(-9, 30, 18, 28, 3, AppColors.phoneScreen);
  canvas.dot(-14, 46, 6, AppColors.parentSkin);
  canvas.dot(14, 46, 6, AppColors.parentSkin);
  canvas.restore();
}

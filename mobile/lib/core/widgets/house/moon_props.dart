import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'design.dart';
import 'moon_face.dart';

const double _propRadius = 86;

void paintMoonProp(Canvas canvas, MoonProp prop) {
  if (prop == MoonProp.none) return;
  canvas.save();
  canvas.scale(60 / _propRadius);
  canvas.translate(-195, -300);
  switch (prop) {
    case MoonProp.earmuffs:
      _earmuffs(canvas);
      _badge(canvas, 195, 374);
      canvas.line(
        'M-12-1c0 16 24 16 24 0M0 11v6M-15-15 15 17',
        AppColors.white,
        3,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(-6, -15, 6, 5, const Radius.circular(6)),
        strokePaint(AppColors.white, 3),
      );
    case MoonProp.cameraMask:
      _mask(canvas);
      _badge(canvas, 265, 370);
      canvas.line('M5-2l10-6V8L5 2M-16-16 14 16', AppColors.white, 3);
      canvas.drawRRect(
        RRect.fromLTRBR(-16, -9, 5, 9, const Radius.circular(4)),
        strokePaint(AppColors.white, 3),
      );
    case MoonProp.networkMask:
      _mask(canvas);
      _badge(canvas, 265, 370);
      canvas.translate(-18, -18);
      canvas.scale(1.5);
      canvas.line(
        'M2.5 9a15 15 0 0 1 5-3M11 5a15 15 0 0 1 10.5 4M6 13a10 10 0 0 1 3.5-2.2'
        'M14.5 11a10 10 0 0 1 3.5 2M9.5 16.5a5 5 0 0 1 5 0M12 20h.01M3 3l18 18',
        AppColors.white,
        2,
      );
    case MoonProp.none:
      break;
  }
  canvas.restore();
}

void _mask(Canvas canvas) {
  canvas.line('M111 276Q195 254 279 276', AppColors.ink, 7);
  canvas.fill(
    'M128 270q67-16 134 0c10 34-8 58-34 54-18-3-22-18-33-18s-15 15-33 18c-26 4-44-20-34-54Z',
    AppColors.coral,
  );
}

void _earmuffs(Canvas canvas) {
  canvas.line(
    'M112 290C104 176 286 176 278 290',
    AppColors.coral,
    14,
  );
  for (final x in const [112.0, 278.0]) {
    canvas.dot(x, 302, 32, AppColors.coralDeep);
    canvas.dot(x, 302, 18, AppColors.cheek);
  }
}

void _badge(Canvas canvas, double x, double y) {
  canvas.translate(x, y);
  canvas.dot(0, 0, 32, AppColors.ink);
}

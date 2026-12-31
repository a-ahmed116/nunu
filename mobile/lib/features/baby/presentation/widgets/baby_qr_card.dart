import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/moon_face.dart';

class BabyQrCard extends StatelessWidget {
  const BabyQrCard({super.key, required this.qr, required this.side});

  final String qr;
  final double side;

  @override
  Widget build(BuildContext context) {
    final scale = side / 260;
    final quiet = side * 4 / (_moduleCount(qr) + 8);
    return SizedBox(
      width: side,
      height: side + 74 * scale,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          MoonFace(radius: 44 * scale, mood: MoonMood.awake),
          Positioned(
            top: 74 * scale,
            child: Container(
              key: const Key('baby-qr'),
              width: side,
              height: side,
              padding: EdgeInsets.all(quiet),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(32),
              ),
              child: ExcludeSemantics(
                child: QrImageView(
                  data: qr,
                  version: QrVersions.auto,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  padding: EdgeInsets.zero,
                  backgroundColor: AppColors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppColors.ink,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 61 * scale,
            child: CustomPaint(
              size: Size(90 * scale, 13 * scale),
              painter: const _PawsPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

class _PawsPainter extends CustomPainter {
  const _PawsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 90);
    canvas.fill(
      'M0 13a15 13 0 0 1 30 0ZM60 13a15 13 0 0 1 30 0Z',
      AppColors.moon,
    );
  }

  @override
  bool shouldRepaint(covariant _PawsPainter oldDelegate) => false;
}

int _moduleCount(String qr) {
  final result = QrValidator.validate(
    data: qr,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
  );
  return result.qrCode?.moduleCount ?? 29;
}

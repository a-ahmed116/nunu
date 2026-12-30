import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/video_surface.dart';

class ScanView extends StatelessWidget {
  const ScanView({
    super.key,
    required this.onBack,
    this.preview,
    this.invalid = false,
  });

  final VoidCallback onBack;
  final ImageProvider? preview;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AlwaysDark(
      child: Material(
        color: AppColors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final title = invalid ? l10n.scanInvalid : l10n.scanTitle;
            final titleStyle = AppTextStyles.display(AppColors.inkDark)
                .copyWith(height: 48 / 30);
            final painter = TextPainter(
              text: TextSpan(text: title, style: titleStyle),
              textAlign: TextAlign.center,
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: constraints.maxWidth - 80);
            final titleHeight = painter.height;
            final bottom = math
                .max(MediaQuery.paddingOf(context).bottom, 16)
                .toDouble();
            final minFrameTop = MediaQuery.paddingOf(context).top + 56;
            final designSide = math.min(260.0, constraints.maxWidth - 48);
            final designFrameTop = constraints.maxHeight * 292 / 844;
            final designTitleTop = constraints.maxHeight * 592 / 844;
            final fitsDesign =
                designTitleTop >= designFrameTop + designSide + 16 &&
                designTitleTop + titleHeight <= constraints.maxHeight - bottom;
            var side = designSide;
            var frameTop = designFrameTop;
            var titleTop = designTitleTop;
            var previewHeight = constraints.maxHeight;
            if (!fitsDesign) {
              titleTop = math.max(
                minFrameTop + 136,
                constraints.maxHeight - bottom - titleHeight,
              );
              previewHeight = titleTop - 16;
              side = math.min(designSide, previewHeight - minFrameTop);
              frameTop =
                  minFrameTop +
                  math.max(0, (previewHeight - minFrameTop - side) / 2);
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: previewHeight,
                    child: ClipRect(child: VideoSurface(preview: preview)),
                  ),
                ),
                if (!fitsDesign)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: constraints.maxHeight - previewHeight,
                      child: const ColoredBox(color: AppColors.black),
                    ),
                  ),
                CustomPaint(
                  painter: _ScanFramePainter(
                    frame: Rect.fromCenter(
                      center: Offset(
                        constraints.maxWidth / 2,
                        frameTop + side / 2,
                      ),
                      width: side,
                      height: side,
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: math.max(0, MediaQuery.paddingOf(context).top - 3),
                  start: 26,
                  child: RoundIconButton(
                    glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                    semanticLabel: l10n.back,
                    onPressed: onBack,
                    style: RoundIconStyle.camera,
                  ),
                ),
                PositionedDirectional(
                  start: 40,
                  end: 40,
                  top: titleTop,
                  bottom: bottom,
                  child: SingleChildScrollView(
                    child: BalancedText(
                      invalid ? l10n.scanInvalid : l10n.scanTitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display(AppColors.inkDark)
                          .copyWith(height: 48 / 30),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter({required this.frame});

  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(frame, const Radius.circular(36));
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hole);
    canvas.drawPath(dim, Paint()..color = AppColors.cameraFill);
    canvas.drawRRect(
      hole,
      Paint()
        ..color = AppColors.mintDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter oldDelegate) =>
      oldDelegate.frame != frame;
}

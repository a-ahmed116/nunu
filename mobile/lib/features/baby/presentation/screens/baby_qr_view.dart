import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/secondary_button.dart';

class BabyQrView extends StatelessWidget {
  const BabyQrView({
    super.key,
    required this.qr,
    required this.onBack,
    required this.onHide,
  });

  final String qr;
  final VoidCallback onBack;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final modules = _moduleCount(qr);
    final bottom = MediaQuery.paddingOf(context).bottom + 14 > 48
        ? MediaQuery.paddingOf(context).bottom + 14
        : 48.0;
    return AlwaysDark(
      child: Material(
        color: AppColors.groundDark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  sortKey: const OrdinalSortKey(1),
                  child: Column(
                    children: [
                      SizedBox(height: constraints.maxHeight * 188 / 844),
                      Expanded(
                        child: Column(
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 280,
                                  maxHeight: 280,
                                ),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: LayoutBuilder(
                                    builder: (context, box) {
                                      final quiet =
                                          box.maxWidth * 4 / (modules + 8);
                                      return Container(
                                        key: const Key('baby-qr'),
                                        padding: EdgeInsets.all(quiet),
                                        decoration: BoxDecoration(
                                          color: AppColors.cream,
                                          borderRadius: BorderRadius.circular(
                                            32,
                                          ),
                                        ),
                                        child: ExcludeSemantics(
                                          child: QrImageView(
                                            data: qr,
                                            version: QrVersions.auto,
                                            errorCorrectionLevel:
                                                QrErrorCorrectLevel.M,
                                            padding: EdgeInsets.zero,
                                            backgroundColor: AppColors.cream,
                                            eyeStyle: const QrEyeStyle(
                                              eyeShape: QrEyeShape.square,
                                              color: AppColors.inkOnCream,
                                            ),
                                            dataModuleStyle:
                                                const QrDataModuleStyle(
                                                  dataModuleShape:
                                                      QrDataModuleShape.square,
                                                  color: AppColors.inkOnCream,
                                                ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48,
                              ),
                              child: withDisplayTextScale(
                                context,
                                BalancedText(
                                  l10n.babyQrTitle,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.display(
                                    AppColors.inkDark,
                                  ).copyWith(height: 48 / 30),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(24, 0, 24, bottom),
                        child: SecondaryButton(
                          label: l10n.hideQr,
                          onPressed: onHide,
                        ),
                      ),
                    ],
                  ),
                ),
                const EdgeRim(state: EdgeRimState.waiting),
                PositionedDirectional(
                  top: math.max(0, MediaQuery.paddingOf(context).top - 3),
                  start: 26,
                  child: RoundIconButton(
                    glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                    semanticLabel: l10n.back,
                    onPressed: onBack,
                    sortKey: const OrdinalSortKey(0),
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

int _moduleCount(String qr) {
  final result = QrValidator.validate(
    data: qr,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
  );
  return result.qrCode?.moduleCount ?? 29;
}

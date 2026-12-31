import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/hill_panel.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../widgets/scan_frame.dart';

class ScanView extends StatelessWidget {
  const ScanView({
    super.key,
    required this.onBack,
    this.preview,
    this.invalid = false,
  });

  final VoidCallback onBack;
  final Widget? preview;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlwaysDark(
      child: Material(
        color: AppColors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final squeeze = math.min(1.0, constraints.maxHeight / designHeight);
            return Stack(
              fit: StackFit.expand,
              children: [
                VideoSurface(preview: preview),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: designTop(context, 76 * squeeze),
                        ),
                        child: ScanFrame(
                          side: 232 * constraints.maxWidth / designWidth,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.55,
                      ),
                      child: HillPanel(
                        crest: const MoonFace(radius: 24, mood: MoonMood.awake),
                        crestSize: 48,
                        crestLift: 0,
                        child: Semantics(
                          sortKey: const OrdinalSortKey(1),
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              45,
                              26 * squeeze,
                              45,
                              87 * squeeze + bottomExtra(context),
                            ),
                            child: withDisplayTextScale(
                              context,
                              BalancedText(
                                invalid ? l10n.scanInvalid : l10n.scanTitle,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.heading(
                                  AppColors.cream,
                                  23,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                PageBackButton(onPressed: onBack),
              ],
            );
          },
        ),
      ),
    );
  }
}

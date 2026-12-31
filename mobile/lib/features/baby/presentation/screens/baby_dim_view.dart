import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../bloc/baby_state.dart';

class BabyDimView extends StatelessWidget {
  const BabyDimView({
    super.key,
    required this.state,
    required this.onShowCamera,
  });

  final BabyState state;
  final VoidCallback onShowCamera;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glow = state.glow;
    return AlwaysDark(
      child: Material(
        color: state.lamp
            ? AppColors.lamp
            : glow
            ? AppColors.glow
            : AppColors.black,
        child: Semantics(
          button: true,
          label: l10n.dimHint,
          onTap: onShowCamera,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onShowCamera,
            child: state.lamp
                ? const SizedBox.expand()
                : Align(
                    alignment: const Alignment(0, -0.072),
                    child: Transform.translate(
                      key: const Key('baby-dim-shift'),
                      offset: Offset(
                        state.dimX.toDouble(),
                        state.dimY.toDouble(),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const MoonFace(radius: 40, style: MoonStyle.outline),
                          const SizedBox(height: 18),
                          Text(
                            l10n.connected,
                            style: AppTextStyles.heading(
                              glow ? AppColors.cream : AppColors.dimTitle,
                              24,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: BalancedText(
                              l10n.dimHint,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.copy(
                                glow ? AppColors.cream : AppColors.dimHint,
                                15,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

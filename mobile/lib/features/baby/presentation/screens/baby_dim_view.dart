import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/nunu_icons.dart';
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
            : AppColors.dimGround,
        child: Semantics(
          button: true,
          label: l10n.dimHint,
          onTap: onShowCamera,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onShowCamera,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (!state.lamp)
                  Center(
                    child: Transform.translate(
                      key: const Key('baby-dim-shift'),
                      offset: Offset(
                        state.dimX.toDouble(),
                        state.dimY.toDouble(),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: glow
                                    ? AppColors.cream
                                    : AppColors.mint45,
                                width: 1.5,
                              ),
                            ),
                            child: NunuIcon(
                              NunuGlyph.camera,
                              size: 36,
                              color: glow ? AppColors.cream : AppColors.mint85,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            l10n.connected,
                            style: AppTextStyles.dimTitle(
                              glow ? AppColors.cream : AppColors.white72,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: BalancedText(
                              l10n.dimHint,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.body(
                                glow
                                    ? AppColors.cream
                                    : AppColors.white.withValues(alpha: 0.55),
                              ).copyWith(height: 28 / 17),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const EdgeRim(state: EdgeRimState.dim),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

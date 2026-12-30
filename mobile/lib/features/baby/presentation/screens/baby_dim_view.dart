import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/nunu_icons.dart';

class BabyDimView extends StatefulWidget {
  const BabyDimView({super.key, required this.onShowCamera});

  final VoidCallback onShowCamera;

  @override
  State<BabyDimView> createState() => _BabyDimViewState();
}

class _BabyDimViewState extends State<BabyDimView> {
  static const _shifts = <Offset>[
    Offset.zero,
    Offset(4, 0),
    Offset(0, 4),
    Offset(-4, 0),
    Offset(0, -4),
    Offset(3, 3),
    Offset(-3, 3),
    Offset(3, -3),
    Offset(-3, -3),
  ];

  Timer? _timer;
  var _step = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 2), (_) {
      setState(() => _step = (_step + 1) % _shifts.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlwaysDark(
      child: Material(
        color: AppColors.dimGround,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onShowCamera,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Transform.translate(
                  key: const Key('baby-dim-shift'),
                  offset: _shifts[_step],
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
                            color: AppColors.mint45,
                            width: 1.5,
                          ),
                        ),
                        child: const NunuIcon(
                          NunuGlyph.camera,
                          size: 36,
                          color: AppColors.mint85,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        l10n.connected,
                        style: AppTextStyles.dimTitle(AppColors.white72),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.dimHint,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(
                          AppColors.white.withValues(alpha: 0.55),
                        ).copyWith(height: 28 / 17),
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
    );
  }
}

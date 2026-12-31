import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/hill_panel.dart';
import '../bloc/live_state.dart';
import 'live_controls.dart';
import 'live_moon.dart';
import 'live_status_row.dart';

class LivePanel extends StatelessWidget {
  const LivePanel({
    super.key,
    required this.state,
    required this.level,
    required this.onSound,
    required this.onFlash,
    required this.onNight,
    required this.onSheet,
  });

  final LiveState state;
  final ValueListenable<double> level;
  final VoidCallback onSound;
  final VoidCallback onFlash;
  final VoidCallback onNight;
  final VoidCallback onSheet;

  @override
  Widget build(BuildContext context) {
    final fault = liveFault(state.status);
    final held = fault || state.status == LiveStatus.reconnecting;
    return HillPanel(
      crest: LiveMoonButton(
        state: state,
        level: level,
        onOpen: held ? null : onSheet,
      ),
      crestSize: 56,
      crestLift: 10,
      edge: fault
          ? AppColors.fault
          : state.status == LiveStatus.crying
          ? AppColors.amber
          : null,
      child: Padding(
        padding: EdgeInsets.only(top: 2, bottom: 22 + bottomExtra(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Opacity(
              opacity: held ? 0.45 : 1,
              child: LiveControls(
                state: state,
                onSound: held ? null : onSound,
                onFlash: held ? null : onFlash,
                onNight: held ? null : onNight,
              ),
            ),
            const SizedBox(height: 6),
            LiveStatusRow(state: state),
          ],
        ),
      ),
    );
  }
}

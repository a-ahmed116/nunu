import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../session/domain/torch_state.dart';
import '../bloc/live_state.dart';

class LiveControls extends StatelessWidget {
  const LiveControls({
    super.key,
    required this.state,
    required this.onSound,
    required this.onFlash,
    required this.onNight,
  });

  final LiveState state;
  final VoidCallback? onSound;
  final VoidCallback? onFlash;
  final VoidCallback? onNight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flashReady =
        state.torch != TorchState.none &&
        state.status != LiveStatus.videoPaused;
    Widget control(
      NunuGlyph glyph,
      String label,
      bool on,
      VoidCallback? onPressed, {
      bool enabled = true,
    }) {
      return RoundIconButton(
        glyph: glyph,
        semanticLabel: label,
        onPressed: onPressed,
        size: 60,
        iconSize: 27,
        enabled: enabled,
        style: on ? RoundIconStyle.controlOn : RoundIconStyle.control,
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 70 * MediaQuery.sizeOf(context).width / 390,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          control(
            state.soundOn ? NunuGlyph.speaker : NunuGlyph.speakerMuted,
            l10n.sound,
            state.soundOn,
            onSound,
          ),
          control(
            NunuGlyph.flash,
            l10n.flashlight,
            state.torch == TorchState.on,
            flashReady ? onFlash : null,
            enabled: flashReady,
          ),
          control(NunuGlyph.moon, l10n.nightMode, state.nightOn, onNight),
        ],
      ),
    );
  }
}

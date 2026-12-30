import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/scene_headline.dart';
import '../../../session/domain/nearby_phone.dart';
import '../bloc/find_phone_state.dart';
import '../widgets/connect_buttons.dart';
import '../widgets/connect_scene_stage.dart';
import '../widgets/fault_badge.dart';
import '../widgets/nearby_phone_row.dart';
import '../widgets/search_arcs.dart';
import '../../../baby/presentation/screens/camera_blocked_view.dart';

class FindPhoneView extends StatelessWidget {
  const FindPhoneView({
    super.key,
    required this.state,
    required this.onBack,
    required this.onConnect,
    required this.onQr,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final FindPhoneState state;
  final VoidCallback onBack;
  final ValueChanged<NearbyPhone> onConnect;
  final VoidCallback onQr;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  static const _scene = AssetImage('assets/images/role-baby.png');

  @override
  Widget build(BuildContext context) {
    return AlwaysDark(
      child: switch (state) {
        FindPhoneNetworkBlocked() => CameraBlockedView(
          kind: CameraBlockedKind.network,
          onBack: onBack,
          onOpenSettings: onOpenSettings,
          onRetry: onRetry,
        ),
        _ => _FindPhoneBody(
          state: state,
          onBack: onBack,
          onConnect: onConnect,
          onQr: onQr,
          onRetry: onRetry,
        ),
      },
    );
  }
}

class _FindPhoneBody extends StatelessWidget {
  const _FindPhoneBody({
    required this.state,
    required this.onBack,
    required this.onConnect,
    required this.onQr,
    required this.onRetry,
  });

  final FindPhoneState state;
  final VoidCallback onBack;
  final ValueChanged<NearbyPhone> onConnect;
  final VoidCallback onQr;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: AppColors.groundDark,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final many =
              state is FindPhoneNearby &&
              (state as FindPhoneNearby).phones.length > 1;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (!many)
                Positioned.fill(child: _sceneBlock(context, constraints)),
              if (many) _manyBlock(context, constraints),
              EdgeRim(state: _rim),
              PositionedDirectional(
                top: math.max(0, MediaQuery.paddingOf(context).top - 3),
                start: 26,
                child: RoundIconButton(
                  glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                  semanticLabel: l10n.back,
                  onPressed: onBack,
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ConnectButtons(
                  primaryLabel: _primaryLabel(l10n),
                  onPrimary: _onPrimary,
                  primaryEnabled: _primaryEnabled,
                  secondaryLabel: l10n.qrCode,
                  onSecondary: state is FindPhoneConnecting ? null : onQr,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  EdgeRimState get _rim {
    return switch (state) {
      FindPhoneSearching() => EdgeRimState.searching,
      FindPhoneNearby() => EdgeRimState.found,
      FindPhoneConnecting() => EdgeRimState.found,
      FindPhoneUnreachable() => EdgeRimState.attention,
      FindPhoneNetworkBlocked() => EdgeRimState.attention,
    };
  }

  String? _primaryLabel(AppLocalizations l10n) {
    return switch (state) {
      FindPhoneSearching() => null,
      FindPhoneNearby(:final phones) when phones.length > 1 => null,
      FindPhoneNearby(:final phones) when phones.single.busy => l10n.connect,
      FindPhoneNearby() => l10n.connect,
      FindPhoneConnecting() => l10n.connecting,
      FindPhoneUnreachable() => l10n.tryAgain,
      FindPhoneNetworkBlocked() => null,
    };
  }

  VoidCallback? get _onPrimary {
    return switch (state) {
      FindPhoneNearby(:final phones)
          when phones.length == 1 && !phones.single.busy =>
        () => onConnect(phones.single),
      FindPhoneUnreachable() => onRetry,
      _ => null,
    };
  }

  bool get _primaryEnabled {
    return switch (state) {
      FindPhoneNearby(:final phones) when phones.length == 1 =>
        !phones.single.busy,
      FindPhoneConnecting() => false,
      FindPhoneUnreachable() => true,
      _ => false,
    };
  }

  Widget _sceneBlock(BuildContext context, BoxConstraints constraints) {
    final l10n = AppLocalizations.of(context);
    final reserve = connectBottomReserve(
      context,
      primary: _primaryLabel(AppLocalizations.of(context)) != null,
    );
    final scale = ConnectSceneStage.scaleFor(
      constraints,
      reserve,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      topInset: MediaQuery.paddingOf(context).top,
    );
    final sceneWidth = 300 * scale;
    final headline = switch (state) {
      FindPhoneSearching() => (
        l10n.searchingTitle,
        l10n.searchingBody,
        0.45,
        null as TextDirection?,
        SearchArcs(scale: scale) as Widget?,
      ),
      FindPhoneNearby(:final phones) => (
        phones.single.name,
        phones.single.busy ? l10n.busy : l10n.nearbyReady,
        1.0,
        TextDirection.ltr,
        null,
      ),
      FindPhoneConnecting(:final phone) => (
        phone.name,
        phone.busy ? l10n.busy : l10n.nearbyReady,
        1.0,
        TextDirection.ltr,
        null,
      ),
      FindPhoneUnreachable() => (
        l10n.unreachableTitle,
        l10n.unreachableBody,
        0.35,
        null,
        FaultBadge(glyph: NunuGlyph.wifiOff, scale: scale),
      ),
      _ => (l10n.searchingTitle, l10n.searchingBody, 0.45, null, null),
    };
    final block = SceneHeadline(
      image: FindPhoneView._scene,
      title: headline.$1,
      subtitle: headline.$2,
      imageOpacity: headline.$3,
      titleDirection: headline.$4,
      overlay: headline.$5,
      sceneWidth: sceneWidth,
    );
    return ConnectSceneStage(headline: block, bottomReserve: reserve);
  }

  Widget _manyBlock(BuildContext context, BoxConstraints constraints) {
    final l10n = AppLocalizations.of(context);
    final phones = (state as FindPhoneNearby).phones;
    final top = MediaQuery.paddingOf(context).top + 81;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        top,
        AppSpacing.xl,
        connectBottomReserve(context, primary: false),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          withDisplayTextScale(
            context,
            Text(
              l10n.nearbyManyTitle,
              style: AppTextStyles.display(AppColors.inkDark)
                  .copyWith(height: 56 / 30),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                NunuCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < phones.length; i++) ...[
                        if (i > 0) const CardDivider(),
                        NearbyPhoneRow(
                          phone: phones[i],
                          onConnect: () => onConnect(phones[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

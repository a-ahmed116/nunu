import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/camera_blocked_view.dart';
import '../../../../core/widgets/connect_buttons.dart';
import '../../../../core/widgets/connect_page.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/fault_badge.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/scene_headline.dart';
import '../../../../core/widgets/search_arcs.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../session/domain/nearby_phone.dart';
import '../bloc/find_phone_state.dart';
import '../widgets/nearby_phone_row.dart';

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

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      FindPhoneNetworkBlocked() => CameraBlockedView(
        kind: CameraBlockedKind.network,
        onBack: onBack,
        onOpenSettings: onOpenSettings,
        onRetry: onRetry,
      ),
      FindPhoneNearby(:final phones) when phones.length > 1 => _NearbyMany(
        phones: phones,
        onBack: onBack,
        onConnect: onConnect,
        onQr: onQr,
      ),
      _ => _FindPhoneScene(
        look: _look(AppLocalizations.of(context)),
        onBack: onBack,
      ),
    };
  }

  _FindLook _look(AppLocalizations l10n) {
    return switch (state) {
      FindPhoneSearching() => _FindLook(
        rim: EdgeRimState.searching,
        title: l10n.searchingTitle,
        subtitle: l10n.searchingBody,
        opacity: 0.45,
        overlay: const SearchArcs(),
        secondary: onQr,
      ),
      FindPhoneNearby(:final phones) => _FindLook(
        rim: EdgeRimState.found,
        title: phones.single.name,
        subtitle: phones.single.busy ? l10n.busy : l10n.nearbyReady,
        opacity: 1,
        titleDirection: TextDirection.ltr,
        primaryLabel: l10n.connect,
        primary: phones.single.busy ? null : () => onConnect(phones.single),
        secondary: onQr,
      ),
      FindPhoneConnecting(:final phone) => _FindLook(
        rim: EdgeRimState.found,
        title: phone.name,
        subtitle: phone.busy ? l10n.busy : l10n.nearbyReady,
        opacity: 1,
        titleDirection: TextDirection.ltr,
        primaryLabel: l10n.connecting,
      ),
      FindPhoneUnreachable() => _FindLook(
        rim: EdgeRimState.attention,
        title: l10n.unreachableTitle,
        subtitle: l10n.unreachableBody,
        opacity: 0.35,
        overlay: const FaultBadge(glyph: NunuGlyph.wifiOff),
        primaryLabel: l10n.tryAgain,
        primary: onRetry,
        secondary: onQr,
      ),
      FindPhoneNetworkBlocked() => _FindLook(
        rim: EdgeRimState.attention,
        title: l10n.networkAccessOff,
        subtitle: l10n.networkAccessOffBody,
        opacity: 0.35,
      ),
    };
  }
}

class _FindLook {
  const _FindLook({
    required this.rim,
    required this.title,
    required this.subtitle,
    required this.opacity,
    this.titleDirection,
    this.overlay,
    this.primaryLabel,
    this.primary,
    this.secondary,
  });

  final EdgeRimState rim;
  final String title;
  final String subtitle;
  final double opacity;
  final TextDirection? titleDirection;
  final Widget? overlay;
  final String? primaryLabel;
  final VoidCallback? primary;
  final VoidCallback? secondary;
}

class _FindPhoneScene extends StatelessWidget {
  const _FindPhoneScene({required this.look, required this.onBack});

  final _FindLook look;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConnectPage(
      rim: look.rim,
      onBack: onBack,
      headline: SceneHeadline(
        image: const AssetImage('assets/images/role-baby.png'),
        title: look.title,
        subtitle: look.subtitle,
        imageOpacity: look.opacity,
        titleDirection: look.titleDirection,
        overlay: look.overlay,
      ),
      primary: look.primaryLabel == null
          ? null
          : PrimaryButton(label: look.primaryLabel!, onPressed: look.primary),
      secondary: SecondaryButton(
        label: l10n.qrCode,
        onPressed: look.secondary,
        enabled: look.secondary != null,
      ),
    );
  }
}

class _NearbyMany extends StatelessWidget {
  const _NearbyMany({
    required this.phones,
    required this.onBack,
    required this.onConnect,
    required this.onQr,
  });

  final List<NearbyPhone> phones;
  final VoidCallback onBack;
  final ValueChanged<NearbyPhone> onConnect;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AlwaysDark(
      child: Material(
        color: AppColors.groundDark,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                SizedBox(height: MediaQuery.paddingOf(context).top + 81),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: withDisplayTextScale(
                      context,
                      Text(
                        l10n.nearbyManyTitle,
                        style: AppTextStyles.display(AppColors.inkDark)
                            .copyWith(height: 56 / 30),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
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
                ConnectButtons(
                  secondaryLabel: l10n.qrCode,
                  onSecondary: onQr,
                ),
              ],
            ),
            const EdgeRim(state: EdgeRimState.found),
            PositionedDirectional(
              top: math.max(0, MediaQuery.paddingOf(context).top - 3),
              start: 26,
              child: RoundIconButton(
                glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                semanticLabel: l10n.back,
                onPressed: onBack,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

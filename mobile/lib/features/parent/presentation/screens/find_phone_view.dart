import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/camera_blocked_view.dart';
import '../../../../core/widgets/house/house_scene.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../session/domain/nearby_phone.dart';
import '../bloc/find_phone_state.dart';
import '../widgets/find_phone_scene.dart';
import '../widgets/nearby_many.dart';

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
      FindPhoneNearby(:final phones) when phones.length > 1 => NearbyMany(
        phones: phones,
        onBack: onBack,
        onConnect: onConnect,
        onQr: onQr,
      ),
      _ => FindPhoneScene(
        look: _look(AppLocalizations.of(context)),
        onBack: onBack,
        onQr: state is FindPhoneConnecting ? null : onQr,
      ),
    };
  }

  FindLook _look(AppLocalizations l10n) {
    return switch (state) {
      FindPhoneSearching() || FindPhoneNetworkBlocked() => FindLook(
        title: l10n.searchingTitle,
        subtitle: l10n.searchingBody,
        lit: false,
        searching: true,
      ),
      FindPhoneNearby(:final phones) => FindLook(
        link: HouseLink.ok,
        title: phones.single.name,
        subtitle: phones.single.busy ? l10n.busy : l10n.nearbyReady,
        titleDirection: TextDirection.ltr,
        primaryLabel: l10n.connect,
        primary: phones.single.busy ? null : () => onConnect(phones.single),
        announce: true,
      ),
      FindPhoneConnecting(:final phone) => FindLook(
        link: HouseLink.ok,
        title: phone.name,
        subtitle: phone.busy ? l10n.busy : l10n.nearbyReady,
        titleDirection: TextDirection.ltr,
        primaryLabel: l10n.connecting,
        announce: true,
      ),
      FindPhoneUnreachable() => FindLook(
        link: HouseLink.broken,
        mood: MoonMood.asleep,
        title: l10n.unreachableTitle,
        subtitle: l10n.unreachableBody,
        primaryLabel: l10n.tryAgain,
        primary: onRetry,
        announce: true,
      ),
    };
  }
}

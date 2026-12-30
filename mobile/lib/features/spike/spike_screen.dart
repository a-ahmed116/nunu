import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../core/di/injection.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/router/route_names.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/page_overlay.dart';
import '../session/data/lan_discovery.dart';
import '../session/domain/nearby_phone.dart';
import 'spike_session.dart';

const bool nunuAutoloop = bool.fromEnvironment('NUNU_AUTOLOOP');

class SpikeScreen extends StatefulWidget {
  const SpikeScreen({super.key});

  @override
  State<SpikeScreen> createState() => _SpikeScreenState();
}

class _SpikeScreenState extends State<SpikeScreen> {
  late final SpikeSession session = getIt<SpikeSession>();
  SpikeSession? _baby;

  @override
  void initState() {
    super.initState();
    session.addListener(_onSession);
    if (nunuAutoloop) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runAutoloop();
      });
    }
  }

  Future<void> _runAutoloop() async {
    final baby = SpikeSession(getIt<NunuNative>());
    _baby = baby;
    await baby.startBaby();
    if (baby.serverPort == 0) return;
    await session.startParent();
    session.setCycleRim(true);
    final addresses = await localLanAddresses();
    if (addresses.isEmpty) return;
    await session.connectTo(
      NearbyPhone(
        id: 'autoloop-baby-id',
        name: 'autoloop',
        busy: false,
        addresses: addresses,
        port: baby.serverPort,
      ),
    );
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    _baby?.stop();
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    session.babyTitle = l10n.serviceTitleBaby;
    session.parentTitle = l10n.serviceTitleParent;
    if (session.inWindow) {
      return PageOverlay(
        darkGround: true,
        child: Scaffold(
          backgroundColor: AppColors.black,
          body: _video(session),
        ),
      );
    }
    return PageOverlay(
      darkGround: true,
      child: Scaffold(
        backgroundColor: AppColors.groundDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onLongPress: () => context.push(RouteNames.settings),
                child: Text(
                  l10n.spikeTitle,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton(
                    onPressed: session.startBaby,
                    child: Text(l10n.startAsBaby),
                  ),
                  FilledButton(
                    onPressed: session.startParent,
                    child: Text(l10n.startAsParent),
                  ),
                  FilledButton(
                    onPressed: session.stop,
                    child: Text(l10n.stopSpike),
                  ),
                  FilledButton(
                    onPressed: session.role == SpikeRole.parent
                        ? session.toggleMute
                        : null,
                    child: Text(session.muted ? l10n.unmute : l10n.mute),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.cycleRim),
                value: session.cycleRim,
                onChanged: session.setCycleRim,
              ),
              Text('${l10n.linkState}: ${session.linkLabel}'),
              Text('${l10n.candidateTypes}: ${session.candidateLabel}'),
              if (session.errorKey != null)
                Text(
                  session.errorKey == 'camera'
                      ? l10n.cameraBlockedTitle
                      : l10n.unreachableTitle,
                ),
              const SizedBox(height: AppSpacing.md),
              Expanded(child: _video(session)),
              if (session.role == SpikeRole.parent) ...[
                Text(l10n.discoveredList),
                SizedBox(
                  height: 120,
                  child: ListView(
                    children: [
                      for (final phone in session.phones)
                        ListTile(
                          title: Text(phone.name),
                          subtitle: Text(phone.busy ? l10n.busy : l10n.ready),
                          enabled: !phone.busy,
                          onTap: phone.busy ? null : () => session.connectTo(phone),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _video(SpikeSession session) {
    final renderer = session.peer.renderer;
    final border = switch (session.rim) {
      PipRim.quiet => AppColors.mintDark,
      PipRim.crying => AppColors.amberDark,
      PipRim.lost => AppColors.redDark,
      PipRim.none => AppColors.black,
    };
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(
          color: border,
          width: session.rim == PipRim.quiet
              ? 3
              : session.rim == PipRim.none
                  ? 0
                  : 5,
        ),
      ),
      child: renderer.renderVideo
          ? RTCVideoView(
              renderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          : const ColoredBox(color: AppColors.black),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/time/time_labels.dart';
import '../../../../core/widgets/hill_sheet.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../session/domain/event_kind.dart';
import '../../../session/domain/night_event.dart';
import '../../domain/live_log.dart';
import '../../domain/night_ribbon.dart';
import 'live_log_ribbon.dart';

const double _rowHeight = 50;
const double _timeWidth = 52;
const int _visibleRows = 3;

class LiveLogSheet extends StatelessWidget {
  const LiveLogSheet({
    super.key,
    required this.log,
    required this.now,
    required this.onClose,
    required this.onSettings,
  });

  final LiveLog log;
  final DateTime now;
  final VoidCallback onClose;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final events = [...log.events]..sort((a, b) => b.at.compareTo(a.at));
    return HillSheet(
      semanticLabel: l10n.nightLog,
      crest: _CloseMoon(label: l10n.close, onClose: onClose),
      crestSize: 56,
      crestLift: 10,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 2, 28, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.nightLog,
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(AppColors.cream, 18, height: 1.3),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: LiveLogRibbon(bars: ribbonBars(log, now)),
            ),
            const SizedBox(height: 26),
            if (events.isNotEmpty)
              Flexible(
                child: SizedBox(
                  height: math.min(events.length, _visibleRows) * _rowHeight,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemExtent: _rowHeight,
                    itemCount: events.length,
                    itemBuilder: (context, index) =>
                        _EventRow(event: events[index]),
                  ),
                ),
              ),
            const SizedBox(height: 2),
            _SettingsRow(onPressed: onSettings),
          ],
        ),
      ),
    );
  }
}

class _CloseMoon extends StatefulWidget {
  const _CloseMoon({required this.label, required this.onClose});

  final String label;
  final VoidCallback onClose;

  @override
  State<_CloseMoon> createState() => _CloseMoonState();
}

class _CloseMoonState extends State<_CloseMoon> {
  double _dragged = 0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onClose,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onClose,
        onVerticalDragStart: (_) => _dragged = 0,
        onVerticalDragUpdate: (details) => _dragged += details.delta.dy,
        onVerticalDragEnd: (_) {
          if (_dragged > 0) widget.onClose();
        },
        child: const SizedBox.square(
          dimension: 56,
          child: Center(child: MoonFace(radius: 24, style: MoonStyle.badge)),
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final NightEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final (kind, color) = switch (event.kind) {
      EventKind.cry => (l10n.crying, AppColors.amber),
      EventKind.move => (l10n.movement, AppColors.cream),
      EventKind.wake => (l10n.mayBeAwake, AppColors.cream),
    };
    final minutes = (event.lengthMs ?? 0) ~/ Duration.millisecondsPerMinute;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.rowDivider)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(_timeWidth),
              child: Text(
                clockLabel(event.at),
                textDirection: TextDirection.ltr,
                textAlign: rtl ? TextAlign.right : TextAlign.left,
                maxLines: 1,
                style: AppTextStyles.copy(
                  AppColors.liveSecondary,
                  16,
                  weight: 400,
                  tabular: true,
                ),
              ),
            ),
            const SizedBox(width: 14),
            SizedBox.square(
              dimension: 12,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  kind,
                  style: AppTextStyles.copy(AppColors.cream, 16, weight: 600),
                ),
              ),
            ),
            if (minutes > 0)
              Text(
                l10n.eventMinutes(minutes),
                style: AppTextStyles.copy(
                  AppColors.liveSecondary,
                  14,
                  weight: 400,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).settings;
    return NunuTap(
      label: label,
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const NunuIcon(
              NunuGlyph.settings,
              size: 22,
              color: AppColors.cream,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.copy(AppColors.cream, 16, weight: 400),
              ),
            ),
            const NunuIcon(
              NunuGlyph.chevronForward,
              size: 20,
              color: AppColors.cream,
            ),
          ],
        ),
      ),
    );
  }
}

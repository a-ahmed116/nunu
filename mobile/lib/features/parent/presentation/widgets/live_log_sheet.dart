import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_sheet.dart';
import '../../../../core/time/time_labels.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../session/domain/event_kind.dart';
import '../../../session/domain/night_event.dart';
import '../../domain/live_log.dart';
import '../../domain/night_ribbon.dart';
import 'live_log_ribbon.dart';
import 'live_sheet_body.dart';

const double _rowHeight = 56;
const double _timeWidth = 48;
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
    return NunuSheet(
      showHandle: false,
      semanticLabel: l10n.nightLog,
      child: LiveSheetBody(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 36),
                LiveLogRibbon(bars: ribbonBars(log, now), now: now),
                const SizedBox(height: AppSpacing.sm),
                if (events.isNotEmpty)
                  Flexible(
                    child: SizedBox(
                      height:
                          math.min(events.length, _visibleRows) * _rowHeight,
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        itemExtent: _rowHeight,
                        itemCount: events.length,
                        itemBuilder: (context, index) =>
                            _EventRow(event: events[index]),
                      ),
                    ),
                  ),
                _SettingsRow(onPressed: onSettings),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
            _SheetHandle(label: l10n.close, onClose: onClose),
          ],
        ),
      ),
    );
  }
}

class _SheetHandle extends StatefulWidget {
  const _SheetHandle({required this.label, required this.onClose});

  final String label;
  final VoidCallback onClose;

  @override
  State<_SheetHandle> createState() => _SheetHandleState();
}

class _SheetHandleState extends State<_SheetHandle> {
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
        child: const SizedBox(
          width: 96,
          height: AppSpacing.minTouch,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: 18),
              child: SizedBox(
                width: 36,
                height: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.handle,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            ),
          ),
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
      EventKind.cry => (l10n.crying, AppColors.amberDark),
      EventKind.move => (l10n.movement, AppColors.movement),
      EventKind.wake => (l10n.mayBeAwake, AppColors.movement),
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
                style: AppTextStyles.eventTime(AppColors.white72),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            SizedBox(
              width: 3,
              height: 18,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  kind,
                  style: AppTextStyles.bodyLarge(AppColors.cream),
                ),
              ),
            ),
            if (minutes > 0)
              Text(
                l10n.eventMinutes(minutes),
                style: AppTextStyles.caption(AppColors.white65),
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
        constraints: const BoxConstraints(minHeight: _rowHeight),
        child: Row(
          children: [
            const SizedBox(
              width: _timeWidth,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: NunuIcon(NunuGlyph.settings, color: AppColors.cream),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyLarge(AppColors.cream),
              ),
            ),
            const NunuIcon(
              NunuGlyph.chevronForward,
              size: 20,
              color: AppColors.white65,
            ),
          ],
        ),
      ),
    );
  }
}

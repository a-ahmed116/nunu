const List<int> batteryThresholds = [20, 10, 5];
const int batteryRearmMargin = 5;

class BatteryAlertResult {
  const BatteryAlertResult({required this.fired, required this.alert});

  final List<int> fired;
  final int? alert;
}

BatteryAlertResult evaluateBatteryAlert(
  List<int> fired,
  double? level,
  bool charging,
) {
  if (charging) return const BatteryAlertResult(fired: [], alert: null);
  if (level == null) return BatteryAlertResult(fired: fired, alert: null);
  final percent = (level * 100).round();
  final armed = fired
      .where((threshold) => percent < threshold + batteryRearmMargin)
      .toList(growable: false);
  final crossed = batteryThresholds
      .where(
        (threshold) => percent <= threshold && !armed.contains(threshold),
      )
      .toList(growable: false);
  final nextFired = [...armed, ...crossed];
  return BatteryAlertResult(
    fired: nextFired,
    alert: crossed.isEmpty ? null : crossed.last,
  );
}
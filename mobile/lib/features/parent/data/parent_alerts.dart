enum ParentAlertKind { cry, move, wake, battery, fault }

abstract interface class ParentAlerts {
  Future<void> prepare();
  Future<void> notify(ParentAlertKind kind, String body);
}

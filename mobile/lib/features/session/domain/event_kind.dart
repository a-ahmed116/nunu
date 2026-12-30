enum EventKind {
  cry,
  move,
  wake;

  factory EventKind.fromValue(String value) {
    return EventKind.values.firstWhere(
      (item) => item.name == value,
      orElse: () => EventKind.cry,
    );
  }
}

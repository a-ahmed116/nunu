enum TorchState {
  none,
  off,
  on;

  factory TorchState.fromValue(String value) {
    return TorchState.values.firstWhere(
      (item) => item.name == value,
      orElse: () => TorchState.none,
    );
  }
}

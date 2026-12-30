enum SensitivityLevel {
  low,
  medium,
  high;

  factory SensitivityLevel.fromValue(String value) {
    return SensitivityLevel.values.firstWhere(
      (item) => item.name == value,
      orElse: () => SensitivityLevel.medium,
    );
  }
}

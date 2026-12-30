final _idPattern = RegExp(r'^[A-Za-z0-9_-]+$');

bool isValidDiscoveryId(String id) {
  if (id.length < 16 || id.length > 32) return false;
  return _idPattern.hasMatch(id);
}

String trimDiscoveryName(String value) {
  final cleaned = value.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
  final runes = cleaned.runes.toList();
  if (runes.length <= 40) return cleaned;
  return String.fromCharCodes(runes.take(40));
}

bool isValidDiscoveryPort(int port) => port >= 1024 && port <= 65535;

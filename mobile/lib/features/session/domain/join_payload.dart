import 'discovery_id.dart';
import 'join_target.dart';
import 'lan_address.dart';

const int joinPayloadMaxChars = 200;

String buildJoinPayload({
  required String id,
  required List<String> addresses,
  required int port,
  required String name,
}) {
  var shortened = trimDiscoveryName(name);
  while (true) {
    final payload = Uri(
      scheme: 'nunu',
      host: 'join',
      queryParameters: {
        'v': '1',
        'id': id,
        'a': addresses.join(','),
        'p': '$port',
        'n': shortened,
      },
    ).toString();
    if (payload.length < joinPayloadMaxChars || shortened.isEmpty) {
      return payload;
    }
    final runes = shortened.runes.toList()..removeLast();
    shortened = String.fromCharCodes(runes);
  }
}

JoinTarget? parseJoinPayload(String raw) {
  if (raw.isEmpty || raw.length >= joinPayloadMaxChars) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null) return null;
  if (uri.scheme != 'nunu' || uri.host != 'join') return null;
  if (uri.queryParameters['v'] != '1') return null;
  final id = uri.queryParameters['id'];
  if (id == null || !isValidDiscoveryId(id)) return null;
  final port = int.tryParse(uri.queryParameters['p'] ?? '');
  if (port == null || !isValidDiscoveryPort(port)) return null;
  final rawAddresses = (uri.queryParameters['a'] ?? '')
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
  if (rawAddresses.isEmpty || rawAddresses.length > 4) return null;
  for (final address in rawAddresses) {
    if (!isAllowedConnectHost(address)) return null;
  }
  final addresses = filterLanAddresses(rawAddresses);
  if (addresses.length != rawAddresses.length) return null;
  return JoinTarget(
    id: id,
    name: trimDiscoveryName(uri.queryParameters['n'] ?? ''),
    addresses: addresses,
    port: port,
  );
}

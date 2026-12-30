import 'discovery_id.dart';
import 'lan_address.dart';
import 'nearby_phone.dart';

NearbyPhone? parseDiscoveryTxt({
  required Map<String, String> attributes,
  required int port,
  required Iterable<String> hostAddresses,
}) {
  if (attributes['v'] != '1') return null;
  final id = attributes['id'];
  if (id == null || !isValidDiscoveryId(id)) return null;
  if (!isValidDiscoveryPort(port)) return null;
  final addresses = filterLanAddresses(hostAddresses);
  if (addresses.isEmpty) return null;
  return NearbyPhone(
    id: id,
    name: trimDiscoveryName(attributes['n'] ?? ''),
    busy: attributes['s'] == 'busy',
    addresses: addresses,
    port: port,
  );
}

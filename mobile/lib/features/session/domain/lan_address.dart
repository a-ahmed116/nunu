import 'dart:io';

bool isPrivateOrLinkLocal(InternetAddress address) {
  if (address.type == InternetAddressType.IPv4) {
    final parts = address.rawAddress;
    if (parts[0] == 10) return true;
    if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
    if (parts[0] == 192 && parts[1] == 168) return true;
    if (parts[0] == 169 && parts[1] == 254) return true;
    return false;
  }
  if (address.type == InternetAddressType.IPv6) {
    final raw = address.rawAddress;
    if ((raw[0] & 0xfe) == 0xfc) return true;
    if (raw[0] == 0xfe && (raw[1] & 0xc0) == 0x80) return true;
    return false;
  }
  return false;
}

bool isAllowedRemote(InternetAddress address) => isPrivateOrLinkLocal(address);

bool isAllowedRemoteOrLoopback(InternetAddress address) =>
    isPrivateOrLinkLocal(address) || address.isLoopback;

List<String> filterLanAddresses(Iterable<String> values) {
  final out = <String>[];
  for (final value in values) {
    final parsed = InternetAddress.tryParse(value);
    if (parsed == null) continue;
    if (!isPrivateOrLinkLocal(parsed)) continue;
    if (!out.contains(parsed.address)) out.add(parsed.address);
    if (out.length == 4) break;
  }
  return out;
}

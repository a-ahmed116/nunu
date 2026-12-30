enum DiscoveryFault { policyDenied }

bool isPolicyDenial(Object error) {
  final text = error.toString().toLowerCase();
  if (text.contains('-65570')) return true;
  if (text.contains('policy')) return true;
  if (text.contains('local network')) return true;
  return false;
}

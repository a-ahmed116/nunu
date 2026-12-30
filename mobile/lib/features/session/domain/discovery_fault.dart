enum DiscoveryFault { policyDenied }

bool isPolicyDenial(Object error) {
  final text = error.toString();
  return text.contains('-65570') || text.contains('PolicyDenied');
}

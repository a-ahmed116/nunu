String keepHostCandidates(String sdp) {
  final lines = sdp.split(RegExp(r'\r?\n'));
  final kept = <String>[];
  for (final line in lines) {
    if (line.startsWith('a=candidate:') && !line.contains(' typ host')) {
      continue;
    }
    kept.add(line);
  }
  return kept.join('\r\n');
}

Set<String> candidateTypesIn(String sdp) {
  final types = <String>{};
  for (final line in sdp.split(RegExp(r'\r?\n'))) {
    if (!line.startsWith('a=candidate:')) continue;
    final match = RegExp(r' typ ([a-z]+)').firstMatch(line);
    if (match != null) types.add(match.group(1)!);
  }
  return types;
}

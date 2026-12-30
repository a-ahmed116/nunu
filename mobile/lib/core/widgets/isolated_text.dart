String isolateLatin(String text) {
  return text.replaceAllMapped(
    RegExp(r'[A-Za-z0-9][A-Za-z0-9+._:-]*'),
    (match) => '\u2066${match.group(0)}\u2069',
  );
}

String clockLabel(DateTime time) {
  final local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}';
}

String timerLabel(Duration timer) {
  final hours = timer.inHours;
  final minutes = timer.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = timer.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}

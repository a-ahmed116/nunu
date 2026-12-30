Future<T?> guardNative<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (_) {
    return null;
  }
}

Future<void> guardNativeVoid(Future<void> Function() call) async {
  try {
    await call();
  } catch (_) {}
}

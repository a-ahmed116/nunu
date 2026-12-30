import 'package:permission_handler/permission_handler.dart';

var _notificationsAsked = false;

Future<bool> requestBabyMedia() async {
  try {
    final camera = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    return camera.isGranted && mic.isGranted;
  } catch (_) {
    return false;
  }
}

Future<bool> requestScanCamera() async {
  try {
    final camera = await Permission.camera.request();
    return camera.isGranted;
  } catch (_) {
    return false;
  }
}

Future<void> askParentNotificationsOnce() async {
  if (_notificationsAsked) return;
  _notificationsAsked = true;
  try {
    await Permission.notification.request();
  } catch (_) {}
}

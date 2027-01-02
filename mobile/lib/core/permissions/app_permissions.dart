import 'package:permission_handler/permission_handler.dart';

var _notificationsAsked = false;

typedef BabyMediaAccess = ({bool camera, bool microphone});

Future<BabyMediaAccess> requestBabyMedia() async {
  try {
    final status = await Future.wait([
      Permission.camera.status,
      Permission.microphone.status,
    ]);
    final camera = status[0].isGranted
        ? status[0]
        : await Permission.camera.request();
    final mic = status[1].isGranted
        ? status[1]
        : await Permission.microphone.request();
    return (camera: camera.isGranted, microphone: mic.isGranted);
  } catch (_) {
    return (camera: false, microphone: false);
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

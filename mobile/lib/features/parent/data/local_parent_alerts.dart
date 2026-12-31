import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'parent_alerts.dart';

class LocalParentAlerts implements ParentAlerts {
  LocalParentAlerts({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  var _ready = false;
  var _id = 1;
  void Function()? onTap;

  @override
  Future<void> prepare() async {
    if (_ready) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (_) => onTap?.call(),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) onTap?.call();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        'alerts',
        'alerts',
        importance: Importance.high,
        playSound: false,
      ),
    );
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        'faults',
        'faults',
        importance: Importance.max,
        playSound: false,
        enableVibration: false,
      ),
    );
    _ready = true;
  }

  @override
  Future<void> notify(ParentAlertKind kind, String body) async {
    if (!_ready) await prepare();
    final fault = kind == ParentAlertKind.fault;
    final id = _id;
    _id += 1;
    await _plugin.show(
      id: id,
      title: 'Nunu',
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          fault ? 'faults' : 'alerts',
          fault ? 'faults' : 'alerts',
          importance: fault ? Importance.max : Importance.high,
          priority: fault ? Priority.max : Priority.high,
          playSound: false,
          enableVibration: !fault,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false),
      ),
    );
  }
}

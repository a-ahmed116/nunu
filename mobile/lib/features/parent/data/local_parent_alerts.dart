import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'parent_alerts.dart';

class LocalParentAlerts implements ParentAlerts {
  LocalParentAlerts({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  var _ready = false;
  var _id = 1;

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
    );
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
      ),
    );
    _ready = true;
  }

  @override
  Future<void> notify(ParentAlertKind kind) async {
    if (!_ready) await prepare();
    final fault = kind == ParentAlertKind.fault;
    final id = _id;
    _id += 1;
    await _plugin.show(
      id: id,
      title: 'Nunu',
      body: switch (kind) {
        ParentAlertKind.cry => 'Crying',
        ParentAlertKind.move => 'Movement',
        ParentAlertKind.wake => 'May be awake',
        ParentAlertKind.battery => 'Battery',
        ParentAlertKind.fault => 'Connection lost',
      },
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          fault ? 'faults' : 'alerts',
          fault ? 'faults' : 'alerts',
          importance: fault ? Importance.max : Importance.high,
          priority: fault ? Priority.max : Priority.high,
          playSound: false,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false),
      ),
    );
  }
}

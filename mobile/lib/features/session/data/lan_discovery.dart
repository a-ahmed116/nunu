import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bonsoir/bonsoir.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../domain/discovery_id.dart';
import '../domain/join_payload.dart' as join;
import '../domain/lan_address.dart';
import '../domain/nearby_phone.dart';
import '../domain/txt_record.dart';

const String nunuServiceType = '_nunu._tcp';

class LanDiscovery {
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _discoverySub;
  final _phones = StreamController<List<NearbyPhone>>.broadcast();
  final Map<String, NearbyPhone> _found = {};
  String? selfId;

  Stream<List<NearbyPhone>> get phones => _phones.stream;
  List<NearbyPhone> get current => _found.values.toList();

  Future<String> deviceName() async {
    final plugin = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final info = await plugin.androidInfo;
      final manufacturer = info.manufacturer.trim();
      final model = info.model.trim();
      if (model.toLowerCase().startsWith(manufacturer.toLowerCase())) {
        return trimDiscoveryName(model);
      }
      return trimDiscoveryName('$manufacturer $model');
    }
    if (Platform.isIOS) {
      final info = await plugin.iosInfo;
      return trimDiscoveryName(info.modelName);
    }
    return 'Nunu';
  }

  String newId() {
    final random = Random.secure();
    final bytes = Uint8List(16);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<void> broadcast({
    required String id,
    required String name,
    required int port,
    required bool busy,
  }) async {
    await stopBroadcast();
    selfId = id;
    final service = BonsoirService(
      name: 'nunu-$id',
      type: nunuServiceType,
      port: port,
      attributes: {
        'v': '1',
        'id': id,
        'n': trimDiscoveryName(name),
        's': busy ? 'busy' : 'ready',
      },
    );
    final broadcast = BonsoirBroadcast(service: service, printLogs: false);
    _broadcast = broadcast;
    await broadcast.initialize();
    await broadcast.start();
  }

  Future<void> startDiscovery() async {
    await stopDiscovery();
    final discovery = BonsoirDiscovery(type: nunuServiceType, printLogs: false);
    _discovery = discovery;
    await discovery.initialize();
    _discoverySub = discovery.eventStream?.listen(_onDiscovery);
    await discovery.start();
  }

  Future<void> stopBroadcast() async {
    await _broadcast?.stop();
    _broadcast = null;
  }

  Future<void> stopDiscovery() async {
    await _discoverySub?.cancel();
    _discoverySub = null;
    await _discovery?.stop();
    _discovery = null;
    _found.clear();
    if (!_phones.isClosed) _phones.add(const []);
  }

  Future<void> dispose() async {
    await stopBroadcast();
    await stopDiscovery();
    await _phones.close();
  }

  void _onDiscovery(BonsoirDiscoveryEvent event) {
    final discovery = _discovery;
    if (event is BonsoirDiscoveryServiceFoundEvent && discovery != null) {
      event.service.resolve(discovery.serviceResolver);
      return;
    }
    if (event is BonsoirDiscoveryServiceResolvedEvent) {
      final phone = parseResolved(event.service);
      if (phone == null) return;
      if (phone.id == selfId) return;
      _found[phone.id] = phone;
      _phones.add(current);
      return;
    }
    if (event is BonsoirDiscoveryServiceLostEvent) {
      final id = event.service.attributes['id'];
      if (id != null) _found.remove(id);
      _phones.add(current);
    }
  }

  NearbyPhone? parseResolved(BonsoirService service) {
    return parseDiscoveryTxt(
      attributes: service.attributes,
      port: service.port,
      hostAddresses: service.hostAddresses,
    );
  }
}

Future<List<String>> localLanAddresses() async {
  final interfaces = await NetworkInterface.list(
    includeLinkLocal: true,
    type: InternetAddressType.any,
  );
  final values = <String>[];
  for (final iface in interfaces) {
    for (final address in iface.addresses) {
      values.add(address.address);
    }
  }
  return filterLanAddresses(values);
}

String buildJoinPayload({
  required String id,
  required List<String> addresses,
  required int port,
  required String name,
}) {
  return join.buildJoinPayload(
    id: id,
    addresses: addresses,
    port: port,
    name: name,
  );
}

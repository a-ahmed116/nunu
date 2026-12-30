import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bonsoir/bonsoir.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../domain/lan_address.dart';
import '../domain/nearby_phone.dart';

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
        return _trimName(model);
      }
      return _trimName('$manufacturer $model');
    }
    if (Platform.isIOS) {
      final info = await plugin.iosInfo;
      return _trimName(info.modelName);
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
        'n': _trimName(name),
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
    final attributes = service.attributes;
    if (attributes['v'] != '1') return null;
    final id = attributes['id'];
    if (id == null || !_validId(id)) return null;
    if (service.port < 1024 || service.port > 65535) return null;
    final addresses = filterLanAddresses(service.hostAddresses);
    if (addresses.isEmpty) return null;
    final busy = attributes['s'] == 'busy';
    return NearbyPhone(
      id: id,
      name: _trimName(attributes['n'] ?? ''),
      busy: busy,
      addresses: addresses,
      port: service.port,
    );
  }

  bool _validId(String id) {
    if (id.length < 16 || id.length > 32) return false;
    return RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id);
  }

  String _trimName(String value) {
    final cleaned = value.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    if (cleaned.length <= 40) return cleaned;
    return cleaned.substring(0, 40);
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
  final query = {
    'v': '1',
    'id': id,
    'a': addresses.join(','),
    'p': '$port',
    'n': name,
  };
  return Uri(scheme: 'nunu', host: 'join', queryParameters: query).toString();
}

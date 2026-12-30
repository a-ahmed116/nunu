import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bonsoir/bonsoir.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../domain/discovery_fault.dart';
import '../domain/discovery_id.dart';
import '../domain/discovery_repository.dart';
import '../domain/join_payload.dart';
import '../domain/join_target.dart';
import '../domain/lan_address.dart';
import '../domain/nearby_phone.dart';
import '../domain/txt_record.dart';

const String nunuServiceType = '_nunu._tcp';

class DiscoveryRepositoryImpl implements DiscoveryRepository {
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _discoverySub;
  StreamSubscription<BonsoirBroadcastEvent>? _broadcastSub;
  final _phones = StreamController<List<NearbyPhone>>.broadcast();
  final _faults = StreamController<DiscoveryFault>.broadcast();
  final Map<String, NearbyPhone> _found = {};
  final Map<String, String> _serviceIds = {};
  String? selfId;
  DiscoveryFault? _fault;

  @override
  Stream<List<NearbyPhone>> get phones => _phones.stream;

  @override
  Stream<DiscoveryFault> get faults => _faults.stream;

  @override
  List<NearbyPhone> get current => _found.values.toList();

  @override
  DiscoveryFault? get fault => _fault;

  @override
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

  @override
  String newId() {
    final random = Random.secure();
    final bytes = Uint8List(16);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  @override
  Future<void> startBroadcast({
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
    _broadcastSub = broadcast.eventStream?.listen(
      (_) {},
      onError: _onError,
    );
    try {
      await broadcast.start();
    } catch (error) {
      _onError(error);
    }
  }

  @override
  Future<void> startDiscovery() async {
    await stopDiscovery();
    _fault = null;
    final discovery = BonsoirDiscovery(type: nunuServiceType, printLogs: false);
    _discovery = discovery;
    await discovery.initialize();
    _discoverySub = discovery.eventStream?.listen(
      _onDiscovery,
      onError: _onError,
    );
    try {
      await discovery.start();
    } catch (error) {
      _onError(error);
    }
  }

  @override
  Future<void> stopBroadcast() async {
    await _broadcastSub?.cancel();
    _broadcastSub = null;
    await _broadcast?.stop();
    _broadcast = null;
  }

  @override
  Future<void> stopDiscovery() async {
    await _discoverySub?.cancel();
    _discoverySub = null;
    await _discovery?.stop();
    _discovery = null;
    _found.clear();
    _serviceIds.clear();
    if (!_phones.isClosed) _phones.add(const []);
  }

  @override
  Future<List<String>> localAddresses() async {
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

  @override
  JoinTarget? parseQr(String raw) => parseJoinPayload(raw);

  @override
  String buildQr({
    required String id,
    required List<String> addresses,
    required int port,
    required String name,
  }) {
    return buildJoinPayload(
      id: id,
      addresses: addresses,
      port: port,
      name: name,
    );
  }

  @override
  Future<void> dispose() async {
    await stopBroadcast();
    await stopDiscovery();
    await _phones.close();
    await _faults.close();
  }

  void _onDiscovery(BonsoirDiscoveryEvent event) {
    final discovery = _discovery;
    if (event is BonsoirDiscoveryServiceFoundEvent && discovery != null) {
      event.service.resolve(discovery.serviceResolver);
      return;
    }
    if (event is BonsoirDiscoveryServiceResolvedEvent ||
        event is BonsoirDiscoveryServiceUpdatedEvent) {
      final service = event.service;
      if (service == null) return;
      _takeService(service);
      return;
    }
    if (event is BonsoirDiscoveryServiceLostEvent) {
      final service = event.service;
      final mapped = _serviceIds.remove(_serviceKey(service));
      final id = mapped ?? service.attributes['id'];
      if (id != null) _found.remove(id);
      _phones.add(current);
    }
  }

  void _takeService(BonsoirService service) {
    final phone = parseDiscoveryTxt(
      attributes: service.attributes,
      port: service.port,
      hostAddresses: service.hostAddresses,
    );
    if (phone == null) return;
    if (phone.id == selfId) return;
    _found[phone.id] = phone;
    _serviceIds[_serviceKey(service)] = phone.id;
    _phones.add(current);
  }

  String _serviceKey(BonsoirService service) => '${service.name}|${service.type}';

  void _onError(Object error) {
    if (!isPolicyDenial(error)) return;
    _fault = DiscoveryFault.policyDenied;
    if (!_faults.isClosed) _faults.add(DiscoveryFault.policyDenied);
  }
}

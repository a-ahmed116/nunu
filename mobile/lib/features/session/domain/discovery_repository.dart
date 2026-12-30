import 'discovery_fault.dart';
import 'join_target.dart';
import 'nearby_phone.dart';

abstract interface class DiscoveryRepository {
  Stream<List<NearbyPhone>> get phones;
  Stream<DiscoveryFault?> get faults;
  List<NearbyPhone> get current;
  DiscoveryFault? get fault;

  Future<String> deviceName();
  String newId();

  Future<void> startDiscovery();
  Future<void> stopDiscovery();

  Future<void> startBroadcast({
    required String id,
    required String name,
    required int port,
    required bool busy,
  });
  Future<void> stopBroadcast();

  Future<List<String>> localAddresses();
  JoinTarget? parseQr(String raw);
  String buildQr({
    required String id,
    required List<String> addresses,
    required int port,
    required String name,
  });

  Future<void> dispose();
}

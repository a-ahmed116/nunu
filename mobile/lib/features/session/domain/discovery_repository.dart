import 'nearby_phone.dart';

abstract interface class DiscoveryRepository {
  Stream<List<NearbyPhone>> get phones;
}

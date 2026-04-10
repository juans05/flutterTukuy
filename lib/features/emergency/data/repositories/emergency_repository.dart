import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../datasources/emergency_remote_datasource.dart';

final emergencyRepositoryProvider = Provider<EmergencyRepository>((ref) {
  return EmergencyRepository(ref.read(emergencyRemoteDataSourceProvider));
});

class EmergencyRepository {
  final EmergencyRemoteDataSource _remote;

  EmergencyRepository(this._remote);

  /// Solicita una ambulancia y retorna el mapa de la emergencia creada.
  Future<Map<String, dynamic>> requestEmergency({
    required String type,
    required double lat,
    required double lng,
    double? altitude,
    required String address,
  }) {
    return _remote.createEmergency(
      type: type,
      lat: lat,
      lng: lng,
      altitude: altitude,
      address: address,
    );
  }
}

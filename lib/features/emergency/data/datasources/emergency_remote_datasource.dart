import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/constants/api_constants.dart';

final emergencyRemoteDataSourceProvider =
    Provider<EmergencyRemoteDataSource>((ref) {
  return EmergencyRemoteDataSource(ref.read(dioProvider));
});

class EmergencyRemoteDataSource {
  final Dio _dio;

  EmergencyRemoteDataSource(this._dio);

  /// Crea una emergencia vía POST /emergencies
  /// Retorna el mapa con los datos de la emergencia creada (extraído del wrapper).
  Future<Map<String, dynamic>> createEmergency({
    required String type,
    required double lat,
    required double lng,
    double? altitude,
    required String address,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.emergenciesUrl,
        data: {
          'type': type,
          'lat': lat,
          'lng': lng,
          'altitude': altitude,
          'address': address,
        },
      );
      // TransformInterceptor envuelve en { data: {...}, statusCode, timestamp }
      return (response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['data']?['message']
          ?? (e.response?.data as Map?)?['message']
          ?? 'Error al solicitar ambulancia';
      throw Exception(msg);
    }
  }
}

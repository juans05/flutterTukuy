import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

final conductorDatasourceProvider = Provider<ConductorDatasource>((ref) {
  return ConductorDatasource(ref.read(dioProvider));
});

class ConductorDayStats {
  final int services;
  final double totalAmount;

  const ConductorDayStats({required this.services, required this.totalAmount});

  factory ConductorDayStats.empty() =>
      const ConductorDayStats(services: 0, totalAmount: 0);

  factory ConductorDayStats.fromJson(Map<String, dynamic> json) {
    return ConductorDayStats(
      services: (json['services'] as num?)?.toInt() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ConductorDatasource {
  final Dio _dio;

  ConductorDatasource(this._dio);

  Future<Map<String, dynamic>?> getMyAmbulance() async {
    try {
      final response = await _dio.get('/ambulances/conductor/mine');
      final raw = response.data;
      // Unwrap TransformInterceptor envelope if present
      if (raw is Map && raw.containsKey('data') && raw.containsKey('statusCode')) {
        return raw['data'] as Map<String, dynamic>?;
      }
      return raw as Map<String, dynamic>?;
    } on DioException {
      return null;
    }
  }

  Future<ConductorDayStats> getDayStats() async {
    try {
      final response = await _dio.get('/ambulances/conductor/stats');
      final raw = response.data;
      final Map<String, dynamic> data =
          (raw is Map && raw.containsKey('data') && raw.containsKey('statusCode'))
              ? (raw['data'] as Map<String, dynamic>)
              : (raw as Map<String, dynamic>);
      return ConductorDayStats.fromJson(data);
    } on DioException {
      return ConductorDayStats.empty();
    }
  }

  Future<void> updateStatus(String status) async {
    await _dio.put('/ambulances/conductor/status', data: {'status': status});
  }

  /// Acepta una emergencia asignada → PUT /emergencies/:id/accept
  Future<void> acceptEmergency(String emergencyId) async {
    await _dio.put('/emergencies/$emergencyId/accept');
  }

  /// Marca llegada al paciente → PUT /emergencies/:id/arrived
  Future<void> arrivedEmergency(String emergencyId) async {
    await _dio.put('/emergencies/$emergencyId/arrived');
  }

  /// Completa el servicio con monto → PUT /emergencies/:id/complete
  Future<void> completeEmergency(String emergencyId, double amount) async {
    await _dio.put(
      '/emergencies/$emergencyId/complete',
      data: {'amount': amount},
    );
  }
}

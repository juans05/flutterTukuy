import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../models/emergency_history_model.dart';

final historyRemoteDataSourceProvider = Provider<HistoryRemoteDataSource>((ref) {
  return HistoryRemoteDataSource(ref.read(dioProvider));
});

class HistoryRemoteDataSource {
  final Dio _dio;

  HistoryRemoteDataSource(this._dio);

  Future<List<EmergencyHistoryModel>> getHistory({
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final response = await _dio.get(
        '/emergencies/history',
        queryParameters: {'limit': limit, 'offset': offset},
      );
      final raw = response.data;

      // Unwrap TransformInterceptor envelope { data: [...], statusCode, timestamp }
      List<dynamic> list;
      if (raw is Map &&
          raw.containsKey('data') &&
          raw.containsKey('statusCode')) {
        final inner = raw['data'];
        list = inner is List ? inner : [];
      } else if (raw is List) {
        list = raw;
      } else {
        list = [];
      }

      return list
          .map((item) =>
              EmergencyHistoryModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ?? 'Error al cargar el historial',
      );
    }
  }
}

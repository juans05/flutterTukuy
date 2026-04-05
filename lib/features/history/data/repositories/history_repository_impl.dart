import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/emergency_history_entity.dart';
import '../../domain/repositories/history_repository.dart';
import '../datasources/history_remote_datasource.dart';

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepositoryImpl(ref.read(historyRemoteDataSourceProvider));
});

class HistoryRepositoryImpl implements HistoryRepository {
  final HistoryRemoteDataSource _dataSource;

  HistoryRepositoryImpl(this._dataSource);

  @override
  Future<List<EmergencyHistoryEntity>> getHistory() async {
    final models = await _dataSource.getHistory();
    return models.map((m) => m.toEntity()).toList();
  }
}

import '../entities/emergency_history_entity.dart';

abstract class HistoryRepository {
  Future<List<EmergencyHistoryEntity>> getHistory();
}

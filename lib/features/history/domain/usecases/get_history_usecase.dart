import '../entities/emergency_history_entity.dart';
import '../repositories/history_repository.dart';

class GetHistoryUseCase {
  final HistoryRepository repository;

  GetHistoryUseCase(this.repository);

  Future<List<EmergencyHistoryEntity>> call() => repository.getHistory();
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/emergency_history_entity.dart';
import '../../domain/usecases/get_history_usecase.dart';
import '../../data/repositories/history_repository_impl.dart';

final historyProvider =
    AsyncNotifierProvider<HistoryNotifier, List<EmergencyHistoryEntity>>(
  HistoryNotifier.new,
);

class HistoryNotifier extends AsyncNotifier<List<EmergencyHistoryEntity>> {
  late GetHistoryUseCase _useCase;

  @override
  Future<List<EmergencyHistoryEntity>> build() async {
    _useCase = GetHistoryUseCase(ref.read(historyRepositoryProvider));
    return _useCase.call();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _useCase.call());
  }
}

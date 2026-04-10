import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/emergency_repository.dart';

/// Estado del proceso de solicitud de ambulancia
enum EmergencyRequestStatus { idle, loading, success, error }

class EmergencyRequestState {
  final EmergencyRequestStatus status;
  final Map<String, dynamic>? emergency;
  final String? errorMessage;

  const EmergencyRequestState({
    this.status = EmergencyRequestStatus.idle,
    this.emergency,
    this.errorMessage,
  });

  EmergencyRequestState copyWith({
    EmergencyRequestStatus? status,
    Map<String, dynamic>? emergency,
    String? errorMessage,
  }) {
    return EmergencyRequestState(
      status: status ?? this.status,
      emergency: emergency ?? this.emergency,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class EmergencyRequestNotifier extends StateNotifier<EmergencyRequestState> {
  final EmergencyRepository _repository;

  EmergencyRequestNotifier(this._repository)
      : super(const EmergencyRequestState());

  Future<void> requestEmergency({
    required String type,
    required double lat,
    required double lng,
    double? altitude,
    required String address,
  }) async {
    state = state.copyWith(status: EmergencyRequestStatus.loading);
    try {
      final emergency = await _repository.requestEmergency(
        type: type,
        lat: lat,
        lng: lng,
        altitude: altitude,
        address: address,
      );
      state = state.copyWith(
        status: EmergencyRequestStatus.success,
        emergency: emergency,
      );
    } catch (e) {
      state = state.copyWith(
        status: EmergencyRequestStatus.error,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void reset() {
    state = const EmergencyRequestState();
  }
}

final emergencyRequestProvider =
    StateNotifierProvider<EmergencyRequestNotifier, EmergencyRequestState>(
  (ref) => EmergencyRequestNotifier(ref.read(emergencyRepositoryProvider)),
);

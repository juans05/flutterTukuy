import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/socket_events.dart';
import '../../../../core/socket/socket_client.dart';

/// Modelo inmutable para un semáforo que recibe prioridad
class TrafficSignalData {
  final String id;
  final double lat;
  final double lng;
  final String? name;

  TrafficSignalData({
    required this.id,
    required this.lat,
    required this.lng,
    this.name,
  });
}

/// Estado del sistema de prioridad de tráfico
class TrafficPriorityState {
  final bool isActive;
  final List<TrafficSignalData> nextSignals;

  TrafficPriorityState({
    required this.isActive,
    required this.nextSignals,
  });

  TrafficPriorityState copyWith({
    bool? isActive,
    List<TrafficSignalData>? nextSignals,
  }) {
    return TrafficPriorityState(
      isActive: isActive ?? this.isActive,
      nextSignals: nextSignals ?? this.nextSignals,
    );
  }

  static TrafficPriorityState empty() {
    return TrafficPriorityState(isActive: false, nextSignals: []);
  }
}

/// Notifier que maneja el estado de prioridad de tráfico
class TrafficPriorityNotifier extends StateNotifier<TrafficPriorityState> {
  final SocketClient _socket;
  Timer? _deactivateTimer;

  TrafficPriorityNotifier(this._socket) : super(TrafficPriorityState.empty()) {
    _initializeSocket();
  }

  void _initializeSocket() {
    _socket.on(SocketEvents.trafficPriorityActive, _onTrafficPriorityEvent);
  }

  void _onTrafficPriorityEvent(dynamic data) {
    if (data is! Map<String, dynamic>) return;

    final signalIds = (data['signalIds'] as List<dynamic>?)
        ?.map((id) => id.toString())
        .toList() ?? [];

    final signalsData = (data['signals'] as List<dynamic>?)
        ?.map((s) {
          if (s is! Map<String, dynamic>) return null;
          return TrafficSignalData(
            id: s['id']?.toString() ?? '',
            lat: (s['lat'] as num?)?.toDouble() ?? 0.0,
            lng: (s['lng'] as num?)?.toDouble() ?? 0.0,
            name: s['name']?.toString(),
          );
        })
        .whereType<TrafficSignalData>()
        .toList() ?? [];

    // Tomar máximo los 2 primeros semáforos
    final nextSignals = signalsData.take(2).toList();

    state = state.copyWith(
      isActive: signalIds.isNotEmpty,
      nextSignals: nextSignals,
    );

    debugPrint(
      '[TrafficPriority] Evento recibido: ${signalIds.length} semáforos en prioridad',
    );

    // Reset automático después de 30 segundos sin nuevo evento
    _deactivateTimer?.cancel();
    if (signalIds.isNotEmpty) {
      _deactivateTimer = Timer(const Duration(seconds: 30), _deactivate);
    }
  }

  void _deactivate() {
    state = TrafficPriorityState.empty();
    debugPrint('[TrafficPriority] Prioridad expirada por timeout');
  }

  @override
  void dispose() {
    _socket.off(SocketEvents.trafficPriorityActive);
    _deactivateTimer?.cancel();
    super.dispose();
  }
}

/// Provider de Riverpod para el estado de prioridad de tráfico
final trafficPriorityProvider =
    StateNotifierProvider<TrafficPriorityNotifier, TrafficPriorityState>(
  (ref) => TrafficPriorityNotifier(SocketClient()),
);

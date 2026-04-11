import 'dart:async';
import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import '../constants/socket_events.dart';
import '../socket/socket_client.dart';

// ── Entrypoint del isolate ────────────────────────────────────────────────────
// Debe estar en top-level (no dentro de clase)
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_ConductorTaskHandler());
}

// ── Handler que corre en el isolate del foreground service ───────────────────
class _ConductorTaskHandler extends TaskHandler {
  StreamSubscription<Position>? _locationSub;
  String? _currentEmergencyId;
  SendPort? _sendPort;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    debugPrint('[FGService] Iniciando...');
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'jwt_token');
    
    // Recuperar ID de emergencia persistido (opcional)
    _currentEmergencyId = await storage.read(key: 'active_emergency_id');
    
    // Diagnóstico en Isolate
    if (token != null) {
      final tokenPreview = token.length > 10 ? '${token.substring(0, 10)}...' : token;
      debugPrint('[FGService] Token leido del storage en Isolate: L=${token.length}, Preview=$tokenPreview');
    }

    if (token == null || token.isEmpty) {
      debugPrint('[FGService] Sin token — abortando');
      return;
    }

    // Conectar socket
    SocketClient().connect(token);
    await SocketClient().waitForConnection();

    // Escuchar emergencias y reenviar al main isolate
    SocketClient().on('new_emergency', (data) {
      debugPrint('[FGService] new_emergency recibido: $data');
      _sendPort?.send({'event': 'new_emergency', 'data': data});
    });

    // Iniciar stream de ubicación
    _startGps();
    debugPrint('[FGService] Listo');
  }

  @override
  void onReceiveData(Object data) {
    if (data is Map && data['type'] == 'update_emergency') {
      _currentEmergencyId = data['emergencyId'] as String?;
      debugPrint('[FGService] EmergencyID actualizado: $_currentEmergencyId');
      // Reiniciar GPS para forzar emisión inmediata con el nuevo ID si es necesario
      _startGps();
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    debugPrint('[FGService] Deteniendo...');
    _locationSub?.cancel();
    SocketClient().off('new_emergency');
    SocketClient().disconnect();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Verificar que el socket sigue conectado cada intervalo
    if (!SocketClient().isConnected) {
      debugPrint('[FGService] Socket caído, reconectando...');
    }
  }

  void _startGps() {
    _locationSub?.cancel();
    _locationSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 3, // Se activa cada vez que te mueves 3 metros
      ),
    ).listen(
      (pos) {
        // Registro en tiempo real para verificar envío
        debugPrint('[FGService] Ubicación: ${pos.latitude}, ${pos.longitude}, Alt: ${pos.altitude}m (Vel: ${pos.speed} m/s)');
        
        // El método utilizado es Socket.io (tiempo real)
        SocketClient().emit(SocketEvents.updateLocation, {
          'lat': pos.latitude,
          'lng': pos.longitude,
          'altitude': pos.altitude,
          'speed': pos.speed,
          'heading': pos.heading,
          'emergencyId': _currentEmergencyId,
        });
      },
      onError: (e) {
        debugPrint('[FGService] Error en flujo GPS: $e');
      },
      cancelOnError: false,
    );
  }
}

// ── API pública ───────────────────────────────────────────────────────────────
class ForegroundTaskService {
  ForegroundTaskService._();

  static void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ambugo_conductor',
        channelName: 'AmbuGo Conductor',
        channelDescription: 'GPS y socket activos mientras estás disponible',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(30000), // onRepeatEvent cada 30s
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<void> start() async {
    await FlutterForegroundTask.startService(
      serviceId: 1001,
      notificationTitle: 'AmbuGo — En servicio',
      notificationText: 'GPS activo · Esperando emergencias',
      notificationIcon: null,
      callback: startCallback,
    );
  }

  /// Actualiza dinámicamente el ID de la emergencia activa en el servicio de segundo plano.
  static Future<void> updateEmergency(String? emergencyId) async {
    if (await isRunning) {
      FlutterForegroundTask.sendDataToTask({
        'type': 'update_emergency',
        'emergencyId': emergencyId,
      });
      
      // Persistir para que sobreviva a reinicios del isolate
      const storage = FlutterSecureStorage();
      await storage.write(key: 'active_emergency_id', value: emergencyId);
    }
  }

  static Future<void> stop() async {
    await FlutterForegroundTask.stopService();
  }

  static Future<bool> get isRunning => FlutterForegroundTask.isRunningService;

  /// Registra un callback que recibe los datos de new_emergency desde el isolate.
  static void onEmergency(void Function(Map<String, dynamic>) callback) {
    FlutterForegroundTask.addTaskDataCallback((data) {
      if (data is Map && data['event'] == 'new_emergency') {
        callback(Map<String, dynamic>.from(data['data'] as Map));
      }
    });
  }

  static void removeEmergencyCallback() {
    FlutterForegroundTask.removeTaskDataCallback((_) {});
  }
}

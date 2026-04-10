import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/app_config.dart';

class SocketClient {
  static final SocketClient _instance = SocketClient._internal();
  factory SocketClient() => _instance;
  SocketClient._internal();

  io.Socket? _socket;

  // Exponential backoff state
  int _retryCount = 0;
  static const _maxRetryDelaySeconds = 30;
  Timer? _reconnectTimer;

  bool get isConnected => _socket?.connected ?? false;

  /// Connects to the tracking namespace with the provided JWT access token.
  void connect(String token) {
    if (token == 'undefined' || token.isEmpty) {
      debugPrint('[SocketClient] Aborting connection: Invalid or empty token');
      return;
    }
    
    // Diagnóstico de Token
    final tokenPreview = token.length > 10 ? '${token.substring(0, 10)}...' : token;
    debugPrint('[SocketClient] Intentando conectar. Longitud Token: ${token.length}, Preview: $tokenPreview');

    if (_socket != null && _socket!.connected) return;

    _socket = io.io(
      '${AppConfig.wsUrl}/tracking',
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setQuery(
              {'token': token}) // Enviamos el token en la consulta inicial
          .setAuth({'token': token}) // Estándar moderno de Socket.io
          .enableForceNew() // Evita reusar sesiones fallidas
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(30)
          .setReconnectionDelay(3000)
          .setReconnectionDelayMax(30000) // Manejamos la reconexión manualmente
          .setTimeout(15000)
          //.setAuth({'token': token})
          .build(),
    );

    _socket!.onConnect((_) {
      debugPrint('[SocketClient] Connected to /tracking');
      _retryCount = 0;
      _reconnectTimer?.cancel();
    });

    _socket!.onDisconnect((reason) {
      debugPrint('[SocketClient] Disconnected. Reason: $reason');
      _scheduleReconnect(token);
    });

    _socket!.onConnectError((error) {
      debugPrint('[SocketClient] Connection error: $error');
      _scheduleReconnect(token);
    });

    _socket!.onConnectTimeout((data) {
      debugPrint('[SocketClient] Connection timeout: $data');
      _scheduleReconnect(token);
    });

    _socket!.connect();
  }

  /// Disconnects and cancels any pending reconnect.
  void disconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _retryCount = 0;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    debugPrint('[SocketClient] Disconnected manually');
  }

  /// Waits until the socket is connected, or until [timeout] elapses.
  Future<void> waitForConnection(
      {Duration timeout = const Duration(seconds: 8)}) async {
    if (isConnected) return;
    final completer = Completer<void>();
    void handler(_) {
      if (!completer.isCompleted) completer.complete();
    }

    _socket?.on('connect', handler);
    try {
      await completer.future.timeout(timeout);
    } catch (_) {
      // Timeout — proceed anyway; stream will retry
    } finally {
      _socket?.off('connect', handler);
    }
  }

  /// Emits an event with optional data payload.
  void emit(String event, dynamic data) {
    if (_socket == null || !_socket!.connected) {
      debugPrint('[SocketClient] Cannot emit "$event" — not connected');
      return;
    }
    _socket!.emit(event, data);
  }

  /// Registers a listener for a server-emitted event.
  void on(String event, Function(dynamic) callback) {
    _socket?.on(event, callback);
  }

  /// Removes a listener for a specific event.
  void off(String event) {
    _socket?.off(event);
  }

  // ── Private helpers ──────────────────────────────────────────────────────

  void _scheduleReconnect(String token) {
    if (_reconnectTimer?.isActive ?? false) return;

    final delaySeconds = (_retryCount == 0 ? 1 : (1 << _retryCount))
        .clamp(1, _maxRetryDelaySeconds);
    _retryCount++;

    debugPrint(
        '[SocketClient] Reconnecting in ${delaySeconds}s (attempt $_retryCount)');

    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (_socket != null && !(_socket!.connected)) {
        _socket!.connect();
      }
    });
  }
}

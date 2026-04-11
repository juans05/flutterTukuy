import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/socket_events.dart';
import '../../../../core/socket/socket_client.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/polyline_utils.dart';
import '../../data/conductor_datasource.dart';
import '../../../../core/services/foreground_task_service.dart';
import '../providers/traffic_priority_provider.dart';
import '../widgets/traffic_priority_banner.dart';

/// Estados del flujo de navegación del conductor
enum _NavStep { enRoute, arrived, completing }

/// Widget local para marcador de semáforo con pulso animado
class _TrafficSignalPulseMarker extends StatefulWidget {
  final LatLng position;
  final String signalId;

  const _TrafficSignalPulseMarker({
    required this.position,
    required this.signalId,
  });

  @override
  State<_TrafficSignalPulseMarker> createState() =>
      _TrafficSignalPulseMarkerState();
}

class _TrafficSignalPulseMarkerState extends State<_TrafficSignalPulseMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 1.0, end: 2.2).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Anillo exterior pulsante (fade out + scale)
        AnimatedBuilder(
          animation: _animController,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.blue[600]!
                        .withOpacity(_opacityAnimation.value * 0.6),
                    width: 2,
                  ),
                ),
              ),
            );
          },
        ),
        // Anillo intermedio
        AnimatedBuilder(
          animation: _animController,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value * 0.7,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.blue[400]!
                        .withOpacity(_opacityAnimation.value * 0.4),
                    width: 1.5,
                  ),
                ),
              ),
            );
          },
        ),
        // Círculo central azul sólido
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.blue[700],
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.blue[700]!.withOpacity(0.5),
                blurRadius: 8,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            Icons.traffic,
            color: Colors.white,
            size: 20,
          ),
        ),
      ],
    );
  }
}

class ConductorNavigationScreen extends ConsumerStatefulWidget {
  final String emergencyId;
  final double userLat;
  final double userLng;
  final String userName;
  final String polyline;

  const ConductorNavigationScreen({
    super.key,
    required this.emergencyId,
    required this.userLat,
    required this.userLng,
    required this.userName,
    this.polyline = '',
  });

  @override
  ConsumerState<ConductorNavigationScreen> createState() =>
      _ConductorNavigationScreenState();
}

class _ConductorNavigationScreenState
    extends ConsumerState<ConductorNavigationScreen> {
  _NavStep _step = _NavStep.enRoute;

  // Posición actual del conductor
  LatLng? _myPosition;
  Timer? _gpsTimer;
  bool _loadingAction = false;

  // Controller del mapa para centrar dinámicamente
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _startGpsStream();
    _joinEmergencyRoom();
    // Activar ID de emergencia en el servicio de segundo plano
    ForegroundTaskService.updateEmergency(widget.emergencyId);
  }

  /// Espera a que el socket esté conectado antes de unirse a la sala,
  /// evitando que el evento se descarte en silencio si la conexión aún no está lista.
  Future<void> _joinEmergencyRoom() async {
    await SocketClient().waitForConnection();
    if (!mounted) return;
    SocketClient().emit(SocketEvents.joinEmergency, {
      'emergencyId': widget.emergencyId,
    });
  }

  @override
  void dispose() {
    _gpsTimer?.cancel();
    // Salir de la sala de la emergencia
    SocketClient().emit(SocketEvents.leaveEmergency, {
      'emergencyId': widget.emergencyId,
    });
    super.dispose();
  }

  /// Inicia el stream de GPS: cada 1 segundo obtiene posición y emite al socket.
  Future<void> _startGpsStream() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) return;

    // Primera posición inmediata
    await _emitPosition();

    // Luego cada 1 segundo
    _gpsTimer = Timer.periodic(const Duration(seconds: 1), (_) => _emitPosition());
  }

  Future<void> _emitPosition() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final latLng = LatLng(pos.latitude, pos.longitude);

      // Emitir al socket con emergencyId para que el backend retransmita al usuario
      SocketClient().emit(SocketEvents.updateLocation, {
        'lat': pos.latitude,
        'lng': pos.longitude,
        'speed': pos.speed,
        'heading': pos.heading,
        'emergencyId': widget.emergencyId,
      });

      if (mounted) {
        setState(() => _myPosition = latLng);
        // Centrar mapa en la posición del conductor
        try {
          _mapController.move(latLng, _mapController.camera.zoom);
        } catch (_) {
          // MapController puede no estar listo en el primer frame
        }
      }
    } catch (_) {
      // GPS no disponible — omitir este tick
    }
  }

  Future<void> _onArrived() async {
    if (_loadingAction) return;
    setState(() => _loadingAction = true);
    try {
      await ref
          .read(conductorDatasourceProvider)
          .arrivedEmergency(widget.emergencyId);
      if (mounted) setState(() { _step = _NavStep.arrived; _loadingAction = false; });
    } on DioException catch (e) {
      _showError(e);
    } catch (_) {
      _showError(null);
    }
  }

  Future<void> _onComplete() async {
    // Mostrar diálogo para ingresar el monto del servicio
    final double? amount = await _showAmountDialog();
    if (amount == null || !mounted) return;

    setState(() => _loadingAction = true);
    try {
      await ref
          .read(conductorDatasourceProvider)
          .completeEmergency(widget.emergencyId, amount);
      if (!mounted) return;
      // Servicio completado — volver al home del conductor
      context.go('/conductor/home');
    } on DioException catch (e) {
      _showError(e);
    } catch (_) {
      _showError(null);
    }
  }

  Future<double?> _showAmountDialog() async {
    final controller = TextEditingController();
    return showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Monto del Servicio'),
        content: TextField(
          controller: controller,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: 'S/ ',
            hintText: '0.00',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value >= 0) {
                Navigator.of(ctx).pop(value);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.available,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  void _showError(DioException? e) {
    if (!mounted) return;
    final msg = e != null
        ? ((e.response?.data as Map?)?['data']?['message'] ??
            (e.response?.data as Map?)?['message'] ??
            'Error al actualizar estado')
        : 'Error inesperado. Intenta de nuevo.';
    setState(() => _loadingAction = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userPoint = LatLng(widget.userLat, widget.userLng);
    final myPoint = _myPosition ?? LatLng(widget.userLat - 0.005, widget.userLng - 0.005);

    // Decodificar la polilínea de la ruta
    final List<LatLng> routePoints = PolylineUtils.decodePolyline(widget.polyline);

    // Obtener estado de prioridad de tráfico desde Riverpod
    final priorityState = ref.watch(trafficPriorityProvider);

    return Scaffold(
      body: Stack(
        children: [
          // ── Mapa ────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: myPoint,
              initialZoom: 15.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'pe.ambugo.mobile',
              ),
              // Línea de ruta real calculada por Google Maps / IA
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints.isNotEmpty ? routePoints : [myPoint, userPoint],
                    color: AppColors.primary,
                    strokeWidth: 5,
                    isDotted: routePoints.isEmpty, // Punteda si es fallback
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  // Posición del conductor (azul)
                  Marker(
                    point: myPoint,
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 6),
                        ],
                      ),
                      child: const Icon(Icons.local_hospital,
                          color: Colors.white, size: 22),
                    ),
                  ),
                  // Posición del usuario (rojo)
                  Marker(
                    point: userPoint,
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.emergency,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 6),
                        ],
                      ),
                      child: const Icon(Icons.person_pin_circle,
                          color: Colors.white, size: 22),
                    ),
                  ),
                  // Marcadores de semáforos en prioridad (máx 2)
                  ...priorityState.nextSignals.map((signal) {
                    return Marker(
                      point: LatLng(signal.lat, signal.lng),
                      width: 40,
                      height: 40,
                      child: _TrafficSignalPulseMarker(
                        position: LatLng(signal.lat, signal.lng),
                        signalId: signal.id,
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),

          // ── Card superior: datos del paciente ───────────────────────────
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 10)
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.emergency.withAlpha(26),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person,
                        color: AppColors.emergency, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.userName, style: AppTextStyles.h2),
                        Text(
                          _step == _NavStep.enRoute
                              ? 'En camino al paciente'
                              : 'Atendiendo al paciente',
                          style: TextStyle(
                            color: _step == _NavStep.enRoute
                                ? AppColors.primary
                                : Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Indicador GPS
                  Icon(
                    Icons.gps_fixed,
                    color: _myPosition != null
                        ? Colors.green
                        : Colors.grey,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),

          // ── Banner de Prioridad Virtual ──────────────────────────────────
          if (priorityState.isActive)
            Positioned(
              bottom: 250,
              left: 0,
              right: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) {
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  );
                },
                child: TrafficPriorityBanner(
                  key: ValueKey(priorityState.nextSignals.length),
                  signalCount: priorityState.nextSignals.length,
                ),
              ),
            ),

          // ── Panel inferior de acciones ───────────────────────────────────
          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 12)
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_step == _NavStep.enRoute) ...[
                    Row(
                      children: [
                        const Icon(Icons.navigation_outlined,
                            color: AppColors.primary),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('En camino al paciente',
                                  style: AppTextStyles.body),
                              Text('GPS activo — streaming en tiempo real',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecond,
                                  )),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildActionButton(
                      label: 'LLEGUÉ AL PACIENTE',
                      color: AppColors.primary,
                      onPressed: _onArrived,
                    ),
                  ] else if (_step == _NavStep.arrived) ...[
                    Row(
                      children: [
                        const Icon(Icons.check_circle_outline,
                            color: Colors.green),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Paciente siendo atendido',
                                  style: AppTextStyles.body),
                              Text('Registra el monto al finalizar',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecond,
                                  )),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildActionButton(
                      label: 'FINALIZAR SERVICIO',
                      color: AppColors.emergency,
                      onPressed: _onComplete,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _loadingAction ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: color.withAlpha(128),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _loadingAction
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : Text(label,
                style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}

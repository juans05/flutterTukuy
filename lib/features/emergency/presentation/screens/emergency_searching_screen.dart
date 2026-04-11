import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/socket_events.dart';
import '../../../../core/socket/socket_client.dart';

/// Pantalla de espera activa mientras el sistema busca una ambulancia disponible.
/// Conecta al socket /tracking, hace join_emergency y espera:
///   • emergency_assigned  → navega a /map con los datos de la ambulancia
///   • no_ambulance_available → muestra estado sin disponibilidad
class EmergencySearchingScreen extends ConsumerStatefulWidget {
  final String emergencyId;

  const EmergencySearchingScreen({super.key, required this.emergencyId});

  @override
  ConsumerState<EmergencySearchingScreen> createState() =>
      _EmergencySearchingScreenState();
}

class _EmergencySearchingScreenState
    extends ConsumerState<EmergencySearchingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  String _statusMessage = 'Buscando ambulancia disponible...';
  bool _noAmbulance = false;
  bool _assigned = false;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _connectAndListen();
  }

  Future<void> _connectAndListen() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'jwt_token');
    if (token == null) return;

    final socket = SocketClient();
    socket.connect(token);

    // Esperar conexión confirmada antes de unirse a la sala,
    // evitando que el evento se descarte si el handshake aún no terminó.
    await socket.waitForConnection();
    if (!mounted) return;

    // Unirse a la sala de esta emergencia
    socket.emit(SocketEvents.joinEmergency, {'emergencyId': widget.emergencyId});

    // Escuchar asignación exitosa
    socket.on(SocketEvents.emergencyAssigned, _onEmergencyAssigned);

    // Escuchar falta de disponibilidad
    socket.on(SocketEvents.noAmbulance, _onNoAmbulance);
  }

  void _onEmergencyAssigned(dynamic data) {
    if (!mounted || _assigned) return;
    _assigned = true;

    _pulseController.stop();

    // Navegar al mapa pasando los datos de la ambulancia asignada
    final Map<String, dynamic> assignedData =
        (data is Map) ? Map<String, dynamic>.from(data) : {};
    assignedData['emergencyId'] = widget.emergencyId;
    assignedData['polyline'] = data?['polyline'] ?? ''; // Nueva

    // Pequeño delay para que el usuario vea el estado "asignado"
    setState(() {
      _statusMessage = '¡Ambulancia en camino!';
    });

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        context.pushReplacement('/map', extra: assignedData);
      }
    });
  }

  void _onNoAmbulance(dynamic _) {
    if (!mounted || _noAmbulance) return;
    setState(() {
      _noAmbulance = true;
      _statusMessage =
          'No hay ambulancias disponibles en un radio de 20 km.\nIntenta nuevamente en unos minutos.';
    });
    _pulseController.stop();
  }

  @override
  void dispose() {
    _pulseController.dispose();

    final socket = SocketClient();
    // Limpiar listeners propios de esta pantalla
    socket.off(SocketEvents.emergencyAssigned);
    socket.off(SocketEvents.noAmbulance);

    if (_assigned) {
      // Emergencia asignada → el socket sigue vivo para que MapScreen reciba
      // eventos ambulance_location. No desconectar ni dejar la sala aún.
    } else {
      // Cancelado o sin ambulancia → salir de la sala y cortar conexión
      socket.emit(SocketEvents.leaveEmergency, {'emergencyId': widget.emergencyId});
      socket.disconnect();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () {
            // Cancelar escucha antes de salir
            context.pop();
          },
        ),
        title: const Text(
          'Solicitud en curso',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Ícono pulsante ────────────────────────────────────────────
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: (_noAmbulance || _assigned) ? 1.0 : _pulseAnimation.value,
                    child: child,
                  );
                },
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _noAmbulance
                        ? Colors.orange.withAlpha(38)
                        : _assigned
                            ? Colors.green.withAlpha(38)
                            : AppColors.emergency.withAlpha(38),
                    border: Border.all(
                      color: _noAmbulance
                          ? Colors.orange.withAlpha(128)
                          : _assigned
                              ? Colors.green.withAlpha(128)
                              : AppColors.emergency.withAlpha(128),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    _noAmbulance
                        ? Icons.warning_amber_rounded
                        : _assigned
                            ? Icons.check_circle_outline_rounded
                            : Icons.local_hospital_rounded,
                    size: 72,
                    color: _noAmbulance
                        ? Colors.orange
                        : _assigned
                            ? Colors.green
                            : AppColors.emergency,
                  ),
                ),
              ),

              const SizedBox(height: 48),

              // ── Mensaje de estado ─────────────────────────────────────────
              Text(
                _noAmbulance
                    ? '😔 Sin disponibilidad'
                    : _assigned
                        ? '✅ Ambulancia asignada'
                        : '🚨 Despachando',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              Text(
                _statusMessage,
                style: TextStyle(
                  color: Colors.white.withAlpha(153),
                  fontSize: 15,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              // ── ID de emergencia ──────────────────────────────────────────
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'ID: ${widget.emergencyId.length >= 8 ? widget.emergencyId.substring(0, 8).toUpperCase() : widget.emergencyId.toUpperCase()}...',
                  style: TextStyle(
                    color: Colors.white.withAlpha(102),
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ),

              const SizedBox(height: 64),

              // ── Loading indicator o botón de reintentar ───────────────────
              if (!_noAmbulance && !_assigned)
                Column(
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(
                        color: AppColors.emergency,
                        strokeWidth: 2.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'El sistema está buscando en un radio de hasta 20 km',
                      style: TextStyle(
                        color: Colors.white.withAlpha(89),
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              else if (_noAmbulance)
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => context.pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emergency,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Volver e intentar de nuevo',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.go('/map'),
                      child: Text(
                        'Ir al mapa',
                        style: TextStyle(
                          color: Colors.white.withAlpha(128),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

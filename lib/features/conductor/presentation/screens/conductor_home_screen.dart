import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/foreground_task_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/conductor_datasource.dart';

class ConductorHomeScreen extends ConsumerStatefulWidget {
  const ConductorHomeScreen({super.key});

  @override
  ConsumerState<ConductorHomeScreen> createState() =>
      _ConductorHomeScreenState();
}

class _ConductorHomeScreenState extends ConsumerState<ConductorHomeScreen> {
  bool _isAvailable = false;
  bool _isTogglingStatus = false;

  Map<String, dynamic>? _ambulance;
  bool _loadingAmbulance = true;

  ConductorDayStats _stats = ConductorDayStats.empty();
  bool _loadingStats = true;

  @override
  void initState() {
    super.initState();
    _loadData();
    _requestInitialPermissions(); // Solicitar permisos desde el inicio de sesión
    // Escuchar emergencias que llegan desde el foreground service (background)
    ForegroundTaskService.onEmergency(_onNewEmergency);
  }

  Future<void> _requestInitialPermissions() async {
    LocationPermission permission = await Geolocator.checkPermission();
    
    // 1. Pedir permiso básico (foreground)
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    
    // 2. Pedir permiso "Siempre" (background) si el básico fue aceptado
    // Nota: En Android 11+, esto puede abrir los ajustes del sistema.
    if (permission == LocationPermission.whileInUse) {
      permission = await Geolocator.requestPermission();
    }

    // 3. Pedir notificación (Android 13+)
    await FlutterForegroundTask.requestNotificationPermission();
  }

  @override
  void dispose() {
    ForegroundTaskService.removeEmergencyCallback();
    super.dispose();
  }

  Future<void> _loadData() async {
    final ds = ref.read(conductorDatasourceProvider);
    final results = await Future.wait([
      ds.getMyAmbulance(),
      ds.getDayStats(),
    ]);
    if (mounted) {
      setState(() {
        _ambulance = results[0] as Map<String, dynamic>?;
        _loadingAmbulance = false;
        _stats = results[1] as ConductorDayStats;
        _loadingStats = false;
        final status = (_ambulance?['status'] as String?) ?? 'offline';
        _isAvailable = status == 'available';
      });
      if (_isAvailable && !(await ForegroundTaskService.isRunning)) {
        await _startService();
      }
    }
  }

  Future<void> _toggleAvailability() async {
    final newValue = !_isAvailable;
    final statusStr = newValue ? 'available' : 'offline';

    setState(() => _isTogglingStatus = true);
    try {
      await ref.read(conductorDatasourceProvider).updateStatus(statusStr);
      setState(() => _isAvailable = newValue);
      if (newValue) {
        await _startService();
      } else {
        await ForegroundTaskService.stop();
      }
    } catch (e) {
      debugPrint('[DISPONIBLE] ERROR: $e');
    } finally {
      if (mounted) setState(() => _isTogglingStatus = false);
    }
  }

  Future<void> _startService() async {
    // Solicitar permisos de ubicación si falta
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) return;

    // Solicitar permiso de notificaciones (Android 13+)
    await FlutterForegroundTask.requestNotificationPermission();

    await ForegroundTaskService.start();
  }

  void _onNewEmergency(Map<String, dynamic> data) {
    if (!mounted) return;
    context.push('/conductor/alert', extra: data);
  }

  void _showSimulateDialog(BuildContext ctx) {
    final controller = TextEditingController();
    showDialog<void>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Simular emergencia'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'ID de emergencia (UUID)',
            hintText: 'Pega el ID de una emergencia real',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final id = controller.text.trim();
              if (id.isEmpty) return;
              Navigator.pop(dialogCtx);
              ctx.push('/conductor/alert', extra: {
                'emergencyId': id,
                'userLat': -12.046374,
                'userLng': -77.042793,
                'userName': 'Paciente (Simulado)',
                'bloodType': 'O+',
                'allergies': 'Ninguna',
                'address': 'Lima, Perú (simulación)',
                'polyline': '',
              });
            },
            child: const Text('Simular'),
          ),
        ],
      ),
    );
  }

  String get _plateLine {
    if (_ambulance == null) return '—';
    final plate = _ambulance!['plate'] ?? '—';
    final type = _ambulance!['type'] ?? '';
    return 'Placa: $plate (Tipo $type)';
  }

  @override
  Widget build(BuildContext context) {
    return WithForegroundTask(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Panel Conductor'),
          actions: [
            IconButton(
              icon: const Icon(Icons.history),
              onPressed: () => context.push('/history'),
            ),
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.red),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Cerrar Sesión'),
                    content: const Text('¿Estás seguro de que deseas salir? El rastreo GPS se detendrá totalmente.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancelar'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          ref.read(authProvider.notifier).logout();
                        },
                        child: const Text('Salir', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // ── Toggle disponibilidad ──────────────────────────────────
                GestureDetector(
                  onTap: _isTogglingStatus ? null : _toggleAvailability,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: _isAvailable
                          ? AppColors.available.withOpacity(0.1)
                          : Colors.grey[200],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _isAvailable ? AppColors.available : Colors.grey,
                        width: 4,
                      ),
                    ),
                    child: _isTogglingStatus
                        ? SizedBox(
                            width: 60,
                            height: 60,
                            child: CircularProgressIndicator(
                              color: _isAvailable
                                  ? AppColors.available
                                  : Colors.grey,
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isAvailable
                                    ? Icons.check_circle_outline
                                    : Icons.power_settings_new,
                                size: 60,
                                color: _isAvailable
                                    ? AppColors.available
                                    : Colors.grey,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _isAvailable ? 'DISPONIBLE' : 'NO DISPONIBLE',
                                style: TextStyle(
                                  color: _isAvailable
                                      ? AppColors.available
                                      : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 40),

                // ── Tarjeta de Ambulancia ──────────────────────────────────
                _loadingAmbulance
                    ? const Center(child: CircularProgressIndicator())
                    : _buildAmbulanceCard(),

                const SizedBox(height: 16),

                // ── Estadísticas del día ───────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Rendimiento del día',
                          style: AppTextStyles.subtitle),
                      const SizedBox(height: 16),
                      _loadingStats
                          ? const Center(child: CircularProgressIndicator())
                          : Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                _buildStatItem('Servicios',
                                    '${_stats.services}',
                                    Icons.check_circle, Colors.green),
                                _buildStatItem(
                                    'Soles',
                                    'S/ ${_stats.totalAmount.toStringAsFixed(0)}',
                                    Icons.payments,
                                    Colors.orange),
                              ],
                            ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // ── Botón de simulación (demo) ─────────────────────────────
                TextButton.icon(
                  onPressed: () => _showSimulateDialog(context),
                  icon: const Icon(Icons.bug_report),
                  label: const Text('Simular Alerta de Emergencia'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAmbulanceCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.local_hospital, color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Unidad Actual', style: AppTextStyles.body),
                Text(
                  _plateLine,
                  style: AppTextStyles.h2,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(value, style: AppTextStyles.h2),
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: AppColors.textSecond)),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/ambu_button.dart';
import '../providers/emergency_provider.dart';

enum EmergencyType { critical, urgent, transfer }

extension EmergencyTypeExt on EmergencyType {
  String get apiValue {
    switch (this) {
      case EmergencyType.critical:
        return 'critical';
      case EmergencyType.urgent:
        return 'urgent';
      case EmergencyType.transfer:
        return 'transfer';
    }
  }
}

class EmergencyScreen extends ConsumerStatefulWidget {
  const EmergencyScreen({super.key});

  @override
  ConsumerState<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends ConsumerState<EmergencyScreen> {
  final MapController _mapController = MapController();
  EmergencyType _selectedType = EmergencyType.critical;
  Position? _currentPosition;
  bool _loadingLocation = true;
  String _address = 'Obteniendo ubicación...';

  @override
  void initState() {
    super.initState();
    _checkSession();
    _loadLocation();
  }

  Future<void> _checkSession() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'jwt_token');
    if (token == null || token.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sesión expirada o no iniciada. Por favor, ingresa de nuevo.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _loadLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _loadingLocation = false;
          _address = 'Servicios de ubicación desactivados';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _loadingLocation = false;
            _address = 'Permiso de ubicación denegado';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _loadingLocation = false;
          _address = 'Permiso de ubicación denegado permanentemente';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      if (!mounted) return;

      setState(() {
        _currentPosition = pos;
        _loadingLocation = false;
        _address =
            'Lat: ${pos.latitude.toStringAsFixed(5)}, Lng: ${pos.longitude.toStringAsFixed(5)}';
      });

      // MOVER EL MAPA: Salta de Alfonso Ugarte a tu ubicación real
      _mapController.move(LatLng(pos.latitude, pos.longitude), 15.0);
    } catch (e) {
      setState(() {
        _loadingLocation = false;
        _address = 'No se pudo obtener la ubicación';
      });
    }
  }

  Future<void> _requestAmbulance() async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Espera mientras obtenemos tu ubicación'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Llamar al provider
    ref.read(emergencyRequestProvider.notifier).requestEmergency(
          type: _selectedType.apiValue,
          lat: _currentPosition!.latitude,
          lng: _currentPosition!.longitude,
          altitude: _currentPosition!.altitude,
          address: _address,
        ).then((_) {
      if (!mounted) return;
      final state = ref.read(emergencyRequestProvider);
      if (state.status == EmergencyRequestStatus.success) {
        final emergencyId = state.emergency?['id'] as String? ?? 'unknown';
        ref.read(emergencyRequestProvider.notifier).reset();
        context.push('/emergency/searching?id=$emergencyId');
      } else if (state.status == EmergencyRequestStatus.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(state.errorMessage ?? 'Error al solicitar ambulancia'),
            backgroundColor: AppColors.emergency,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final requestState = ref.watch(emergencyRequestProvider);
    final isLoading = requestState.status == EmergencyRequestStatus.loading;

    // Mapa centrado en la posición real o Lima por defecto
    final mapCenter = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : const LatLng(-12.046374, -77.042793);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitar Ambulancia'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: isLoading ? null : () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // ── Mapa con ubicación real ───────────────────────────────────────
          SizedBox(
            height: 200,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: mapCenter,
                initialZoom: 15.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'pe.ambugo.mobile',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: mapCenter,
                      width: 24,
                      height: 24,
                      child: const Icon(
                        Icons.my_location,
                        color: AppColors.emergency,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Ubicación ─────────────────────────────────────────────
                  const Text('Tu ubicación actual',
                      style: AppTextStyles.subtitle),
                  const SizedBox(height: 4),
                  if (_loadingLocation)
                    const Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('Obteniendo ubicación...'),
                      ],
                    )
                  else
                    Text(_address, style: AppTextStyles.h2),

                  const SizedBox(height: 24),

                  // ── Tipo de emergencia ────────────────────────────────────
                  const Text('Tipo de emergencia',
                      style: AppTextStyles.subtitle),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      _buildTypeChip(
                          EmergencyType.critical, '🚨 Crítica', Colors.red),
                      const SizedBox(width: 8),
                      _buildTypeChip(
                          EmergencyType.urgent, '⚠️ Urgente', Colors.orange),
                      const SizedBox(width: 8),
                      _buildTypeChip(
                          EmergencyType.transfer, '🚗 Traslado', Colors.blue),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ── Card de precio ────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEEEEEE)),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Servicio de emergencia',
                                style: AppTextStyles.body),
                            Text('S/ 150.00', style: AppTextStyles.h2),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(color: Colors.grey[100]),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.info_outline,
                                size: 16, color: AppColors.textSecond),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'El pago se realiza al finalizar el servicio.',
                                style:
                                    AppTextStyles.caption.copyWith(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── Botón principal ───────────────────────────────────────
                  isLoading
                      ? Container(
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.emergency.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text(
                                  'Enviando solicitud...',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : AmbuButton(
                          text: 'SOLICITAR AMBULANCIA',
                          onPressed: () => _requestAmbulance(),
                          isLoading: _loadingLocation,
                          color: AppColors.emergency,
                        ),

                  const SizedBox(height: 16),
                  const Text(
                    'Al solicitar, aceptas que la ambulancia se dirija a tu ubicación y se generará un cobro por el servicio.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 10, color: AppColors.textSecond),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeChip(EmergencyType type, String label, Color color) {
    final isSelected = _selectedType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedType = type),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.1) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : const Color(0xFFEEEEEE),
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? color : AppColors.textSecond,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

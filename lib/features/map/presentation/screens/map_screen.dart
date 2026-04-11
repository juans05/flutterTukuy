import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/socket_events.dart';
import '../../../../core/socket/socket_client.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/widgets/ambu_snackbar.dart';
import '../../../../core/utils/polyline_utils.dart';
import 'package:dio/dio.dart';

// ── Model ─────────────────────────────────────────────────────────────────────

class _AmbulanceMarker {
  final String id;
  final double lat;
  final double lng;
  final String status;

  const _AmbulanceMarker({
    required this.id,
    required this.lat,
    required this.lng,
    required this.status,
  });

  _AmbulanceMarker copyWith({double? lat, double? lng, String? status}) {
    return _AmbulanceMarker(
      id: id,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      status: status ?? this.status,
    );
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

final _nearbyAmbulancesProvider =
    StateNotifierProvider<_NearbyAmbulancesNotifier, List<_AmbulanceMarker>>(
  (ref) => _NearbyAmbulancesNotifier(ref.read(dioProvider)),
);

class _NearbyAmbulancesNotifier extends StateNotifier<List<_AmbulanceMarker>> {
  final Dio _dio;

  _NearbyAmbulancesNotifier(this._dio) : super([]);

  Future<void> fetchNearby({required double lat, required double lng}) async {
    try {
      final response = await _dio.get(
        '/ambulances/nearby',
        queryParameters: {'lat': lat, 'lng': lng, 'radius': 5000},
      );
      final raw = response.data;
      List<dynamic> list;
      if (raw is Map &&
          raw.containsKey('data') &&
          raw.containsKey('statusCode')) {
        list = (raw['data'] as List<dynamic>?) ?? [];
      } else if (raw is List) {
        list = raw;
      } else {
        list = [];
      }

      state = list.map((item) {
        final m = item as Map<String, dynamic>;
        return _AmbulanceMarker(
          id: m['id']?.toString() ?? '',
          lat: (m['locationLat'] as num?)?.toDouble() ?? 0.0,
          lng: (m['locationLng'] as num?)?.toDouble() ?? 0.0,
          status: m['status']?.toString() ?? 'available',
        );
      }).toList();
    } on DioException {
      // Silently fail — keep existing markers
    }
  }

  void updatePosition(String ambulanceId, double lat, double lng, String? status) {
    state = state.map((a) {
      if (a.id == ambulanceId) {
        return a.copyWith(lat: lat, lng: lng, status: status);
      }
      return a;
    }).toList();
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class MapScreen extends ConsumerStatefulWidget {
  /// When navigating from an active emergency, pass the emergencyId
  /// so we can join the socket room and receive live ambulance updates.
  final String? emergencyId;
  final String? polyline;

  const MapScreen({super.key, this.emergencyId, this.polyline});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final MapController _mapController = MapController();
  int _currentIndex = 0;

  LatLng? _userLocation;
  bool _locating = true;
  StreamSubscription<Position>? _positionSub;

  final SocketClient _socket = SocketClient();

  @override
  void initState() {
    super.initState();
    _initLocation();
    _initSocket();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    if (widget.emergencyId != null) {
      _socket.emit(SocketEvents.leaveEmergency, {'emergencyId': widget.emergencyId});
    }
    _socket.off(SocketEvents.ambulanceLocation);
    super.dispose();
  }

  // ── GPS ───────────────────────────────────────────────────────────────────

  Future<void> _initLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          AmbuSnackbar.showError(context, 'Activa el GPS para ver ambulancias cercanas');
        }
        setState(() => _locating = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            AmbuSnackbar.showError(context, 'Permiso de ubicación denegado');
          }
          setState(() => _locating = false);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          AmbuSnackbar.showError(
            context,
            'Permiso de ubicación permanentemente denegado. Actívalo en Configuración.',
          );
        }
        setState(() => _locating = false);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      final latlng = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _userLocation = latlng;
        _locating = false;
      });
      _mapController.move(latlng, 14.0);

      // Fetch nearby ambulances once we have location
      await ref
          .read(_nearbyAmbulancesProvider.notifier)
          .fetchNearby(lat: pos.latitude, lng: pos.longitude);

      // Listen to position changes for the user marker
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 20,
        ),
      ).listen((p) {
        if (mounted) {
          setState(() => _userLocation = LatLng(p.latitude, p.longitude));
        }
      });
    } catch (e) {
      if (mounted) {
        AmbuSnackbar.showError(context, 'Error al obtener ubicación: $e');
        setState(() => _locating = false);
      }
    }
  }

  // ── Socket ────────────────────────────────────────────────────────────────

  void _initSocket() {
    if (!_socket.isConnected) return;

    // If we have an emergencyId, join the room to receive live updates
    if (widget.emergencyId != null) {
      _socket.emit(
        SocketEvents.joinEmergency,
        {'emergencyId': widget.emergencyId},
      );
    }

    _socket.on(SocketEvents.ambulanceLocation, (data) {
      if (data is Map) {
        final ambulanceId = data['ambulanceId']?.toString() ?? '';
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        final status = data['status']?.toString();
        if (ambulanceId.isNotEmpty && lat != null && lng != null) {
          ref
              .read(_nearbyAmbulancesProvider.notifier)
              .updatePosition(ambulanceId, lat, lng, status);
        }
      }
    });
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  void _onBottomNavTap(int index) {
    setState(() => _currentIndex = index);
    switch (index) {
      case 0:
        break; // already on map
      case 1:
        context.push('/history');
        break;
      case 2:
        context.push('/subscription');
        break;
      case 3:
        context.push('/profile');
        break;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Color _ambulanceColor(String status) {
    switch (status) {
      case 'on_route':
      case 'busy':
        return AppColors.onRoute;
      case 'offline':
        return AppColors.offline;
      case 'available':
      default:
        return AppColors.available;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ambulances = ref.watch(_nearbyAmbulancesProvider);
    final center = _userLocation ?? const LatLng(-12.046374, -77.042793);

    // Decodificar la ruta si existe
    final List<LatLng> routePoints = PolylineUtils.decodePolyline(widget.polyline ?? '');

    // Build marker list
    final List<Marker> markers = [];

    // User marker
    if (_userLocation != null) {
      markers.add(
        Marker(
          point: _userLocation!,
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
            ),
            child: const Icon(Icons.my_location, color: Colors.white, size: 14),
          ),
        ),
      );
    }

    // Ambulance markers
    for (final amb in ambulances) {
      if (amb.lat == 0 && amb.lng == 0) continue;
      final color = _ambulanceColor(amb.status);
      markers.add(
        Marker(
          point: LatLng(amb.lat, amb.lng),
          width: 44,
          height: 44,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 4),
              ],
            ),
            child: Icon(Icons.local_hospital, color: color, size: 22),
          ),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          // ── Mapa base ────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 14.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'pe.ambugo.mobile',
              ),
              if (routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: routePoints,
                      color: AppColors.primary,
                      strokeWidth: 5,
                    ),
                  ],
                ),
              MarkerLayer(markers: markers),
            ],
          ),

          // ── Barra superior ───────────────────────────────────────────────
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _locating
                          ? 'Buscando tu ubicación...'
                          : 'Ambulancias cercanas: ${ambulances.length}',
                      style: const TextStyle(
                        color: AppColors.textSecond,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (_locating)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ── Leyenda ──────────────────────────────────────────────────────
          Positioned(
            top: 110,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 6),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LegendItem(color: AppColors.available, label: 'Disponible'),
                  const SizedBox(height: 4),
                  _LegendItem(color: AppColors.onRoute, label: 'En ruta'),
                  const SizedBox(height: 4),
                  _LegendItem(color: AppColors.offline, label: 'Offline'),
                ],
              ),
            ),
          ),

          // ── Botón mi ubicación ───────────────────────────────────────────
          if (_userLocation != null)
            Positioned(
              bottom: 110,
              right: 20,
              child: FloatingActionButton.small(
                heroTag: 'my_location',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                onPressed: () {
                  _mapController.move(_userLocation!, 15.0);
                },
                child: const Icon(Icons.my_location),
              ),
            ),

          // ── Botón EMERGENCIA FAB ─────────────────────────────────────────
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: () => context.push('/emergency'),
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: AppColors.emergency.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: const BoxDecoration(
                        color: AppColors.emergency,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 15,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                          Text(
                            'AUXILIO',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),

      // ── Bottom nav ───────────────────────────────────────────────────────
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onBottomNavTap,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            label: 'Inicio',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Historial',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.credit_card),
            label: 'Mi Plan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

// ── Helper widget ─────────────────────────────────────────────────────────────

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecond)),
      ],
    );
  }
}

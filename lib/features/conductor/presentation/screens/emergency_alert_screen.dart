import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/conductor_datasource.dart';

class EmergencyAlertScreen extends ConsumerStatefulWidget {
  final String emergencyId;
  final double userLat;
  final double userLng;
  final String userName;
  final String bloodType;
  final String allergies;
  final String address;
  final String polyline;

  const EmergencyAlertScreen({
    super.key,
    required this.emergencyId,
    required this.userLat,
    required this.userLng,
    required this.userName,
    required this.bloodType,
    required this.allergies,
    required this.address,
    this.polyline = '',
  });

  @override
  ConsumerState<EmergencyAlertScreen> createState() =>
      _EmergencyAlertScreenState();
}

class _EmergencyAlertScreenState extends ConsumerState<EmergencyAlertScreen> {
  int _secondsLeft = 30;
  Timer? _timer;
  bool _accepting = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        timer.cancel();
        // Tiempo agotado — volver al home sin aceptar
        if (mounted) context.pop();
      }
    });
  }

  Future<void> _accept() async {
    if (_accepting) return;
    _timer?.cancel();
    setState(() => _accepting = true);

    try {
      await ref
          .read(conductorDatasourceProvider)
          .acceptEmergency(widget.emergencyId);

      if (!mounted) return;
      context.pushReplacement('/conductor/navigation', extra: {
        'emergencyId': widget.emergencyId,
        'userLat': widget.userLat,
        'userLng': widget.userLng,
        'userName': widget.userName,
        'polyline': widget.polyline,
      });
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['data']?['message'] ??
          (e.response?.data as Map?)?['message'] ??
          'No se pudo aceptar la emergencia';
      if (!mounted) return;
      setState(() => _accepting = false);
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _accepting = false);
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error al aceptar. Intenta de nuevo.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.emergency,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 40),

            // ── Header ────────────────────────────────────────────────────
            const Icon(Icons.warning_rounded, color: Colors.white, size: 80),
            const Text(
              'EMERGENCIA ENTRANTE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '🚨 CÓDIGO ROJO',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const Spacer(),

            // ── Ficha del Paciente ────────────────────────────────────────
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 20)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('DATOS DEL PACIENTE',
                      style: AppTextStyles.subtitle),
                  const Divider(),
                  Text(widget.userName, style: AppTextStyles.h1),
                  if (widget.address.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(widget.address, style: AppTextStyles.body),
                    ),
                  const SizedBox(height: 16),

                  // ── Tags médicos ──────────────────────────────────────
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.bloodType.isNotEmpty &&
                          widget.bloodType != '—')
                        _buildMedicalTag(
                            'Sangre: ${widget.bloodType}', Colors.red),
                      if (widget.allergies.isNotEmpty &&
                          widget.allergies.toLowerCase() != 'ninguna')
                        _buildMedicalTag(
                            'Alergia: ${widget.allergies}', Colors.orange),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ── Coordenadas ───────────────────────────────────────
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          color: AppColors.primary, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${widget.userLat.toStringAsFixed(5)}, ${widget.userLng.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecond,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const Spacer(),

            // ── Timer y Botones ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Barra de progreso del tiempo
                  LinearProgressIndicator(
                    value: _secondsLeft / 30.0,
                    backgroundColor: Colors.white.withAlpha(77),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Colors.white),
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Se auto-rechazará en $_secondsLeft s',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Botón aceptar
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _accepting ? null : _accept,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.available,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                            AppColors.available.withAlpha(153),
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _accepting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'ACEPTAR SERVICIO',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Botón rechazar
                  TextButton(
                    onPressed: _accepting ? null : () => context.pop(),
                    child: const Text(
                      'No puedo atender',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicalTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

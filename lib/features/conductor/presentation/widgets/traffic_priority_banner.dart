import 'package:flutter/material.dart';

/// Banner de prioridad virtual activa con animaciones premium
/// Muestra "⚡ PRIORIDAD VIRTUAL ACTIVA" con pulso y brillo
class TrafficPriorityBanner extends StatefulWidget {
  final int signalCount;

  const TrafficPriorityBanner({
    super.key,
    this.signalCount = 0,
  });

  @override
  State<TrafficPriorityBanner> createState() => _TrafficPriorityBannerState();
}

class _TrafficPriorityBannerState extends State<TrafficPriorityBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 0.97, end: 1.03).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _glowAnimation = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.red[900]!,
                  Colors.orange[800]!,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.orangeAccent,
                width: 2.0 * _glowAnimation.value,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.withOpacity(0.6 * _glowAnimation.value),
                  blurRadius: 16,
                  spreadRadius: 4,
                ),
                BoxShadow(
                  color: Colors.red.withOpacity(0.4 * _glowAnimation.value),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Encabezado con ícono y texto principal
                Row(
                  children: [
                    // Ícono de tráfico pulsante
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.traffic,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Texto principal
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '⚡ PRIORIDAD VIRTUAL ACTIVA',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.signalCount == 1
                                ? '1 semáforo en ruta'
                                : '${widget.signalCount} semáforos en ruta',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

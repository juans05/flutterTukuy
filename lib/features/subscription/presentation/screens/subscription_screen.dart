import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/ambu_snackbar.dart';

// ── Models ────────────────────────────────────────────────────────────────────

class _Plan {
  final String id;
  final String name;
  final double price;
  final List<String> benefits;

  const _Plan({
    required this.id,
    required this.name,
    required this.price,
    required this.benefits,
  });

  factory _Plan.fromJson(Map<String, dynamic> j) => _Plan(
        id: j['id'] as String,
        name: j['name'] as String,
        price: (j['price'] as num).toDouble(),
        benefits: List<String>.from(j['benefits'] as List? ?? []),
      );
}

// ── Provider ──────────────────────────────────────────────────────────────────

class _SubscriptionState {
  final List<_Plan> plans;
  final String? activePlan; // id del plan activo ('protegido'|'familia'|null)
  final bool loading;
  final bool subscribing;

  const _SubscriptionState({
    this.plans = const [],
    this.activePlan,
    this.loading = true,
    this.subscribing = false,
  });

  _SubscriptionState copyWith({
    List<_Plan>? plans,
    Object? activePlan = _sentinel,
    bool? loading,
    bool? subscribing,
  }) =>
      _SubscriptionState(
        plans: plans ?? this.plans,
        activePlan:
            activePlan == _sentinel ? this.activePlan : activePlan as String?,
        loading: loading ?? this.loading,
        subscribing: subscribing ?? this.subscribing,
      );

  static const _sentinel = Object();
}

class _SubscriptionNotifier extends StateNotifier<_SubscriptionState> {
  final Dio _dio;

  _SubscriptionNotifier(this._dio) : super(const _SubscriptionState()) {
    _load();
  }

  Future<void> _load() async {
    state = state.copyWith(loading: true);
    try {
      final results = await Future.wait([
        _dio.get('/subscriptions/plans'),
        _dio.get('/subscriptions/me'),
      ]);

      // Plans
      final rawPlans = results[0].data;
      final List<dynamic> planList = (rawPlans is Map &&
              rawPlans.containsKey('data'))
          ? (rawPlans['data'] as List? ?? [])
          : (rawPlans is List ? rawPlans : []);
      final plans = planList
          .map((p) => _Plan.fromJson(p as Map<String, dynamic>))
          .toList();

      // Active subscription (null = free)
      final rawSub = results[1].data;
      final subData = (rawSub is Map && rawSub.containsKey('data'))
          ? rawSub['data']
          : rawSub;
      final String? activePlan =
          (subData is Map) ? subData['plan'] as String? : null;

      state = state.copyWith(
          plans: plans, activePlan: activePlan, loading: false);
    } catch (_) {
      // /subscriptions/me puede devolver 404 si no hay suscripción
      // En ese caso, al menos cargamos los planes
      try {
        final rawPlans = await _dio.get('/subscriptions/plans');
        final List<dynamic> planList =
            (rawPlans.data is Map && rawPlans.data.containsKey('data'))
                ? (rawPlans.data['data'] as List? ?? [])
                : (rawPlans.data is List ? rawPlans.data as List : []);
        final plans = planList
            .map((p) => _Plan.fromJson(p as Map<String, dynamic>))
            .toList();
        state = state.copyWith(
            plans: plans, activePlan: null, loading: false);
      } catch (_) {
        state = state.copyWith(loading: false);
      }
    }
  }

  Future<String?> subscribe(String planId) async {
    state = state.copyWith(subscribing: true);
    try {
      await _dio.post('/subscriptions', data: {'plan': planId});
      state = state.copyWith(subscribing: false, activePlan: planId);
      return null; // éxito
    } on DioException catch (e) {
      state = state.copyWith(subscribing: false);
      return (e.response?.data as Map?)?['data']?['message'] ??
          (e.response?.data as Map?)?['message'] ??
          'No se pudo procesar la suscripción';
    } catch (_) {
      state = state.copyWith(subscribing: false);
      return 'Error inesperado. Intenta de nuevo.';
    }
  }

  Future<String?> cancel() async {
    state = state.copyWith(subscribing: true);
    try {
      await _dio.delete('/subscriptions/me');
      state = state.copyWith(subscribing: false, activePlan: null);
      return null;
    } on DioException catch (e) {
      state = state.copyWith(subscribing: false);
      return (e.response?.data as Map?)?['data']?['message'] ??
          (e.response?.data as Map?)?['message'] ??
          'No se pudo cancelar la suscripción';
    } catch (_) {
      state = state.copyWith(subscribing: false);
      return 'Error inesperado.';
    }
  }
}

final _subscriptionProvider =
    StateNotifierProvider.autoDispose<_SubscriptionNotifier, _SubscriptionState>(
  (ref) => _SubscriptionNotifier(ref.read(dioProvider)),
);

// ── Screen ────────────────────────────────────────────────────────────────────

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(_subscriptionProvider);
    final notifier = ref.read(_subscriptionProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.miPlan),
      ),
      body: state.loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(_subscriptionProvider);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Elige tu plan de protección',
                      style: AppTextStyles.h1,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ahorra en cada emergencia y accede a beneficios exclusivos.',
                      style: AppTextStyles.subtitle,
                    ),
                    const SizedBox(height: 24),

                    // Plan gratuito (siempre visible)
                    _PlanCard(
                      planName: AppStrings.planGratis,
                      price: 'Gratis',
                      priceSubtitle: AppStrings.precioPorServicio,
                      features: const [
                        'Acceso básico al servicio',
                        'Precio estándar por servicio',
                      ],
                      isHighlighted: false,
                      isCurrent: state.activePlan == null,
                      isSubscribing: false,
                      onSubscribe: null,
                    ),
                    const SizedBox(height: 16),

                    // Planes desde el backend
                    ...state.plans.asMap().entries.map((entry) {
                      final plan = entry.value;
                      final isPopular = plan.id == 'protegido';
                      final isCurrent = state.activePlan == plan.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _PlanCard(
                          planName: plan.name,
                          price: 'S/ ${plan.price.toStringAsFixed(2)}/mes',
                          priceSubtitle: isPopular
                              ? 'Pagas S/ 120 por servicio (-20%)'
                              : 'Para toda la familia',
                          features: plan.benefits,
                          isHighlighted: isPopular,
                          badgeText: isPopular ? 'MÁS POPULAR' : null,
                          isCurrent: isCurrent,
                          isSubscribing: state.subscribing,
                          onSubscribe: isCurrent
                              ? () async {
                                  final confirm =
                                      await _showCancelDialog(context);
                                  if (!confirm) return;
                                  final error = await notifier.cancel();
                                  if (context.mounted) {
                                    if (error != null) {
                                      AmbuSnackbar.showError(context, error);
                                    } else {
                                      AmbuSnackbar.showSuccess(
                                          context, 'Suscripción cancelada');
                                    }
                                  }
                                }
                              : state.activePlan != null
                                  ? null // ya tiene otro plan activo
                                  : () async {
                                      final error =
                                          await notifier.subscribe(plan.id);
                                      if (context.mounted) {
                                        if (error != null) {
                                          AmbuSnackbar.showError(
                                              context, error);
                                        } else {
                                          AmbuSnackbar.showSuccess(
                                            context,
                                            '¡Bienvenido a ${plan.name}!',
                                          );
                                        }
                                      }
                                    },
                          cancelLabel: isCurrent ? 'CANCELAR PLAN' : null,
                        ),
                      );
                    }),

                    // Disclaimer legal
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              color: AppColors.primary, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.disclaimerSuscripcion,
                              style: AppTextStyles.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }

  Future<bool> _showCancelDialog(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('¿Cancelar suscripción?'),
            content: const Text(
                'Perderás los beneficios al final del período actual.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('No, mantener'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Sí, cancelar',
                    style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ) ??
        false;
  }
}

// ── Plan Card ─────────────────────────────────────────────────────────────────

class _PlanCard extends StatelessWidget {
  final String planName;
  final String price;
  final String priceSubtitle;
  final List<String> features;
  final bool isHighlighted;
  final String? badgeText;
  final VoidCallback? onSubscribe;
  final bool isCurrent;
  final bool isSubscribing;
  final String? cancelLabel;

  const _PlanCard({
    required this.planName,
    required this.price,
    required this.priceSubtitle,
    required this.features,
    required this.isHighlighted,
    this.badgeText,
    required this.onSubscribe,
    required this.isCurrent,
    required this.isSubscribing,
    this.cancelLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted ? AppColors.primary : const Color(0xFFEEEEEE),
          width: isHighlighted ? 2 : 1,
        ),
        boxShadow: isHighlighted
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isHighlighted
                  ? AppColors.primary.withValues(alpha: 0.05)
                  : Colors.transparent,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(planName, style: AppTextStyles.h2),
                    const Spacer(),
                    if (badgeText != null)
                      _Badge(text: badgeText!, color: AppColors.primary),
                    if (isCurrent)
                      _Badge(text: 'ACTUAL', color: AppColors.success),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  price,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color:
                        isHighlighted ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
                Text(priceSubtitle, style: AppTextStyles.caption),
              ],
            ),
          ),

          // Features + button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              children: [
                ...features.map(
                  (f) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: 10),
                        Expanded(child: Text(f, style: AppTextStyles.body)),
                      ],
                    ),
                  ),
                ),
                if (onSubscribe != null || cancelLabel != null) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubscribing ? null : onSubscribe,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isCurrent
                            ? Colors.red.shade400
                            : isHighlighted
                                ? AppColors.primary
                                : AppColors.textSecond,
                        minimumSize: const Size(double.infinity, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: isSubscribing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              cancelLabel ?? AppStrings.btnSuscribirse,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/data/models/user_model.dart';
import '../../features/map/presentation/screens/map_screen.dart';
import '../../features/emergency/presentation/screens/emergency_screen.dart';
import '../../features/emergency/presentation/screens/emergency_searching_screen.dart';
import '../../features/conductor/presentation/screens/conductor_home_screen.dart';
import '../../features/conductor/presentation/screens/emergency_alert_screen.dart';
import '../../features/conductor/presentation/screens/conductor_navigation_screen.dart';
import '../../features/history/presentation/screens/history_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/subscription/presentation/screens/subscription_screen.dart';
import '../../features/ai_chat/presentation/screens/ai_chat_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final status = authState.status;
      final role = authState.user?.role;
      final loggingIn = state.matchedLocation == '/login';
      final registering = state.matchedLocation == '/register';
      final isSplash = state.matchedLocation == '/';

      if (status == AuthStatus.initial || status == AuthStatus.loading) return null;

      if (status == AuthStatus.unauthenticated) {
        if (loggingIn || registering) return null;
        return '/login';
      }

      if (status == AuthStatus.authenticated) {
        if (loggingIn || isSplash) {
          return role == UserRole.conductor ? '/conductor/home' : '/map';
        }
      }

      return null;
    },
    routes: [
      // ── Auth ───────────────────────────────────────────────────────────────
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // ── User main screens ─────────────────────────────────────────────────
      GoRoute(
        path: '/map',
        builder: (context, state) {
          // extra puede traer { emergencyId, polyline, ... }
          final data = state.extra as Map<String, dynamic>?;
          final emergencyId = data?['emergencyId'] as String?;
          final polyline = data?['polyline'] as String?;
          return MapScreen(emergencyId: emergencyId, polyline: polyline);
        },
      ),
      GoRoute(
        path: '/emergency',
        builder: (context, state) => const EmergencyScreen(),
      ),
      GoRoute(
        path: '/emergency/searching',
        builder: (context, state) {
          final id = state.uri.queryParameters['id'] ?? 'unknown';
          return EmergencySearchingScreen(emergencyId: id);
        },
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/subscription',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/ai-chat',
        builder: (context, state) {
          final emergencyId = state.uri.queryParameters['emergencyId'];
          return AiChatScreen(emergencyId: emergencyId);
        },
      ),

      // ── Conductor ─────────────────────────────────────────────────────────
      GoRoute(
        path: '/conductor/home',
        builder: (context, state) => const ConductorHomeScreen(),
      ),
      GoRoute(
        path: '/conductor/alert',
        builder: (context, state) {
          // extra: Map<String, dynamic> con los datos del evento new_emergency
          final data = (state.extra as Map<String, dynamic>?) ?? {};
          return EmergencyAlertScreen(
            emergencyId: data['emergencyId'] as String? ?? '',
            userLat: (data['userLat'] as num?)?.toDouble() ?? -12.046374,
            userLng: (data['userLng'] as num?)?.toDouble() ?? -77.042793,
            userName: data['userName'] as String? ?? 'Paciente',
            bloodType: data['bloodType'] as String? ?? '—',
            allergies: data['allergies'] as String? ?? 'Ninguna',
            address: data['address'] as String? ?? '',
            polyline: data['polyline'] as String? ?? '',
          );
        },
      ),
      GoRoute(
        path: '/conductor/navigation',
        builder: (context, state) {
          // extra: Map<String, dynamic> con emergencyId, userLat, userLng, userName, polyline
          final data = (state.extra as Map<String, dynamic>?) ?? {};
          return ConductorNavigationScreen(
            emergencyId: data['emergencyId'] as String? ?? '',
            userLat: (data['userLat'] as num?)?.toDouble() ?? -12.046374,
            userLng: (data['userLng'] as num?)?.toDouble() ?? -77.042793,
            userName: data['userName'] as String? ?? 'Paciente',
            polyline: data['polyline'] as String? ?? '',
          );
        },
      ),
    ],
  );
});

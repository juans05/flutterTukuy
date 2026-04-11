import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/di/injection.dart';
import 'core/services/foreground_task_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Permisos Críticos ──────────────────────────────────────────────────────
  await _requestPermissions();

  ForegroundTaskService.init();

  await setupDependencies();

  // En ambiente real, inicializar Firebase aquí:
  // await Firebase.initializeApp();

  runApp(
    const ProviderScope(
      child: AmbuGoApp(),
    ),
  );
}

Future<void> _requestPermissions() async {
  // Ubicación básica
  await Permission.location.request();
  // Notificaciones (Importante para Android 13+ y Foreground Service)
  await Permission.notification.request();
  // Ubicación en segundo plano (Para que funcione con pantalla apagada)
  await Permission.locationAlways.request();
}


class AmbuGoApp extends ConsumerWidget {
  const AmbuGoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'AmbuGo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}

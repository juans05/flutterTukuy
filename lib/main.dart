import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/di/injection.dart';
import 'core/services/foreground_task_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

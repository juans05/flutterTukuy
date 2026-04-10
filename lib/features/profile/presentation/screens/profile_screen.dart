import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/ambu_button.dart';
import '../../../../core/widgets/ambu_loading.dart';
import '../../../../core/widgets/ambu_snackbar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/data/models/user_model.dart';
import '../providers/profile_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bloodTypeController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _chronicController = TextEditingController();

  bool _initialized = false;

  void _initControllers(UserModel user) {
    if (_initialized) return;
    _initialized = true;
    _nameController.text = user.name;
    _phoneController.text = user.phone ?? '';
    _bloodTypeController.text = user.bloodType ?? '';
    _allergiesController.text = user.allergies ?? '';
    _chronicController.text = user.chronicConditions ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bloodTypeController.dispose();
    _allergiesController.dispose();
    _chronicController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final notifier = ref.read(profileProvider.notifier);

    await notifier.updateProfile(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
    );

    await notifier.updateMedical(
      bloodType: _bloodTypeController.text.trim(),
      allergies: _allergiesController.text.trim(),
      chronicConditions: _chronicController.text.trim(),
    );

    if (mounted) {
      final profileState = ref.read(profileProvider);
      if (profileState.hasError) {
        AmbuSnackbar.showError(
          context,
          profileState.error.toString().replaceAll('Exception: ', ''),
        );
      } else {
        AmbuSnackbar.showSuccess(context, AppStrings.datosActualizados);
      }
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Estás seguro de que quieres cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Cerrar sesión',
              style: TextStyle(color: AppColors.emergency),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.miPerfil),
      ),
      body: profileAsync.when(
        loading: () => const AmbuLoading(message: 'Cargando perfil...'),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.emergency),
              const SizedBox(height: 12),
              Text(e.toString(), style: AppTextStyles.body, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(profileProvider.notifier).refresh(),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
        data: (user) {
          if (user == null) {
            return const Center(child: Text('No se pudo cargar el perfil'));
          }
          _initControllers(user);
          return _ProfileBody(
            user: user,
            nameController: _nameController,
            phoneController: _phoneController,
            bloodTypeController: _bloodTypeController,
            allergiesController: _allergiesController,
            chronicController: _chronicController,
            onSave: _save,
            onLogout: _logout,
          );
        },
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  final UserModel user;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController bloodTypeController;
  final TextEditingController allergiesController;
  final TextEditingController chronicController;
  final VoidCallback onSave;
  final VoidCallback onLogout;

  const _ProfileBody({
    required this.user,
    required this.nameController,
    required this.phoneController,
    required this.bloodTypeController,
    required this.allergiesController,
    required this.chronicController,
    required this.onSave,
    required this.onLogout,
  });

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'A';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    final isSaving = profileAsync.isLoading;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: AppColors.primary,
              backgroundImage: user.avatarUrl != null
                  ? NetworkImage(user.avatarUrl!)
                  : null,
              child: user.avatarUrl == null
                  ? Text(
                      _initials(user.name),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 8),
          Center(
            child: Text(
              user.email,
              style: AppTextStyles.caption,
            ),
          ),

          const SizedBox(height: 32),

          // Datos personales
          const Text('Datos personales', style: AppTextStyles.h2),
          const SizedBox(height: 16),

          TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: AppStrings.nombre,
              prefixIcon: Icon(Icons.person_outline),
            ),
            enabled: !isSaving,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phoneController,
            decoration: const InputDecoration(
              labelText: AppStrings.telefono,
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            keyboardType: TextInputType.phone,
            enabled: !isSaving,
          ),

          const SizedBox(height: 32),

          // Ficha médica
          const Text(AppStrings.fichaMedica, style: AppTextStyles.h2),
          const SizedBox(height: 4),
          const Text(
            'Esta información ayuda a los paramédicos en caso de emergencia.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),

          TextField(
            controller: bloodTypeController,
            decoration: const InputDecoration(
              labelText: AppStrings.tipoSangre,
              hintText: 'Ej: O+, A-, B+',
              prefixIcon: Icon(Icons.water_drop_outlined),
            ),
            enabled: !isSaving,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: allergiesController,
            decoration: const InputDecoration(
              labelText: AppStrings.alergias,
              hintText: 'Ej: Penicilina, látex',
              prefixIcon: Icon(Icons.warning_amber_outlined),
            ),
            enabled: !isSaving,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: chronicController,
            decoration: const InputDecoration(
              labelText: AppStrings.condicionesCronicas,
              hintText: 'Ej: Diabetes, hipertensión',
              prefixIcon: Icon(Icons.medical_information_outlined),
            ),
            enabled: !isSaving,
            maxLines: 2,
          ),

          const SizedBox(height: 32),

          // Guardar
          AmbuButton(
            text: AppStrings.btnGuardar,
            isLoading: isSaving,
            onPressed: onSave,
          ),

          const SizedBox(height: 12),

          // Cerrar sesión
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: isSaving ? null : onLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.emergency,
                side: const BorderSide(color: AppColors.emergency),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                AppStrings.btnCerrarSesion,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

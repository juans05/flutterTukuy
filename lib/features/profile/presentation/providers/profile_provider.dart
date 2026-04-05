import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/data/models/user_model.dart';

// ── State ────────────────────────────────────────────────────────────────────

class ProfileState {
  final UserModel? user;
  final bool isLoading;
  final String? errorMessage;
  final bool isSaved;

  const ProfileState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.isSaved = false,
  });

  ProfileState copyWith({
    UserModel? user,
    bool? isLoading,
    String? errorMessage,
    bool? isSaved,
  }) {
    return ProfileState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isSaved: isSaved ?? this.isSaved,
    );
  }
}

// ── Notifier ─────────────────────────────────────────────────────────────────

final profileProvider =
    AsyncNotifierProvider<ProfileNotifier, UserModel?>(ProfileNotifier.new);

class ProfileNotifier extends AsyncNotifier<UserModel?> {
  late Dio _dio;

  @override
  Future<UserModel?> build() async {
    _dio = ref.read(dioProvider);
    return _fetchMe();
  }

  Future<UserModel?> _fetchMe() async {
    try {
      final response = await _dio.get('/users/me');
      final raw = response.data;
      final Map<String, dynamic> json;
      if (raw is Map &&
          raw.containsKey('data') &&
          raw.containsKey('statusCode')) {
        json = raw['data'] as Map<String, dynamic>;
      } else {
        json = raw as Map<String, dynamic>;
      }
      return UserModel.fromJson(json);
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ?? 'Error al cargar el perfil',
      );
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetchMe);
  }

  /// Updates basic profile info (name, phone).
  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    state = const AsyncLoading();
    try {
      final response = await _dio.put('/users/me', data: {
        'name': name,
        'phone': phone,
      });
      final raw = response.data;
      final Map<String, dynamic> json;
      if (raw is Map &&
          raw.containsKey('data') &&
          raw.containsKey('statusCode')) {
        json = raw['data'] as Map<String, dynamic>;
      } else {
        json = raw as Map<String, dynamic>;
      }
      state = AsyncData(UserModel.fromJson(json));
    } on DioException catch (e) {
      state = AsyncError(
        Exception(e.response?.data?['message'] ?? 'Error al actualizar'),
        StackTrace.current,
      );
    }
  }

  /// Updates medical record (blood type, allergies).
  Future<void> updateMedical({
    required String bloodType,
    required String allergies,
    required String chronicConditions,
  }) async {
    state = const AsyncLoading();
    try {
      await _dio.put('/users/me/medical', data: {
        'bloodType': bloodType,
        'allergies': allergies,
        'chronicConditions': chronicConditions,
      });
      // Re-fetch to get updated data
      state = await AsyncValue.guard(_fetchMe);
    } on DioException catch (e) {
      state = AsyncError(
        Exception(e.response?.data?['message'] ?? 'Error al actualizar ficha médica'),
        StackTrace.current,
      );
    }
  }
}

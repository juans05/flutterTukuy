import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/constants/api_constants.dart';
import '../models/user_model.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return AuthRemoteDataSource(ref.read(dioProvider));
});

class AuthRemoteDataSource {
  final Dio _dio;

  AuthRemoteDataSource(this._dio);

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await _dio.post(
        ApiConstants.loginUrl,
        data: {
          'email': email,
          'password': password,
        },
      );
      // TransformInterceptor envuelve en { data: {...}, statusCode, timestamp }
      return (response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['data']?['message']
          ?? (e.response?.data as Map?)?['message']
          ?? 'Error al iniciar sesión';
      throw Exception(msg);
    }
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> userData) async {
    try {
      final response = await _dio.post(
        ApiConstants.registerUrl,
        data: userData,
      );
      // TransformInterceptor envuelve en { data: {...}, statusCode, timestamp }
      return (response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['data']?['message']
          ?? (e.response?.data as Map?)?['message']
          ?? 'Error al registrarse';
      throw Exception(msg);
    }
  }

  Future<UserModel> getMe() async {
    try {
      final response = await _dio.get(ApiConstants.meUrl);
      // TransformInterceptor envuelve en { data: {...}, statusCode, timestamp }
      return UserModel.fromJson(
        (response.data['data'] as Map<String, dynamic>),
      );
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['data']?['message']
          ?? (e.response?.data as Map?)?['message']
          ?? 'Error al obtener datos del usuario';
      throw Exception(msg);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post(ApiConstants.logoutUrl);
    } on DioException catch (e) {
      debugPrint('[AUTH] Error al cerrar sesión en el servidor: $e');
      // Silenciosamente fallar en remoto para permitir el cierre de sesión local
    }
  }
}

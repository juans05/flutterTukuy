import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/user_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.read(authRemoteDataSourceProvider),
    const FlutterSecureStorage(),
  );
});

class AuthRepository {
  final AuthRemoteDataSource _remoteDataSource;
  final FlutterSecureStorage _storage;

  AuthRepository(this._remoteDataSource, this._storage);

  Future<UserModel> login(String email, String password) async {
    final response = await _remoteDataSource.login(email, password);
    final String token = response['accessToken'];
    final Map<String, dynamic> userJson = response['user'];

    if (token != 'undefined' && token.isNotEmpty) {
      await _storage.write(key: 'jwt_token', value: token);
    }
    return UserModel.fromJson(userJson);
  }

  Future<UserModel> register(Map<String, dynamic> userData) async {
    final response = await _remoteDataSource.register(userData);
    final String token = response['accessToken'];
    final Map<String, dynamic> userJson = response['user'];

    if (token != 'undefined' && token.isNotEmpty) {
      await _storage.write(key: 'jwt_token', value: token);
    }
    return UserModel.fromJson(userJson);
  }

  Future<UserModel?> checkCurrentUser() async {
    final token = await _storage.read(key: 'jwt_token');
    if (token == null) return null;
    try {
      return await _remoteDataSource.getMe();
    } catch (e) {
      await _storage.delete(key: 'jwt_token');
      return null;
    }
  }

  Future<void> logout() async {
    await _remoteDataSource.logout();
    await _storage.delete(key: 'jwt_token');
  }
}

import '../entities/user_entity.dart';
import '../../data/models/token_model.dart';

abstract class AuthRepositoryInterface {
  Future<(UserEntity, TokenModel)> login(String email, String password);

  Future<(UserEntity, TokenModel)> register(
    String name,
    String email,
    String password,
    String phone,
  );

  Future<void> logout();

  Future<TokenModel> refreshToken(String refreshToken);
}

import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';
import '../../data/models/token_model.dart';

class LoginUseCase {
  final AuthRepositoryInterface repository;

  LoginUseCase(this.repository);

  Future<(UserEntity, TokenModel)> call(String email, String password) =>
      repository.login(email, password);
}

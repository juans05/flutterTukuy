import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';
import '../../data/models/token_model.dart';

class RegisterUseCase {
  final AuthRepositoryInterface repository;

  RegisterUseCase(this.repository);

  Future<(UserEntity, TokenModel)> call(
    String name,
    String email,
    String password,
    String phone,
  ) =>
      repository.register(name, email, password, phone);
}

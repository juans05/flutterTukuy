import '../repositories/auth_repository.dart';

class LogoutUseCase {
  final AuthRepositoryInterface repository;

  LogoutUseCase(this.repository);

  Future<void> call() => repository.logout();
}

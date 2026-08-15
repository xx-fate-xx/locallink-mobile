import '../repositories/auth_repository.dart';

class RevokeSessionUseCase {
  final AuthRepository repository;
  const RevokeSessionUseCase(this.repository);
  Future<void> call(int id) => repository.revokeSession(id);
}

import '../entities/session.dart';
import '../repositories/auth_repository.dart';

class GetSessionsUseCase {
  final AuthRepository repository;
  const GetSessionsUseCase(this.repository);
  Future<List<Session>> call() => repository.getSessions();
}

import '../repositories/auth_repository.dart';

class GetLinkedProvidersUseCase {
  final AuthRepository repository;
  const GetLinkedProvidersUseCase(this.repository);
  Future<List<Map<String, dynamic>>> call() => repository.getLinkedProviders();
}

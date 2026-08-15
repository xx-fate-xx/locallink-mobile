import '../repositories/auth_repository.dart';

class LinkProviderUseCase {
  final AuthRepository repository;
  const LinkProviderUseCase(this.repository);
  Future<void> call(String provider) => repository.linkProvider(provider);
}

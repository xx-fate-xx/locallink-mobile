import '../repositories/auth_repository.dart';

class UnlinkProviderUseCase {
  final AuthRepository repository;
  const UnlinkProviderUseCase(this.repository);
  Future<void> call(String provider) => repository.unlinkProvider(provider);
}

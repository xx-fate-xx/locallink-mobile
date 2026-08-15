import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class SuggestJobSkillsParams {
  final String title;
  final String shortDescription;
  final String detailedDescription;

  const SuggestJobSkillsParams({
    required this.title,
    required this.shortDescription,
    required this.detailedDescription,
  });
}

class SuggestJobSkillsUseCase
    extends UseCase<List<String>, SuggestJobSkillsParams> {
  final JobsRepository repository;

  SuggestJobSkillsUseCase(this.repository);

  @override
  Future<Either<Failure, List<String>>> call(SuggestJobSkillsParams params) {
    return repository.suggestSkills(
      title: params.title,
      shortDescription: params.shortDescription,
      detailedDescription: params.detailedDescription,
    );
  }
}

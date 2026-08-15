import 'package:dartz/dartz.dart';
import '../errors/failures.dart';

/// Базовый абстрактный класс для всех UseCases
/// 
/// Type - тип возвращаемых данных
/// Params - тип параметров (используй NoParams если параметры не нужны)
abstract class UseCase<Type, Params> {
  /// Метод который должен быть реализован в каждом UseCase
  Future<Either<Failure, Type>> call(Params params);
}

/// Класс для UseCases без параметров
class NoParams {
  const NoParams();
}

/// Класс для UseCases с ID параметром
class IdParams {
  final int id;

  const IdParams(this.id);
}

/// Класс для пагинации
class PaginationParams {
  final int page;
  final int limit;

  const PaginationParams({
    this.page = 1,
    this.limit = 20,
  });
}

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../services/ai_image_analysis_service.dart';

abstract class AiGeneratorState {
  const AiGeneratorState();
}

class AiGeneratorInitial extends AiGeneratorState {
  const AiGeneratorInitial();
}

class AiGeneratorLoading extends AiGeneratorState {
  const AiGeneratorLoading();
}

class AiGeneratorSuccess extends AiGeneratorState {
  final AiAnalysisResult result;

  const AiGeneratorSuccess({required this.result});
}

class AiGeneratorFailure extends AiGeneratorState {
  final String errorMessage;

  const AiGeneratorFailure({required this.errorMessage});
}

class AiGeneratorCubit extends Cubit<AiGeneratorState> {
  final AiImageAnalysisService _aiService;

  AiGeneratorCubit(this._aiService) : super(const AiGeneratorInitial());

  Future<void> regenerate({
    required List<XFile> images,
    required String context,
    required String userPrompt,
    required Map<String, dynamic> previousContext,
    String? locale,
    String? postingType,
  }) async {
    emit(const AiGeneratorLoading());

    try {
      final result = await _aiService.analyze(
        images,
        context,
        locale: locale,
        postingType: postingType,
        caption: userPrompt,
        userFields: previousContext,
      );

      if (result != null) {
        emit(AiGeneratorSuccess(result: result));
      } else {
        emit(const AiGeneratorFailure(
          errorMessage: 'Не удалось сгенерировать описание. Попробуйте еще раз.',
        ));
      }
    } catch (e) {
      emit(AiGeneratorFailure(errorMessage: 'Ошибка при связи с сервером AI: $e'));
    }
  }

  void reset() {
    emit(const AiGeneratorInitial());
  }
}

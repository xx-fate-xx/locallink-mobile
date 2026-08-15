import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/di/injection.dart';
import '../../app/theme/app_colors.dart';
import '../bloc/ai_generator_cubit.dart';
import '../services/ai_image_analysis_service.dart';
import '../utils/adaptive_fonts.dart';

class AiRegenerationWidget extends StatefulWidget {
  final List<XFile> images;
  final String context;
  final String? locale;
  final String? postingType;
  final Map<String, dynamic> Function() getPreviousContext;
  final void Function(AiAnalysisResult result) onRegenerated;

  const AiRegenerationWidget({
    super.key,
    required this.images,
    required this.context,
    this.locale,
    this.postingType,
    required this.getPreviousContext,
    required this.onRegenerated,
  });

  @override
  State<AiRegenerationWidget> createState() => _AiRegenerationWidgetState();
}

class _AiRegenerationWidgetState extends State<AiRegenerationWidget>
    with SingleTickerProviderStateMixin {
  late final AiGeneratorCubit _cubit;
  final TextEditingController _promptController = TextEditingController();
  bool _isExpanded = false;
  bool _hasGenerated = false;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<AiGeneratorCubit>();
    _isExpanded = widget.images.isEmpty;
  }

  @override
  void didUpdateWidget(covariant AiRegenerationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.images.isEmpty) {
      _isExpanded = true;
    } else if (widget.images.isNotEmpty && oldWidget.images.isEmpty) {
      _isExpanded = false;
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    _cubit.close();
    super.dispose();
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'toast_no_images': 'Please upload at least one image first',
      'toast_success': 'Text generated successfully!',
      'button_regenerate': 'Improve with AI',
      'button_generate_ai': 'Generate text with AI',
      'input_label': 'Refinement Prompt (Optional)',
      'input_label_no_photos': 'Describe what to generate',
      'input_hint': 'e.g., "make it more descriptive", "add pricing details"',
      'input_hint_no_photos': 'e.g., "courier delivery", "repairing a sink"',
      'toast_enter_prompt': 'Please describe what needs to be generated',
      'btn_cancel': 'Cancel',
      'btn_generate': 'Generate',
      'btn_edit': 'Edit',
      'btn_regenerate': 'Regenerate',
    },
    'ru': {
      'toast_no_images':
          'Пожалуйста, сначала загрузите хотя бы одну фотографию',
      'toast_success': 'Текст успешно сгенерирован!',
      'button_regenerate': 'Улучшить с помощью ИИ',
      'button_generate_ai': 'Сгенерировать текст ИИ',
      'input_label': 'Пожелания к тексту (необязательно)',
      'input_label_no_photos': 'Опишите, что нужно сгенерировать',
      'input_hint': 'Например: "сделай описание более подробным", "укажи цену"',
      'input_hint_no_photos': 'Например: "курьерская доставка", "ремонт раковины"',
      'toast_enter_prompt': 'Пожалуйста, опишите, что нужно сгенерировать',
      'btn_cancel': 'Отмена',
      'btn_generate': 'Сгенерировать',
      'btn_edit': 'Редактировать',
      'btn_regenerate': 'Перегенерировать',
    },
    'uz': {
      'toast_no_images': 'Iltimos, avval kamida bitta rasm yuklang',
      'toast_success': 'Matn muvaffaqiyatli yaratildi!',
      'button_regenerate': 'AI yordamida yaxshilash',
      'button_generate_ai': 'AI yordamida matn yaratish',
      'input_label': 'Matn uchun takliflar (ixtiyoriy)',
      'input_label_no_photos': 'Nima yaratish kerakligini tasvirlang',
      'input_hint': 'Masalan: "batafsilroq yozing", "narxini ko\'rsating"',
      'input_hint_no_photos': 'Masalan: "kuryerlik xizmati", "kranni ta\'mirlash"',
      'toast_enter_prompt': 'Iltimos, nima yaratish kerakligini yozing',
      'btn_cancel': 'Bekor qilish',
      'btn_generate': 'Yaratish',
      'btn_edit': 'Tahrirlash',
      'btn_regenerate': 'Qayta yaratish',
    },
  };

  String _t(String key) {
    final locale =
        widget.locale ??
        Localizations.maybeLocaleOf(context)?.languageCode ??
        'ru';
    final supportedLocales = ['ru', 'uz', 'en'];
    final finalLocale = supportedLocales.contains(locale) ? locale : 'ru';
    return _localizedValues[finalLocale]?[key] ?? key;
  }

  void _submitRegeneration() {
    final prompt = _promptController.text.trim();
    if (widget.images.isEmpty && prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('toast_enter_prompt')),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _cubit.regenerate(
      images: widget.images,
      context: widget.context,
      userPrompt: prompt,
      previousContext: widget.getPreviousContext(),
      locale: widget.locale,
      postingType: widget.postingType,
    );
  }

  Widget _buildInitialGenerateButton(bool isLoading) {
    return InkWell(
      onTap: isLoading ? null : () => setState(() => _isExpanded = true),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              )
            else
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [AppColors.primary, Color(0xFF5D8EC1)],
                ).createShader(bounds),
                child: const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            const SizedBox(width: 8),
            Text(
              widget.images.isEmpty
                  ? _t('button_generate_ai')
                  : _t('button_regenerate'),
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isLoading ? AppColors.grey400 : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostGenerationRow(bool isLoading) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
      child: Row(
        children: [
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [AppColors.primary, Color(0xFF5D8EC1)],
            ).createShader(bounds),
            child: const Icon(
              Icons.auto_awesome,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'AI',
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: isLoading
                ? null
                : () => setState(() => _isExpanded = true),
            icon: const Icon(Icons.edit_outlined, size: 15),
            label: Text(_t('btn_edit')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: isLoading
                ? null
                : () {
                    _promptController.clear();
                    _submitRegeneration();
                  },
            icon: isLoading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.refresh_rounded, size: 15),
            label: Text(_t('btn_regenerate')),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AiGeneratorCubit, AiGeneratorState>(
      bloc: _cubit,
      listener: (context, state) {
        if (state is AiGeneratorSuccess) {
          widget.onRegenerated(state.result);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_t('toast_success'))),
                ],
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
          setState(() {
            _isExpanded = widget.images.isEmpty;
            _hasGenerated = true;
          });
        } else if (state is AiGeneratorFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state is AiGeneratorLoading;
        final isExpanded = _isExpanded || widget.images.isEmpty;

        return AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE8F0F8), Color(0xFFF1F5FA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF3473B1).withValues(alpha: 0.18),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3473B1).withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isExpanded)
                    _hasGenerated
                        ? _buildPostGenerationRow(isLoading)
                        : _buildInitialGenerateButton(isLoading)
                  else ...[
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.images.isEmpty
                              ? _t('input_label_no_photos')
                              : _t('input_label'),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimaryLight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _promptController,
                      maxLines: 2,
                      enabled: !isLoading,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 14,
                        color: AppColors.textPrimaryLight,
                      ),
                      decoration: InputDecoration(
                        hintText: widget.images.isEmpty
                            ? _t('input_hint_no_photos')
                            : _t('input_hint'),
                        hintStyle: AdaptiveFonts.soraLike(
                          fontSize: 12,
                          color: AppColors.grey500,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFD3E0EA),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFD3E0EA),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (widget.images.isNotEmpty) ...[
                          TextButton(
                            onPressed: isLoading
                                ? null
                                : () {
                                    setState(() {
                                      _isExpanded = false;
                                      _promptController.clear();
                                    });
                                  },
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.grey600,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            child: Text(
                              _t('btn_cancel'),
                              style: AdaptiveFonts.soraLike(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        ElevatedButton(
                          onPressed: isLoading ? null : _submitRegeneration,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  _t('btn_generate'),
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

}

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/dio_client.dart';

class AiAnalysisResult {
  final String title;
  final String description;
  final double? price;
  final int? availableQuantity;
  final String? unit;
  final String? currency;

  // Services
  final String? priceType;
  final List<Map<String, dynamic>>? schedule;

  // Jobs
  final String? paymentType;
  final String? jobType;
  final int? workersNeeded;
  final List<String>? skills;

  // Events
  final bool? eventPaidParticipation;
  final int? eventPeopleLimit;
  final double? eventRadiusKm;

  const AiAnalysisResult({
    required this.title,
    required this.description,
    this.price,
    this.availableQuantity,
    this.unit,
    this.currency,
    this.priceType,
    this.schedule,
    this.paymentType,
    this.jobType,
    this.workersNeeded,
    this.skills,
    this.eventPaidParticipation,
    this.eventPeopleLimit,
    this.eventRadiusKm,
  });
}


abstract class AiImageAnalysisService {
  Future<AiAnalysisResult?> analyze(
    List<XFile> images,
    String context, {
    String? locale,
    String? postingType,
    String? caption,
    Map<String, dynamic>? userFields,
  });
}

class BackendAiImageAnalysisService implements AiImageAnalysisService {
  final DioClient _dioClient;
  static const int _multipartUploadSafeBytes = 1900 * 1024;
  static const int _maxBase64FallbackImages = 2;

  BackendAiImageAnalysisService(this._dioClient);

  bool _isLatin1Encodable(String text) {
    for (final unit in text.codeUnits) {
      if (unit > 0xFF) {
        return false;
      }
    }
    return true;
  }

  String _escapeForLog(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final isPrintableAscii = rune >= 0x20 && rune <= 0x7E;
      if (isPrintableAscii) {
        buffer.writeCharCode(rune);
      } else {
        final hex = rune.toRadixString(16).padLeft(rune <= 0xFFFF ? 4 : 6, '0');
        buffer.write('\\u$hex');
      }
    }
    return buffer.toString();
  }

  String _normalizeAiText(String value) {
    final source = value.trim();
    if (source.isEmpty) {
      return source;
    }

    // Recover common mojibake pattern like "ÐÑÐµÐ¼..." when UTF-8 bytes were
    // decoded as Latin-1/Windows-1252. Guard against non-Latin1 symbols.
    if (!_isLatin1Encodable(source)) {
      return source;
    }

    String recovered;
    try {
      recovered = utf8.decode(latin1.encode(source), allowMalformed: true);
    } catch (_) {
      return source;
    }

    // Prefer recovered text only if it clearly reduces mojibake symbols.
    int score(String text) {
      const badMarkers = <String>['╨', '╤', 'тА', 'Ð', 'Ñ'];
      var hits = 0;
      for (final marker in badMarkers) {
        hits += RegExp(RegExp.escape(marker)).allMatches(text).length;
      }
      return hits;
    }

    return score(recovered) < score(source) ? recovered.trim() : source;
  }

  String _mimeFromFileName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    return 'image/jpeg';
  }

  double? _tryParseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is! String) {
      return null;
    }
    final normalized = value.replaceAll(',', '.').trim();
    if (normalized.isEmpty) {
      return null;
    }
    return double.tryParse(normalized);
  }

  int? _tryParseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    if (value is! String) {
      return null;
    }
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }
    return int.tryParse(normalized);
  }

  String? _tryParseString(dynamic value) {
    if (value is! String) {
      return null;
    }
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }
    return normalized;
  }

  Map<String, dynamic> _extractPayload(dynamic raw) {
    if (raw is! Map) {
      return const <String, dynamic>{};
    }

    final data = Map<String, dynamic>.from(raw);

    final nested = data['data'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }

    final result = data['result'];
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    return data;
  }

  @override
  Future<AiAnalysisResult?> analyze(
    List<XFile> images,
    String context, {
    String? locale,
    String? postingType,
    String? caption,
    Map<String, dynamic>? userFields,
  }) async {
    try {
      final imagesToProcess = images.length > 4 ? images.sublist(0, 4) : images;

      final multipartFiles = <MultipartFile>[];
      final base64FallbackPayloads = <String>[];
      var base64FallbackCount = 0;

      for (final image in imagesToProcess) {
        final fileSize = await image.length();
        final shouldUseBase64Fallback =
            fileSize > _multipartUploadSafeBytes &&
            base64FallbackCount < _maxBase64FallbackImages;

        if (shouldUseBase64Fallback) {
          final bytes = await image.readAsBytes();
          final mime = _mimeFromFileName(image.name);
          final encoded = base64Encode(bytes);
          base64FallbackPayloads.add('data:$mime;base64,$encoded');
          base64FallbackCount += 1;
          continue;
        }

        multipartFiles.add(
          await MultipartFile.fromFile(image.path, filename: image.name),
        );
      }

      final formData = FormData();
      formData.fields.add(MapEntry('context', context));
      if (postingType != null && postingType.trim().isNotEmpty) {
        formData.fields.add(MapEntry('posting_type', postingType.trim()));
      }
      if (locale != null) {
        formData.fields.add(MapEntry('locale', locale));
      }
      final normalizedCaption = caption?.trim();
      if (normalizedCaption != null && normalizedCaption.isNotEmpty) {
        formData.fields.add(MapEntry('caption', normalizedCaption));
      }
      if (userFields != null && userFields.isNotEmpty) {
        formData.fields.add(MapEntry('user_fields', jsonEncode(userFields)));
      }
      for (final file in multipartFiles) {
        formData.files.add(MapEntry('images', file));
      }
      for (final payload in base64FallbackPayloads) {
        formData.fields.add(MapEntry('images_base64', payload));
      }

      debugPrint(
        '🤖 AI: Sending ${multipartFiles.length} multipart + ${base64FallbackPayloads.length} base64 images for analysis (context: $context, postingType: $postingType, locale: $locale)',
      );

      final response = await _dioClient.post(
        '/ai/analyze-images',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          extra: {
            DioClient.requestSourceKey: 'ai.image_analysis',
          },
        ),
      );

      debugPrint(
        '🤖 AI: Response status=${response.statusCode}, data=${response.data}',
      );

      if (response.statusCode != 200 || response.data == null) return null;

      final data = _extractPayload(response.data);
      if (data.isEmpty) {
        debugPrint('🤖 AI: Empty or invalid payload shape');
        return null;
      }
      if (data.containsKey('error')) {
        debugPrint('🤖 AI: Server error: ${data['error']}');
        return null;
      }

      final title = _normalizeAiText((data['title'] as String?) ?? '');
      final description = _normalizeAiText(
        (data['description'] as String?) ?? '',
      );
      final price = _tryParseDouble(data['price']);
      final availableQuantity = _tryParseInt(data['available_quantity']);
      final unit = _tryParseString(data['unit']);
      final currency = _tryParseString(data['currency']);
      final priceType = _tryParseString(data['price_type']);
      final paymentType = _tryParseString(data['payment_type']);
      final jobType = _tryParseString(data['job_type']);
      final workersNeeded = _tryParseInt(data['workers_needed']);

      final rawSkills = data['skills'];
      final skills = rawSkills is List
          ? rawSkills
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .toList()
          : null;

      final rawSchedule = data['schedule'];
      final schedule = rawSchedule is List
          ? rawSchedule
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : null;

      final rawEventPaid = data['event_paid_participation'];
      final eventPaidParticipation = rawEventPaid is bool ? rawEventPaid : null;
      final eventPeopleLimit = _tryParseInt(data['event_people_limit']);
      final rawRadius = data['event_radius_km'];
      final eventRadiusKm = rawRadius != null
          ? _tryParseDouble(rawRadius)
          : null;

      if (title.isEmpty &&
          description.isEmpty &&
          price == null &&
          availableQuantity == null &&
          unit == null &&
          currency == null) {
        return null;
      }

      final escapedTitle = _escapeForLog(title);
      final escapedDescription = _escapeForLog(description);
      debugPrint(
        '🤖 AI: Result titleEscaped="$escapedTitle", descriptionEscaped="$escapedDescription"',
      );
      return AiAnalysisResult(
        title: title,
        description: description,
        price: price,
        availableQuantity: availableQuantity,
        unit: unit,
        currency: currency,
        priceType: priceType,
        paymentType: paymentType,
        jobType: jobType,
        workersNeeded: workersNeeded,
        skills: skills?.isEmpty == true ? null : skills,
        schedule: schedule?.isEmpty == true ? null : schedule,
        eventPaidParticipation: eventPaidParticipation,
        eventPeopleLimit: eventPeopleLimit,
        eventRadiusKm: eventRadiusKm,
      );
    } on DioException catch (e, stackTrace) {
      debugPrint(
        '🤖 AI image analysis DioException: status=${e.response?.statusCode}, data=${e.response?.data}',
      );
      debugPrint('🤖 AI image analysis failed: $e\n$stackTrace');
      return null;
    } catch (e, stackTrace) {
      debugPrint('🤖 AI image analysis failed: $e\n$stackTrace');
      return null;
    }
  }
}

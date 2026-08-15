import 'dart:io';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/service_category_model.dart';
import '../models/service_model.dart';

class ServicesRemoteDataSource {
  final DioClient dioClient;

  ServicesRemoteDataSource(this.dioClient);

  Future<List<ServiceCategoryModel>> getCategories({
    bool tree = false,
    String? parentId,
    bool includeParentFilter = true,
  }) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.serviceCategories,
      requestSource: 'picker.services.tree',
      queryParameters: {
        if (tree) 'tree': true,
        if (includeParentFilter) 'parentId': parentId ?? '',
      },
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map(
          (item) =>
              ServiceCategoryModel.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<List<ServiceCategoryModel>> getLeafDescendants(
    String categoryId,
  ) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.serviceCategoryLeaves.replaceFirst('{id}', categoryId),
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map(
          (item) =>
              ServiceCategoryModel.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<String> getCategoriesVersion() async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.serviceCategoriesVersion,
      requestSource: 'picker.services.version',
    );

    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final version = map['version']?.toString() ?? '';
      return version.trim();
    }

    return '';
  }

  Future<List<ServiceModel>> getServices({
    String? categoryId,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.services,
      requestSource: 'list.services.load',
      queryParameters: {
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (priceFrom != null) 'priceFrom': priceFrom,
        if (priceTo != null) 'priceTo': priceTo,
        if (onlyMine) 'onlyMine': true,
        if (offset > 0) 'offset': offset,
        if (sortBy != null && sortBy != 'Newest')
          'sort_by': _toApiSortBy(sortBy),
        'limit': 50,
      },
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map((item) => ServiceModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static String _toApiSortBy(String sortBy) {
    switch (sortBy) {
      case 'Oldest':
        return 'oldest';
      case 'Price: low to high':
        return 'price_asc';
      case 'Price: high to low':
        return 'price_desc';
      case 'Status':
        return 'status';
      default:
        return 'newest';
    }
  }

  Future<List<ServiceModel>> searchServices({
    required String query,
    String? categoryId,
    bool onlyMine = false,
  }) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.services,
      requestSource: 'list.services.search',
      queryParameters: {
        'query': query,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (onlyMine) 'onlyMine': true,
      },
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map((item) => ServiceModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<ServiceModel>> getSimilarServices(String id) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.serviceSimilar.replaceFirst('{id}', id),
      requestSource: 'list.services.similar',
    );
    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map((item) => ServiceModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<ServiceModel> getServiceDetails(String id) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.serviceDetails.replaceFirst('{id}', id),
    );
    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final data = map['data'] is Map ? Map<String, dynamic>.from(map['data']) : map;
      return ServiceModel.fromJson(data);
    }
    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.serviceDetails),
      type: DioExceptionType.unknown,
      message:
          'Unexpected service details payload type: ${payload.runtimeType}',
    );
  }

  Future<String?> applyForService({
    required String serviceId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    double? latitude,
    double? longitude,
  }) async {
    final normalizedMessage = message?.trim();
    final payload = <String, dynamic>{'interactionType': interactionType};
    if (normalizedMessage?.isNotEmpty ?? false) {
      payload['message'] = normalizedMessage;
    }
    if (expectedPrice != null) {
      payload['expectedPrice'] = expectedPrice;
    }
    if (latitude != null) {
      payload['latitude'] = latitude;
    }
    if (longitude != null) {
      payload['longitude'] = longitude;
    }

    final response = await dioClient.dio.post<dynamic>(
      ApiConstants.applyForService.replaceFirst('{id}', serviceId),
      data: payload,
    );

    final data = response.data;
    if (data is Map) {
      final mapped = Map<String, dynamic>.from(data);
      final interactionId =
          mapped['interactionId']?.toString() ?? mapped['id']?.toString();
      if (interactionId != null && interactionId.trim().isNotEmpty) {
        return interactionId.trim();
      }
    }

    return null;
  }

  Future<List<Map<String, dynamic>>> getServiceInteractions(
    String serviceId,
  ) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.serviceInteractions.replaceFirst('{id}', serviceId),
    );

    final list = _extractListData(data);
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<void> replyToInteraction({
    required String interactionId,
    required String message,
    String? parentReplyId,
  }) async {
    final payload = <String, dynamic>{'message': message};
    if (parentReplyId != null && parentReplyId.trim().isNotEmpty) {
      payload['parentReplyId'] = parentReplyId.trim();
    }

    await dioClient.dio.post(
      ApiConstants.serviceInteractionReply.replaceFirst('{id}', interactionId),
      data: payload,
    );
  }

  Future<String?> acceptServiceInteraction(String interactionId) async {
    final response = await dioClient.dio.put<dynamic>(
      ApiConstants.serviceInteractionAccept.replaceFirst('{id}', interactionId),
    );

    final data = response.data;
    if (data is Map) {
      final mapped = Map<String, dynamic>.from(data);
      final dealId = mapped['dealId']?.toString();
      if (dealId != null && dealId.trim().isNotEmpty) {
        return dealId;
      }
    }

    return null;
  }

  Future<void> declineServiceInteraction(
    String interactionId, {
    String? reason,
  }) async {
    final normalizedReason = reason?.trim() ?? '';
    await dioClient.dio.put(
      ApiConstants.serviceInteractionDecline.replaceFirst(
        '{id}',
        interactionId,
      ),
      data: <String, dynamic>{
        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      },
    );
  }

  Future<Map<String, dynamic>> getServiceDeal(String dealId) async {
    final response = await dioClient.dio.get<dynamic>(
      ApiConstants.serviceDealDetails.replaceFirst('{id}', dealId),
    );

    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.serviceDealDetails),
      type: DioExceptionType.unknown,
      message:
          'Unexpected service deal payload type: ${response.data.runtimeType}',
    );
  }

  Future<void> startServiceDeal(String dealId) async {
    await dioClient.dio.put(
      ApiConstants.serviceDealStart.replaceFirst('{id}', dealId),
    );
  }

  Future<void> confirmServiceDealCompletion(String dealId) async {
    await dioClient.dio.put(
      ApiConstants.serviceDealConfirmCompletion.replaceFirst('{id}', dealId),
    );
  }

  Future<void> cancelServiceDeal(
    String dealId, {
    required String reason,
  }) async {
    await dioClient.dio.put(
      ApiConstants.serviceDealCancel.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<void> openServiceDealConflict(
    String dealId, {
    required String reason,
  }) async {
    await dioClient.dio.put(
      ApiConstants.serviceDealConflict.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<List<Map<String, dynamic>>> getServiceDealReviews(
    String dealId,
  ) async {
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'service')
        .replaceFirst('{dealId}', dealId);

    final response = await dioClient.dio.get<dynamic>(path);
    if (response.data is List) {
      return (response.data as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
    }

    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.dealReviewsByDeal),
      type: DioExceptionType.unknown,
      message:
          'Unexpected service deal reviews payload type: ${response.data.runtimeType}',
    );
  }

  Future<Map<String, dynamic>> createServiceDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'service')
        .replaceFirst('{dealId}', dealId);

    final payload = <String, dynamic>{
      'rating': rating,
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
    };

    final response = await dioClient.dio.post<dynamic>(path, data: payload);
    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.dealReviewsByDeal),
      type: DioExceptionType.unknown,
      message:
          'Unexpected service deal review payload type: ${response.data.runtimeType}',
    );
  }

  Future<dynamic> _getWithSafeJsonDecode(
    String path, {
    String? requestSource,
    Map<String, dynamic>? queryParameters,
    int maxAttempts = 3,
  }) async {
    Object? lastError;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final response = await dioClient.dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
          options: DioClient.withRequestSource(
            options: Options(responseType: ResponseType.plain),
            source: requestSource ?? 'unknown',
          ),
        );

        final raw = response.data;

        if (raw is String) {
          final body = raw.trim();
          if (body.isEmpty) {
            return const <dynamic>[];
          }
          return _decodeJsonLenient(body);
        }

        if (raw is Map || raw is List) {
          return raw;
        }

        return const <dynamic>[];
      } on FormatException catch (error) {
        lastError = error;
        if (attempt < maxAttempts - 1) {
          continue;
        }
      } on DioException catch (error) {
        lastError = error;
        final canRetryDecodeFailure =
            error.type == DioExceptionType.unknown &&
            error.error is FormatException;

        if (canRetryDecodeFailure && attempt < maxAttempts - 1) {
          continue;
        }
        rethrow;
      }
    }

    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.unknown,
      message: 'Failed to decode response JSON: $lastError',
    );
  }

  dynamic _decodeJsonLenient(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const <dynamic>[];
    }

    final candidates = <String>{trimmed};

    final extracted = _extractJsonEnvelope(trimmed);
    if (extracted != null && extracted.isNotEmpty) {
      candidates.add(extracted);
    }

    final autoClosed = _autoCloseJson(trimmed);
    if (autoClosed != null && autoClosed.isNotEmpty) {
      candidates.add(autoClosed);
    }

    if (extracted != null && extracted.isNotEmpty) {
      final extractedClosed = _autoCloseJson(extracted);
      if (extractedClosed != null && extractedClosed.isNotEmpty) {
        candidates.add(extractedClosed);
      }
    }

    final withEscapedInvalidUnicode = <String>{
      for (final candidate in candidates) _escapeInvalidUnicode(candidate),
    };
    candidates.addAll(withEscapedInvalidUnicode);

    FormatException? lastError;
    for (final candidate in candidates) {
      try {
        return jsonDecode(candidate);
      } on FormatException catch (error) {
        lastError = error;
      }
    }

    throw lastError ?? const FormatException('Invalid JSON payload');
  }

  String _escapeInvalidUnicode(String input) {
    return input
        .replaceAllMapped(RegExp(r'\\u(?![0-9a-fA-F]{4})'), (_) => r'\\u')
        .replaceAllMapped(RegExp(r'\\(?!["\\/bfnrtu])'), (_) => r'\\');
  }

  String? _extractJsonEnvelope(String input) {
    final firstList = input.indexOf('[');
    final lastList = input.lastIndexOf(']');
    if (firstList >= 0 && lastList > firstList) {
      return input.substring(firstList, lastList + 1).trim();
    }

    final firstObj = input.indexOf('{');
    final lastObj = input.lastIndexOf('}');
    if (firstObj >= 0 && lastObj > firstObj) {
      return input.substring(firstObj, lastObj + 1).trim();
    }

    return null;
  }

  String? _autoCloseJson(String input) {
    final startList = input.indexOf('[');
    final startObj = input.indexOf('{');

    int start;
    if (startList < 0 && startObj < 0) {
      return null;
    } else if (startList < 0) {
      start = startObj;
    } else if (startObj < 0) {
      start = startList;
    } else {
      start = startList < startObj ? startList : startObj;
    }

    final source = input.substring(start);
    final stack = <String>[];
    final buffer = StringBuffer();
    var inString = false;
    var escaped = false;

    for (var index = 0; index < source.length; index++) {
      final char = source[index];
      buffer.write(char);

      if (inString) {
        if (escaped) {
          escaped = false;
          continue;
        }
        if (char == r'\\') {
          escaped = true;
          continue;
        }
        if (char == '"') {
          inString = false;
        }
        continue;
      }

      if (char == '"') {
        inString = true;
        continue;
      }

      if (char == '{') {
        stack.add('}');
      } else if (char == '[') {
        stack.add(']');
      } else if (char == '}' || char == ']') {
        if (stack.isNotEmpty && stack.last == char) {
          stack.removeLast();
        }
      }
    }

    if (inString) {
      buffer.write('"');
    }

    for (var index = stack.length - 1; index >= 0; index--) {
      buffer.write(stack[index]);
    }

    return buffer.toString();
  }

  List<dynamic> _extractListData(dynamic payload) {
    if (payload is List) {
      return payload;
    }
    if (payload is Map) {
      final map = Map<String, dynamic>.from(
        payload.map((key, value) => MapEntry(key.toString(), value)),
      );

      final candidates = <dynamic>[
        map['data'],
        map['items'],
        map['categories'],
        map['result'],
      ];
      for (final candidate in candidates) {
        if (candidate is List) {
          return candidate;
        }
      }

      final numericEntries = map.entries.where(
        (entry) => int.tryParse(entry.key) != null,
      );
      if (numericEntries.isNotEmpty) {
        final sorted = numericEntries.toList()
          ..sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key)));
        return sorted.map((entry) => entry.value).toList(growable: false);
      }
    }
    return const <dynamic>[];
  }

  Future<ServiceModel> postService(ServiceModel model) async {
    final payload = model.toJson();
    final formData = FormData();

    void addField(String key, dynamic value) {
      if (value == null) {
        return;
      }
      if (value is String && value.trim().isEmpty) {
        return;
      }
      formData.fields.add(MapEntry(key, value.toString()));
    }

    addField('title', payload['title']);
    addField('description', payload['description']);
    addField('price', payload['price']);
    addField('priceType', payload['priceType']);
    addField('currency', payload['currency']);
    addField('location', payload['location']);
    addField('latitude', payload['latitude']);
    addField('longitude', payload['longitude']);
    addField('listingType', payload['listingType']);
    addField('locationType', payload['locationType']);
    addField('contactPhoneMode', payload['contactPhoneMode']);
    addField('customPhone', payload['customPhone']);

    debugPrint(
      '📤 Отправка FormData (service). contactPhoneMode: ${payload['contactPhoneMode']}, customPhone: ${payload['customPhone']}',
    );

    final schedulePayload =
        (payload['schedule'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
    if (schedulePayload.isNotEmpty) {
      addField('schedule', jsonEncode(schedulePayload));
    }

    final imageCandidates =
        (payload['images'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .where((item) => item.trim().isNotEmpty)
            .toList(growable: false);

    for (final imagePath in imageCandidates) {
      if (!await File(imagePath).exists()) {
        continue;
      }
      formData.files.add(
        MapEntry('images[]', await MultipartFile.fromFile(imagePath)),
      );
    }

    if ((payload['categoryId'] as String?) != null &&
        (payload['categoryId'] as String).isNotEmpty &&
        (payload['categoryId'] as String) != 'custom') {
      addField('categoryId', payload['categoryId']);
    }

    final response = await dioClient.dio.post(
      ApiConstants.services,
      data: formData,
      options: DioClient.withRequestSource(source: 'services.post.create'),
    );

    return ServiceModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ServiceModel> updateService(String serviceId, ServiceModel model) async {
    final payload = model.toJson();
    final formData = FormData();

    void addField(String key, dynamic value) {
      if (value == null) {
        return;
      }
      if (value is String && value.trim().isEmpty) {
        return;
      }
      formData.fields.add(MapEntry(key, value.toString()));
    }

    addField('title', payload['title']);
    addField('description', payload['description']);
    addField('price', payload['price']);
    addField('priceType', payload['priceType']);
    addField('currency', payload['currency']);
    addField('location', payload['location']);
    addField('latitude', payload['latitude']);
    addField('longitude', payload['longitude']);
    addField('listingType', payload['listingType']);
    addField('locationType', payload['locationType']);
    addField('contactPhoneMode', payload['contactPhoneMode']);
    addField('customPhone', payload['customPhone']);

    debugPrint(
      '📤 Отправка FormData (updateService $serviceId). contactPhoneMode: ${payload['contactPhoneMode']}, customPhone: ${payload['customPhone']}',
    );

    final schedulePayload =
        (payload['schedule'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
    if (schedulePayload.isNotEmpty) {
      addField('schedule', jsonEncode(schedulePayload));
    }

    final imageCandidates =
        (payload['images'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .where((item) => item.trim().isNotEmpty)
            .toList(growable: false);

    for (final imagePath in imageCandidates) {
      if (!await File(imagePath).exists()) {
        continue;
      }
      formData.files.add(
        MapEntry('images[]', await MultipartFile.fromFile(imagePath)),
      );
    }

    if ((payload['categoryId'] as String?) != null &&
        (payload['categoryId'] as String).isNotEmpty &&
        (payload['categoryId'] as String) != 'custom') {
      addField('categoryId', payload['categoryId']);
    }

    final response = await dioClient.dio.put(
      ApiConstants.serviceDetails.replaceFirst('{id}', serviceId),
      data: formData,
    );

    final raw = response.data;
    if (raw is Map<String, dynamic>) {
      return ServiceModel.fromJson(raw);
    }
    if (raw is String) {
      final decoded = jsonDecode(raw.trim());
      if (decoded is Map<String, dynamic>) {
        return ServiceModel.fromJson(decoded);
      }
    }
    throw DioException(
      requestOptions: RequestOptions(
        path: ApiConstants.serviceDetails.replaceFirst('{id}', serviceId),
      ),
      type: DioExceptionType.unknown,
      message: 'Unexpected updateService payload type: ${raw.runtimeType}',
    );
  }
}

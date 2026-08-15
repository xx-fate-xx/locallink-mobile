import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/listing_type.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class MarketRemoteDataSource {
  final DioClient dioClient;
  static const int _productsFetchLimit = 80;

  MarketRemoteDataSource(this.dioClient);

  Future<List<CategoryModel>> getCategories({
    bool tree = true,
    String? parentId,
    bool includeParentFilter = false,
  }) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.productCategories,
      requestSource: 'picker.market.tree',
      queryParameters: {
        if (tree) 'tree': true,
        if (includeParentFilter) 'parentId': parentId ?? '',
      },
      fallbackToEmptyListOnDecodeFailure: true,
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<CategoryModel>> getLeafDescendants(String categoryId) async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.marketCategoryLeaves.replaceFirst('{id}', categoryId),
      fallbackToEmptyListOnDecodeFailure: true,
    );

    final data = _extractListData(payload);
    return data
        .whereType<Map>()
        .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<String> getCategoriesVersion() async {
    final payload = await _getWithSafeJsonDecode(
      ApiConstants.marketCategoriesVersion,
      requestSource: 'picker.market.version',
      fallbackToEmptyListOnDecodeFailure: false,
    );

    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final version = map['version']?.toString() ?? '';
      return version.trim();
    }

    return '';
  }

  Future<dynamic> _getWithSafeJsonDecode(
    String path, {
    String? requestSource,
    Map<String, dynamic>? queryParameters,
    int maxAttempts = 3,
    bool fallbackToEmptyListOnDecodeFailure = false,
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

          if (fallbackToEmptyListOnDecodeFailure) {
            final recovered = _recoverListPayload(body);
            if (recovered != null) {
              return recovered;
            }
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

    if (fallbackToEmptyListOnDecodeFailure) {
      return const <dynamic>[];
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

  /// Unwraps a Laravel JsonResource single-object `{"data": {...}}` envelope.
  /// If the payload is already a plain object, returns it as-is.
  Map<String, dynamic> _unwrapSingle(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final inner = decoded['data'];
      if (inner is Map<String, dynamic>) return inner;
      return decoded;
    }
    return const <String, dynamic>{};
  }

  String _escapeInvalidUnicode(String input) {
    return input
        .replaceAllMapped(
          RegExp(r'\\u(?![0-9a-fA-F]{4})'),
          (_) => r'\\u',
        )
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
        if (char == '\\') {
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

    return buffer.toString().trim();
  }

  List<dynamic> _extractListData(dynamic data) {
    if (data is List) {
      return data;
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(
        data.map((key, value) => MapEntry(key.toString(), value)),
      );

      final nested = map['data'];
      if (nested is List) {
        return nested;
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

  List<dynamic>? _recoverListPayload(String raw) {
    final attempts = <String>{raw.trim()};
    final envelope = _extractJsonEnvelope(raw);
    if (envelope != null && envelope.isNotEmpty) {
      attempts.add(envelope.trim());
    }

    final autoClosed = _autoCloseJson(raw);
    if (autoClosed != null && autoClosed.isNotEmpty) {
      attempts.add(autoClosed.trim());
    }

    for (final candidate in attempts) {
      try {
        final decoded = _decodeJsonLenient(candidate);
        final list = _extractListData(decoded);
        return list;
      } catch (_) {
        final recoveredItems = _recoverObjectsFromArray(candidate);
        if (recoveredItems != null) {
          return recoveredItems;
        }
      }
    }

    return null;
  }

  List<dynamic>? _recoverObjectsFromArray(String input) {
    final start = input.indexOf('[');
    if (start < 0) {
      return null;
    }

    final source = input.substring(start);
    final objects = <dynamic>[];

    var inString = false;
    var escaped = false;
    var objectDepth = 0;
    var listDepth = 0;
    StringBuffer? currentObject;

    for (var i = 0; i < source.length; i++) {
      final ch = source[i];

      if (currentObject != null) {
        currentObject.write(ch);
      }

      if (inString) {
        if (escaped) {
          escaped = false;
          continue;
        }
        if (ch == '\\') {
          escaped = true;
          continue;
        }
        if (ch == '"') {
          inString = false;
        }
        continue;
      }

      if (ch == '"') {
        inString = true;
        continue;
      }

      if (ch == '[') {
        listDepth++;
      } else if (ch == ']') {
        listDepth--;
        if (listDepth <= 0) {
          break;
        }
      }

      if (listDepth < 1) {
        continue;
      }

      if (ch == '{') {
        objectDepth++;
        if (objectDepth == 1) {
          currentObject = StringBuffer()..write('{');
        }
        continue;
      }

      if (ch == '}') {
        if (objectDepth > 0) {
          objectDepth--;
          if (objectDepth == 0 && currentObject != null) {
            final objectText = currentObject.toString();
            currentObject = null;
            try {
              final normalized = _escapeInvalidUnicode(objectText);
              final decoded = jsonDecode(normalized);
              if (decoded is Map) {
                objects.add(Map<String, dynamic>.from(decoded));
              }
            } catch (_) {
              // пропускаем битый элемент списка
            }
          }
        }
      }
    }

    if (objects.isNotEmpty) {
      return objects;
    }

    if (source.contains('[]')) {
      return const <dynamic>[];
    }

    return null;
  }

  Future<List<ProductModel>> getProducts({
    String? categoryId,
    ListingType? listingType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.products,
      requestSource: 'list.market.load',
      queryParameters: {
        'limit': _productsFetchLimit,
        if (offset > 0) 'offset': offset,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (listingType != null) 'listingType': listingType.apiValue,
        if (priceFrom != null) 'priceFrom': priceFrom,
        if (priceTo != null) 'priceTo': priceTo,
        if (onlyMine) 'onlyMine': true,
        if (sortBy != null && sortBy != 'Newest') 'sort_by': _toApiSortBy(sortBy),
      },
      fallbackToEmptyListOnDecodeFailure: true,
    );

    final list = _extractListData(data);
    return list
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static String _toApiSortBy(String sortBy) {
    switch (sortBy) {
      case 'Oldest': return 'oldest';
      case 'Price: low to high': return 'price_asc';
      case 'Price: high to low': return 'price_desc';
      default: return 'newest';
    }
  }

  Future<List<ProductModel>> searchProducts({
    required String query,
    String? categoryId,
    ListingType? listingType,
    bool onlyMine = false,
  }) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.products,
      requestSource: 'list.market.search',
      queryParameters: {
        'limit': _productsFetchLimit,
        'query': query,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (listingType != null) 'listingType': listingType.apiValue,
        if (onlyMine) 'onlyMine': true,
      },
      fallbackToEmptyListOnDecodeFailure: true,
    );

    final list = _extractListData(data);
    return list
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<ProductModel>> getSimilarProducts(String id) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.productSimilar.replaceFirst('{id}', id),
      requestSource: 'list.market.similar',
      fallbackToEmptyListOnDecodeFailure: true,
    );
    final list = _extractListData(data);
    return list
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<ProductModel> getProductDetails(String id) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.productDetails.replaceFirst('{id}', id),
    );

    // Backend returns either a flat object via resolve() or a wrapped {"data":{...}}.
    // _unwrapSingle handles both cases.
    final productJson = _unwrapSingle(data);
    if (productJson.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(
          path: ApiConstants.productDetails.replaceFirst('{id}', id),
        ),
        type: DioExceptionType.badResponse,
        message: 'Invalid product details payload',
      );
    }

    return ProductModel.fromJson(productJson);
  }

  Future<ProductModel> postListing(
    ProductModel product, {
    List<String> imagePaths = const [],
  }) async {
    final payload = product.toJson();
    final id = (payload['id'] as String?)?.trim();
    final shouldUpdate =
        id != null &&
        id.isNotEmpty &&
        id != 'custom' &&
        !id.startsWith('local_');
    final updateId = id ?? '';

    final formData = FormData();

    void addField(String key, dynamic value) {
      if (value == null) return;
      if (value is String && value.trim().isEmpty) return;
      if (value is bool) {
        formData.fields.add(MapEntry(key, value ? '1' : '0'));
        return;
      }
      formData.fields.add(MapEntry(key, value.toString()));
    }

    addField('title', payload['title']);
    addField('description', payload['description']);
    addField('price', payload['price']);
    addField('currency', payload['currency']);
    addField('unit', payload['unit']);
    addField('availableQuantity', payload['availableQuantity']);
    addField('location', payload['location']);
    addField('latitude', payload['latitude']);
    addField('longitude', payload['longitude']);
    addField('listingType', payload['listingType']);
    addField('locationType', payload['locationType']);
    addField('status', payload['status']);
    addField('isRequest', payload['isRequest']);
    addField('aiBadge', payload['aiBadge']);
    addField('contactPhoneMode', payload['contactPhoneMode']);
    addField('customPhone', payload['customPhone']);

    debugPrint('📤 Отправка FormData (market). contactPhoneMode: ${payload['contactPhoneMode']}, customPhone: ${payload['customPhone']}');

    final categoryId = (payload['categoryId'] as String?)?.trim();
    if (categoryId != null && categoryId.isNotEmpty && categoryId != 'custom') {
      addField('categoryId', categoryId);
    }

    final existingUrls = (payload['images'] as List<dynamic>? ?? [])
        .map((item) => (item as Map<String, dynamic>)['url'])
        .whereType<String>()
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);

    for (final url in existingUrls) {
      formData.fields.add(MapEntry('existingImages[]', url));
    }

    for (final path in imagePaths) {
      if (path.trim().isEmpty) continue;
      if (!await File(path).exists()) continue;
      formData.files.add(
        MapEntry('images[]', await MultipartFile.fromFile(path)),
      );
    }

    final response = shouldUpdate
        ? await dioClient.dio.put(
            ApiConstants.productDetails.replaceFirst('{id}', updateId),
            data: formData,
          )
        : await dioClient.dio.post(ApiConstants.products, data: formData);

    return ProductModel.fromJson(_unwrapSingle(response.data));
  }

  Future<String?> applyForProduct({
    required String productId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
    double? latitude,
    double? longitude,
  }) async {
    final normalizedMessage = message?.trim();
    final payload = <String, dynamic>{
      'interactionType': interactionType,
      'requestedQuantity': requestedQuantity,
      'priceIsPerUnit': priceIsPerUnit,
    };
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
      ApiConstants.applyForProduct.replaceFirst('{id}', productId),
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

  Future<List<Map<String, dynamic>>> getProductInteractions(
    String productId,
  ) async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.productInteractions.replaceFirst('{id}', productId),
      fallbackToEmptyListOnDecodeFailure: true,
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
      ApiConstants.marketInteractionReply.replaceFirst('{id}', interactionId),
      data: payload,
    );
  }

  Future<String?> confirmInteraction(String interactionId) async {
    final response = await dioClient.dio.put<dynamic>(
      ApiConstants.marketInteractionConfirm.replaceFirst('{id}', interactionId),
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

  Future<void> rejectInteraction(
    String interactionId, {
    String? reason,
  }) async {
    final normalizedReason = reason?.trim() ?? '';
    await dioClient.dio.put(
      ApiConstants.marketInteractionReject.replaceFirst('{id}', interactionId),
      data: <String, dynamic>{
        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      },
    );
  }

  Future<Map<String, dynamic>> getMarketDeal(String dealId) async {
    final response = await dioClient.dio.get<dynamic>(
      ApiConstants.marketDealDetails.replaceFirst('{id}', dealId),
    );

    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.marketDealDetails),
      type: DioExceptionType.unknown,
      message: 'Unexpected market deal payload type: ${response.data.runtimeType}',
    );
  }

  Future<void> startMarketDeal(String dealId) async {
    await dioClient.dio.put(
      ApiConstants.marketDealStart.replaceFirst('{id}', dealId),
    );
  }

  Future<void> confirmMarketDealCompletion(String dealId) async {
    await dioClient.dio.put(
      ApiConstants.marketDealConfirmCompletion.replaceFirst('{id}', dealId),
    );
  }

  Future<void> cancelMarketDeal(String dealId, {required String reason}) async {
    await dioClient.dio.put(
      ApiConstants.marketDealCancel.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<void> openMarketDealConflict(
    String dealId, {
    required String reason,
  }) async {
    await dioClient.dio.put(
      ApiConstants.marketDealConflict.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<List<Map<String, dynamic>>> getMarketDealReviews(String dealId) async {
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'market')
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
      message: 'Unexpected market deal reviews payload type: ${response.data.runtimeType}',
    );
  }

  Future<Map<String, dynamic>> createMarketDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'market')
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
      message: 'Unexpected market deal review payload type: ${response.data.runtimeType}',
    );
  }

  Future<void> proposeMarketDealQuantity(
    String dealId, {
    required int quantity,
  }) async {
    await dioClient.dio.put<dynamic>(
      ApiConstants.marketDealProposeQuantity.replaceFirst('{id}', dealId),
      data: {'quantity': quantity},
    );
  }

  Future<void> confirmMarketDealQuantityProposal(String dealId) async {
    await dioClient.dio.put<dynamic>(
      ApiConstants.marketDealConfirmQuantityProposal.replaceFirst('{id}', dealId),
    );
  }

  Future<void> rejectMarketDealQuantityProposal(String dealId) async {
    await dioClient.dio.put<dynamic>(
      ApiConstants.marketDealRejectQuantityProposal.replaceFirst('{id}', dealId),
    );
  }

  Future<List<ProductModel>> getFavorites() async {
    final data = await _getWithSafeJsonDecode(
      ApiConstants.favoriteProducts,
      requestSource: 'list.market.favorites',
      fallbackToEmptyListOnDecodeFailure: true,
    );
    final list = _extractListData(data);
    return list
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> toggleFavorite(String productId, {required bool add}) async {
    final path = ApiConstants.toggleFavorite.replaceFirst('{id}', productId);
    if (add) {
      await dioClient.dio.post<dynamic>(path);
    } else {
      await dioClient.dio.delete<dynamic>(path);
    }
  }
}

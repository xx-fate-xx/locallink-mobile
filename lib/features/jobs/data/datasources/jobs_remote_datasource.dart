import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/job_type.dart';
import '../models/job_application_model.dart';
import '../models/job_category_model.dart';
import '../models/job_category_suggestion_model.dart';
import '../models/job_interaction_model.dart';
import '../models/job_model.dart';

class JobsRemoteDataSource {
  final DioClient dioClient;
  final Map<String, Future<List<JobInteractionModel>>>
  _inFlightInteractionsByJobId = <String, Future<List<JobInteractionModel>>>{};

  JobsRemoteDataSource(this.dioClient);

  Future<List<JobCategoryModel>> getCategories({
    bool tree = false,
    String? parentId,
    bool includeParentFilter = false,
  }) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobCategories,
      options: DioClient.withRequestSource(
        options: Options(responseType: ResponseType.plain),
        source: 'picker.jobs.tree',
      ),
      queryParameters: {
        if (tree) 'tree': true,
        if (includeParentFilter) 'parentId': parentId ?? '',
      },
    );

    final decoded = _decodeJson(response.data);
    final data = _extractListData(decoded);

    return data
      .whereType<Map>()
      .map((item) => JobCategoryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<String> getCategoriesVersion() async {
    final response = await dioClient.dio.get(
      ApiConstants.jobCategoriesVersion,
      options: DioClient.withRequestSource(
        options: Options(responseType: ResponseType.plain),
        source: 'picker.jobs.version',
      ),
    );

    final decoded = _decodeJson(response.data, fallbackToEmptyObject: true);
    if (decoded is Map<String, dynamic>) {
      final version = decoded['version']?.toString() ?? '';
      return version.trim();
    }

    return '';
  }

  Future<List<JobCategoryModel>> getCategoryPathById(String categoryId) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobCategoryResolveById.replaceFirst('{id}', categoryId),
      options: Options(responseType: ResponseType.plain),
    );

    final decoded = _decodeJson(response.data, fallbackToEmptyObject: true);
    final body = decoded is Map<String, dynamic>
        ? decoded
        : const <String, dynamic>{};
    final pathRaw = body['path'] as List<dynamic>? ?? [];

    return pathRaw
        .map((item) => JobCategoryModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<JobCategoryModel>> getLeafDescendants(String categoryId) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobCategoryLeaves.replaceFirst('{id}', categoryId),
      options: Options(responseType: ResponseType.plain),
    );

    final decoded = _decodeJson(response.data, fallbackToEmptyList: true);
    final data = _extractListData(decoded);
    return data
        .whereType<Map>()
        .map((item) => JobCategoryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  List<dynamic> _extractListData(dynamic payload) {
    if (payload is List) {
      return payload;
    }

    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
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
    }

    return const <dynamic>[];
  }

  /// Unwraps Laravel JsonResource single-object wrapper `{"data": {...}}`.
  /// If the response is already a plain object, returns it as-is.
  Map<String, dynamic> _unwrapSingle(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final data = decoded['data'];
      if (data is Map<String, dynamic>) return data;
      return decoded;
    }
    return const <String, dynamic>{};
  }

  dynamic _decodeJson(
    dynamic raw, {
    bool fallbackToEmptyList = false,
    bool fallbackToEmptyObject = false,
  }) {
    if (raw is List || raw is Map<String, dynamic>) {
      return raw;
    }

    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        if (fallbackToEmptyObject) {
          return const <String, dynamic>{};
        }
        return const <dynamic>[];
      }

      try {
        return jsonDecode(trimmed);
      } catch (_) {
        final firstList = trimmed.indexOf('[');
        final lastList = trimmed.lastIndexOf(']');
        if (firstList >= 0 && lastList > firstList) {
          try {
            return jsonDecode(trimmed.substring(firstList, lastList + 1));
          } catch (_) {}
        }

        final firstObj = trimmed.indexOf('{');
        final lastObj = trimmed.lastIndexOf('}');
        if (firstObj >= 0 && lastObj > firstObj) {
          try {
            return jsonDecode(trimmed.substring(firstObj, lastObj + 1));
          } catch (_) {}
        }

        if (fallbackToEmptyObject) {
          return const <String, dynamic>{};
        }
        if (fallbackToEmptyList) {
          return const <dynamic>[];
        }

        rethrow;
      }
    }

    if (fallbackToEmptyObject) {
      return const <String, dynamic>{};
    }
    if (fallbackToEmptyList) {
      return const <dynamic>[];
    }

    return raw;
  }

  Future<List<String>> suggestSkills({
    required String title,
    required String shortDescription,
    required String detailedDescription,
    int maxCount = 10,
  }) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobSkillsSuggest,
      queryParameters: {
        'title': title,
        'shortDescription': shortDescription,
        'detailedDescription': detailedDescription,
        'maxCount': maxCount,
      },
    );

    final body = response.data as Map<String, dynamic>? ?? {};
    final skillsRaw = body['skills'] as List<dynamic>? ?? [];
    return skillsRaw.map((item) => item.toString()).toList();
  }

  Future<List<JobCategorySuggestionModel>> suggestCategories({
    required String title,
    required String detailedDescription,
    String? jobType,
    int maxCount = 3,
  }) async {
    final response = await dioClient.dio.post(
      ApiConstants.jobCategorySuggest,
      data: {
        'title': title,
        'detailedDescription': detailedDescription,
        if (jobType != null && jobType.trim().isNotEmpty) 'jobType': jobType,
        'maxCount': maxCount,
      },
    );

    final body = response.data as Map<String, dynamic>? ?? {};
    final suggestionsRaw = body['suggestions'] as List<dynamic>? ?? [];

    return suggestionsRaw
        .map(
          (item) =>
              JobCategorySuggestionModel.fromJson(item as Map<String, dynamic>),
        )
        .where((item) => item.categoryId.isNotEmpty)
        .toList();
  }

  Future<List<JobModel>> getJobs({
    String? categoryId,
    JobType? jobType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobs,
      options: DioClient.withRequestSource(
        options: Options(responseType: ResponseType.plain),
        source: 'list.jobs.load',
      ),
      queryParameters: {
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (jobType != null) 'jobType': JobTypeMapper.toJson(jobType),
        if (priceFrom != null) 'priceFrom': priceFrom,
        if (priceTo != null) 'priceTo': priceTo,
        if (onlyMine) 'onlyMine': true,
        if (offset > 0) 'offset': offset,
        if (sortBy != null && sortBy != 'Newest') 'sort_by': _toApiSortBy(sortBy),
        'limit': 50,
      },
    );

    final decoded = _decodeJson(response.data);
    final data = _extractListData(decoded);
    return data
        .map((item) => JobModel.fromJson(item as Map<String, dynamic>))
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

  Future<List<JobModel>> searchJobs({
    required String query,
    String? categoryId,
    JobType? jobType,
    bool onlyMine = false,
  }) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobs,
      options: DioClient.withRequestSource(
        options: Options(responseType: ResponseType.plain),
        source: 'list.jobs.search',
      ),
      queryParameters: {
        'query': query,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (jobType != null) 'jobType': JobTypeMapper.toJson(jobType),
        if (onlyMine) 'onlyMine': true,
      },
    );

    final decoded = _decodeJson(response.data);
    final data = _extractListData(decoded);
    return data
        .map((item) => JobModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<JobModel>> getSimilarJobs(String id) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobSimilar.replaceFirst('{id}', id),
      options: Options(responseType: ResponseType.plain),
    );
    final decoded = _decodeJson(response.data);
    final data = _extractListData(decoded);
    return data
        .map((item) => JobModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<JobModel> getJobDetails(String id) async {
    final response = await dioClient.dio.get(
      ApiConstants.jobDetails.replaceFirst('{id}', id),
      options: Options(responseType: ResponseType.plain),
    );
    final decoded = _decodeJson(response.data);
    final map = _unwrapSingle(decoded);
    return JobModel.fromJson(map);
  }

  Future<JobModel> postJob(
    JobModel model, {
    List<String> imagePaths = const [],
  }) async {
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
    addField('shortDescription', payload['shortDescription']);
    addField('detailedDescription', payload['description']);
    addField('price', payload['price']);
    addField('currency', payload['currency']);
    addField('paymentType', payload['paymentType']);
    addField('location', payload['location']);
    addField('latitude', payload['latitude']);
    addField('longitude', payload['longitude']);
    addField('locationType', payload['locationType']);
    addField('categoryId', payload['categoryId']);
    addField('jobType', payload['jobType']);
    addField('workersNeeded', payload['workersNeeded']);
    addField('status', payload['status']);
    addField('contactPhoneMode', payload['contactPhoneMode']);
    addField('customPhone', payload['customPhone']);

    debugPrint('📤 Отправка FormData (postJob). contactPhoneMode: ${payload['contactPhoneMode']}, customPhone: ${payload['customPhone']}');

    // ignore: avoid_print
    debugPrint('[JobsDS] create: locationType=${payload['locationType']} lat=${payload['latitude']} lng=${payload['longitude']}');
    // ignore: avoid_print
    debugPrint('[JobsDS] fields sent: ${formData.fields.map((e) => '${e.key}=${e.value}').toList()}');

    final skills = (payload['skills'] as List<dynamic>? ?? []).map(
      (item) => item.toString(),
    );
    for (final skill in skills) {
      formData.fields.add(MapEntry('skills[]', skill));
    }

    for (final imagePath in imagePaths) {
      if (imagePath.isEmpty) {
        continue;
      }

      formData.files.add(
        MapEntry('images[]', await MultipartFile.fromFile(imagePath)),
      );
    }

    final response = await dioClient.dio.post(
      ApiConstants.jobs,
      data: formData,
      options: Options(responseType: ResponseType.plain),
    );
    final decoded = _decodeJson(response.data);
    final map = _unwrapSingle(decoded);
    return JobModel.fromJson(map);
  }

  Future<JobModel> updateJob(
    String jobId,
    JobModel model, {
    List<String> imagePaths = const [],
  }) async {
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
    addField('shortDescription', payload['shortDescription']);
    addField('detailedDescription', payload['description']);
    addField('price', payload['price']);
    addField('currency', payload['currency']);
    addField('paymentType', payload['paymentType']);
    addField('location', payload['location']);
    addField('latitude', payload['latitude']);
    addField('longitude', payload['longitude']);
    addField('locationType', payload['locationType']);
    addField('categoryId', payload['categoryId']);
    addField('jobType', payload['jobType']);
    addField('workersNeeded', payload['workersNeeded']);
    addField('status', payload['status']);
    addField('contactPhoneMode', payload['contactPhoneMode']);
    addField('customPhone', payload['customPhone']);

    debugPrint('📤 Отправка FormData (updateJob). contactPhoneMode: ${payload['contactPhoneMode']}, customPhone: ${payload['customPhone']}');

    final skills = (payload['skills'] as List<dynamic>? ?? []).map(
      (item) => item.toString(),
    );
    for (final skill in skills) {
      formData.fields.add(MapEntry('skills[]', skill));
    }

    for (final imagePath in imagePaths) {
      if (imagePath.isEmpty) {
        continue;
      }

      formData.files.add(
        MapEntry('images[]', await MultipartFile.fromFile(imagePath)),
      );
    }

    final response = await dioClient.dio.put(
      '${ApiConstants.jobs}/$jobId',
      data: formData,
      options: Options(responseType: ResponseType.plain),
    );
    final decoded = _decodeJson(response.data);
    final map = _unwrapSingle(decoded);
    return JobModel.fromJson(map);
  }

  Future<String?> applyForJob(JobApplicationModel model) async {
    final response = await dioClient.dio.post<dynamic>(
      ApiConstants.applyForJob.replaceFirst('{id}', model.jobId),
      data: {
        'message': model.message,
        'expectedPrice': model.expectedPrice,
        'interactionType': model.interactionType,
        'latitude': model.latitude,
        'longitude': model.longitude,
      },
    );
    final data = response.data;
    if (data is Map) {
      final mapped = Map<String, dynamic>.from(data);
      final id = mapped['applicationId']?.toString() ??
          mapped['interactionId']?.toString() ??
          mapped['id']?.toString();
      if (id != null && id.trim().isNotEmpty) {
        return id.trim();
      }
    }
    return null;
  }

  Future<List<JobInteractionModel>> getJobInteractions(String jobId) async {
    final existing = _inFlightInteractionsByJobId[jobId];
    if (existing != null) {
      return existing;
    }

    final future = () async {
      final response = await dioClient.dio.get(
        ApiConstants.jobApplications.replaceFirst('{id}', jobId),
      );

      final data = response.data as List<dynamic>? ?? [];
      return data
          .map(
            (item) =>
                JobInteractionModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }();

    _inFlightInteractionsByJobId[jobId] = future;

    try {
      return await future;
    } finally {
      if (identical(_inFlightInteractionsByJobId[jobId], future)) {
        _inFlightInteractionsByJobId.remove(jobId);
      }
    }
  }

  Future<void> replyToInteraction(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) async {
    await dioClient.dio.post(
      ApiConstants.jobInteractionReply.replaceFirst('{id}', interactionId),
      data: {
        'message': message,
        if (parentReplyId != null && parentReplyId.isNotEmpty)
          'parentReplyId': parentReplyId,
      },
    );
  }

  Future<String?> confirmInteraction(String interactionId) async {
    final response = await dioClient.dio.put<dynamic>(
      ApiConstants.jobInteractionConfirm.replaceFirst('{id}', interactionId),
    );
    if (response.data is Map) {
      final data = response.data as Map;
      final rawId = data['dealId'];
      if (rawId != null) return rawId.toString();
    }
    return null;
  }

  Future<void> rejectInteraction(
    String interactionId, {
    String? reason,
  }) async {
    final normalizedReason = reason?.trim() ?? '';
    await dioClient.dio.put(
      ApiConstants.jobInteractionReject.replaceFirst('{id}', interactionId),
      data: <String, dynamic>{
        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      },
    );
  }

  Future<Map<String, dynamic>> getJobDeal(String dealId) async {
    final response = await dioClient.dio.get<dynamic>(
      ApiConstants.jobDealDetails.replaceFirst('{id}', dealId),
    );

    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw DioException(
      requestOptions: RequestOptions(path: ApiConstants.jobDealDetails),
      type: DioExceptionType.unknown,
      message: 'Unexpected job deal payload type: ${response.data.runtimeType}',
    );
  }

  Future<void> startJobDeal(String dealId) async {
    await dioClient.dio.put(
      ApiConstants.jobDealStart.replaceFirst('{id}', dealId),
    );
  }

  Future<void> confirmJobDealCompletion(
    String dealId, {
    String? comment,
  }) async {
    final normalizedComment = comment?.trim() ?? '';
    await dioClient.dio.put(
      ApiConstants.jobDealConfirmCompletion.replaceFirst('{id}', dealId),
      data: normalizedComment.isEmpty
          ? null
          : <String, dynamic>{'comment': normalizedComment},
    );
  }

  Future<void> cancelJobDeal(String dealId, {required String reason}) async {
    await dioClient.dio.put(
      ApiConstants.jobDealCancel.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<void> openJobDealConflict(
    String dealId, {
    required String reason,
  }) async {
    await dioClient.dio.put(
      ApiConstants.jobDealConflict.replaceFirst('{id}', dealId),
      data: <String, dynamic>{'reason': reason},
    );
  }

  Future<List<Map<String, dynamic>>> getJobDealReviews(String dealId) async {
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'job')
        .replaceFirst('{dealId}', dealId);

    final response = await dioClient.dio.get<dynamic>(path);
    final payload = response.data;
    if (payload is! List) {
      return const <Map<String, dynamic>>[];
    }

    return payload
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> createJobDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    final normalizedBody = (body ?? '').trim();
    final path = ApiConstants.dealReviewsByDeal
        .replaceFirst('{dealType}', 'job')
        .replaceFirst('{dealId}', dealId);

    final response = await dioClient.dio.post<dynamic>(
      path,
      data: <String, dynamic>{
        'rating': rating,
        if (normalizedBody.isNotEmpty) 'body': normalizedBody,
      },
    );

    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.unknown,
      message:
          'Unexpected deal review payload type: ${response.data.runtimeType}',
    );
  }
}

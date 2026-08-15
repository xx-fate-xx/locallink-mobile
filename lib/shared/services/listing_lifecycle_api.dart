import 'package:dio/dio.dart';
import 'package:locallink/core/network/dio_client.dart';

class ListingLifecycleApi {
  ListingLifecycleApi({required DioClient dioClient}) : _dioClient = dioClient;

  final DioClient _dioClient;

  Future<void> setPublicationStatus({
    required String type,
    required String id,
    required String status,
  }) async {
    await _dioClient.dio.patch(
      '/listings/$type/$id/publication',
      data: {'status': status},
    );
  }

  Future<void> requestLiveTracking({
    required String type,
    required String id,
  }) async {
    await _dioClient.dio.post('/listings/$type/$id/request-live-tracking');
  }

  Future<void> deleteListing({
    required String type,
    required String id,
  }) async {
    await _dioClient.dio.delete('/listings/$type/$id');
  }

  Future<List<Map<String, dynamic>>> fetchMyListings() async {
    final response = await _dioClient.dio.get<dynamic>('/users/me/listings');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> fetchUserListings(String userId) async {
    final response =
        await _dioClient.dio.get<dynamic>('/users/$userId/listings');
    return _unwrapList(response.data);
  }

  Future<List<Map<String, dynamic>>> fetchMyListingHistory() async {
    final response =
        await _dioClient.dio.get<dynamic>('/users/me/listing-history');
    return _unwrapList(response.data);
  }

  List<Map<String, dynamic>> _unwrapList(dynamic data) {
    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    return const [];
  }

  String messageFromError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
    }
    return error.toString();
  }
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/repositories/currency_repository.dart';

class CurrencyRepositoryImpl implements CurrencyRepository {
  final DioClient _dioClient;
  final SharedPreferences _prefs;

  static const String _ratesCacheKey = 'currency_rates_cache';
  static const String _ratesTimeKey = 'currency_rates_timestamp';

  CurrencyRepositoryImpl(this._dioClient, this._prefs);

  @override
  Future<Map<String, double>> getRates() async {
    final cachedTimestamp = _prefs.getInt(_ratesTimeKey);
    final cachedRatesStr = _prefs.getString(_ratesCacheKey);

    if (cachedTimestamp != null && cachedRatesStr != null) {
      final cacheAge = DateTime.now().millisecondsSinceEpoch - cachedTimestamp;
      if (cacheAge < const Duration(hours: 1).inMilliseconds) {
        try {
          final Map<String, dynamic> decoded = jsonDecode(cachedRatesStr);
          return decoded.map((key, value) => MapEntry(key, (value as num).toDouble()));
        } catch (e) {
          // Ignore cache corruption, fetch from network
        }
      }
    }

    try {
      final dio = _dioClient.dio;
      final response = await dio.get('https://open.er-api.com/v6/latest/USD');
      final data = response.data as Map<String, dynamic>;
      final rates = data['rates'] as Map<String, dynamic>;

      final convertedRates = rates.map((key, value) => MapEntry(key, (value as num).toDouble()));

      await _prefs.setString(_ratesCacheKey, jsonEncode(convertedRates));
      await _prefs.setInt(_ratesTimeKey, DateTime.now().millisecondsSinceEpoch);

      return convertedRates;
    } catch (e) {
      // If network fails, return cached rates even if expired
      if (cachedRatesStr != null) {
        try {
          final Map<String, dynamic> decoded = jsonDecode(cachedRatesStr);
          return decoded.map((key, value) => MapEntry(key, (value as num).toDouble()));
        } catch (_) {}
      }
      
      // Default fallback exchange rates if all fails
      return {'USD': 1.0, 'UZS': 12800.0, 'RUB': 92.0};
    }
  }
}

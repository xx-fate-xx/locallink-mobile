import 'package:locallink/core/constants/storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class NotificationsLocalDataSource {
  Future<void> saveToken(String token);
  Future<String?> getToken();
  Future<void> clearToken();
}

class NotificationsLocalDataSourceImpl implements NotificationsLocalDataSource {
  final SharedPreferences prefs;

  const NotificationsLocalDataSourceImpl(this.prefs);

  @override
  Future<void> saveToken(String token) async {
    await prefs.setString(StorageKeys.deviceToken, token);
  }

  @override
  Future<String?> getToken() async {
    return prefs.getString(StorageKeys.deviceToken);
  }

  @override
  Future<void> clearToken() async {
    await prefs.remove(StorageKeys.deviceToken);
  }
}


import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../constants/storage_keys.dart';

/// Provides a stable, permanent device identifier (UUID v4).
///
/// The ID is generated once on first use and stored in SharedPreferences.
/// It survives app restarts and is used to identify guest users in the
/// support chat without requiring authentication.
class DeviceIdService {
  final SharedPreferences _prefs;

  DeviceIdService(this._prefs);

  /// Returns the device ID, creating and persisting one if needed.
  String get id {
    final existing = _prefs.getString(StorageKeys.deviceId);
    if (existing != null && existing.isNotEmpty) return existing;

    final newId = const Uuid().v4();
    _prefs.setString(StorageKeys.deviceId, newId);
    return newId;
  }
}

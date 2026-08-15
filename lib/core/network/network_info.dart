import 'package:connectivity_plus/connectivity_plus.dart';

/// Класс для проверки наличия интернет-соединения
class NetworkInfo {
  final Connectivity connectivity;

  NetworkInfo(this.connectivity);

  /// Проверка наличия подключения к интернету
  Future<bool> get isConnected async {
    final results = await connectivity.checkConnectivity();
    return results.contains(ConnectivityResult.mobile) ||
        results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
  }

  /// Stream изменений состояния подключения
  Stream<bool> get onConnectivityChanged {
    return connectivity.onConnectivityChanged.map((results) {
      return results.contains(ConnectivityResult.mobile) ||
          results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    });
  }

  /// Получить тип подключения
  Future<ConnectionType> get connectionType async {
    final results = await connectivity.checkConnectivity();

    if (results.contains(ConnectivityResult.mobile)) {
      return ConnectionType.mobile;
    } else if (results.contains(ConnectivityResult.wifi)) {
      return ConnectionType.wifi;
    } else if (results.contains(ConnectivityResult.ethernet)) {
      return ConnectionType.ethernet;
    } else {
      return ConnectionType.none;
    }
  }
}

/// Тип подключения
enum ConnectionType {
  mobile,
  wifi,
  ethernet,
  none,
}

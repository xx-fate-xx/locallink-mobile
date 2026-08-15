import Flutter
import GoogleMaps
import UIKit
import YandexMapsMobile

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let googleMapsApiKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String,
       !googleMapsApiKey.isEmpty {
      GMSServices.provideAPIKey(googleMapsApiKey)
    }

    if let yandexMapKitApiKey = Bundle.main.object(forInfoDictionaryKey: "YandexMapKitApiKey") as? String,
       !yandexMapKitApiKey.isEmpty {
      YMKMapKit.setApiKey(yandexMapKitApiKey)
    }

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Khoá Google Maps lấy từ ios/Flutter/Secrets.xcconfig (không đưa vào git) qua Info.plist.
  private lazy var mapsKey: String? = {
    guard let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String else { return nil }
    let trimmed = key.trimmingCharacters(in: .whitespaces)
    return trimmed.isEmpty || trimmed.hasPrefix("$(") ? nil : trimmed
  }()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let key = mapsKey { GMSServices.provideAPIKey(key) }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Màn Bản đồ hỏi trước khi tạo Google Maps: thiếu khoá thì báo rõ, không tạo bản đồ (iOS sẽ dừng app).
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PcttConfig") else { return }
    let channel = FlutterMethodChannel(name: "pcttcuongloi/config", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "hasMapsKey" {
        result(self?.mapsKey != nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

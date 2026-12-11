import AudioToolbox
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
    // Âm báo và rung của cảnh báo vùng nguy hiểm (chỉ khi app đang mở). Dart giới hạn 60 giây rồi gọi "stop".
    let alarm = FlutterMethodChannel(name: "pcttcuongloi/bao-dong", binaryMessenger: registrar.messenger())
    alarm.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        let loop = (call.arguments as? [String: Any])?["lap"] as? Bool ?? false
        self?.startAlarm(loop: loop)
        result(nil)
      case "stop":
        self?.stopAlarm()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private var alarmTimer: Timer?

  /// loop: tiếng báo và rung lặp mỗi 2 giây (màn khẩn); không thì một lần.
  private func startAlarm(loop: Bool) {
    stopAlarm()
    let ring = {
      AudioServicesPlayAlertSound(SystemSoundID(1005))
      AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }
    ring()
    if loop {
      alarmTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in ring() }
    }
  }

  private func stopAlarm() {
    alarmTimer?.invalidate()
    alarmTimer = nil
  }
}

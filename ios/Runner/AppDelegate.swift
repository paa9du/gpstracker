import Flutter
import UIKit

/**
 * AppDelegate registers the "com.example.gps_tracking/battery" MethodChannel
 * inside didInitializeImplicitFlutterEngine so Flutter can read battery info
 * without any third-party packages.
 *
 * Methods:
 *   getBatteryLevel  → Int    (0–100; error on simulator)
 *   getBatteryState  → String ("charging" | "discharging")
 */
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        // Register all Flutter plugins first.
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

        // ── Battery platform channel ──────────────────────────────────────
        let batteryChannel = FlutterMethodChannel(
            name: "com.example.gps_tracking/battery",
            binaryMessenger: engineBridge.applicationRegistrar.messenger()
        )

        batteryChannel.setMethodCallHandler { (call, result) in
            switch call.method {

            case "getBatteryLevel":
                UIDevice.current.isBatteryMonitoringEnabled = true
                let level = UIDevice.current.batteryLevel
                if level < 0 {
                    // -1 is returned on the iOS Simulator
                    result(FlutterError(
                        code: "UNAVAILABLE",
                        message: "Battery level is not available on this device/simulator.",
                        details: nil
                    ))
                } else {
                    // batteryLevel is Float in [0.0, 1.0] → convert to 0–100
                    result(Int(level * 100))
                }

            case "getBatteryState":
                UIDevice.current.isBatteryMonitoringEnabled = true
                switch UIDevice.current.batteryState {
                case .charging, .full:
                    result("charging")
                case .unplugged, .unknown:
                    result("discharging")
                @unknown default:
                    result("discharging")
                }

            default:
                result(FlutterMethodNotImplemented)
            }
        }
        // ─────────────────────────────────────────────────────────────────
    }
}

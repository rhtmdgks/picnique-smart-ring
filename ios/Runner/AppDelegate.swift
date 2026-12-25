import Flutter
import UserNotifications
import UIKit
import BackgroundTasks
import CoreBluetooth

/// Dart-only BLE companion — native keepalive/pending queue stubs (no OEM SDK).
private final class RingHealthEventStreamHandler: NSObject, FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    nil
  }
}

/// Reads platform readiness only; RWFit remains the sole scanner.
private final class RwfitBluetoothReadiness: NSObject, CBCentralManagerDelegate {
  private lazy var central = CBCentralManager(
    delegate: self, queue: nil,
    options: [CBCentralManagerOptionShowPowerAlertKey: false]
  )

  func centralManagerDidUpdateState(_ central: CBCentralManager) {}

  func currentState() -> String {
    switch central.state {
    case .poweredOn: return "on"
    case .poweredOff: return "off"
    case .unauthorized: return "unauthorized"
    case .unsupported: return "unsupported"
    case .resetting: return "resetting"
    case .unknown: return "unknown"
    @unknown default: return "unknown"
    }
  }
}

/// Flutter has no Reduce Transparency flag in MediaQuery on the supported SDK.
private final class TransparencyPreference: NSObject, FlutterStreamHandler {
  private var observer: NSObjectProtocol?
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    removeObserver()
    observer = NotificationCenter.default.addObserver(
      forName: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      object: nil, queue: .main
    ) { _ in events(UIAccessibility.isReduceTransparencyEnabled) }
    events(UIAccessibility.isReduceTransparencyEnabled)
    return nil
  }
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    removeObserver()
    return nil
  }
  private func removeObserver() {
    if let observer = observer { NotificationCenter.default.removeObserver(observer) }
    observer = nil
  }
  deinit { removeObserver() }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var backendChannel: FlutterMethodChannel?
  private var selectedBackend: String?
  private let rwfitBluetooth = RwfitBluetoothReadiness()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: "kr.picnique.smartring.ring-sync",
      using: nil
    ) { task in
      task.setTaskCompleted(success: true)
    }
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    RingAppleHealth().register(messenger)
    FlutterEventChannel(name: "picnique/accessibility/transparency", binaryMessenger: messenger)
      .setStreamHandler(TransparencyPreference())
    // Dart owns backend initialization; the retired IosBleBridge stays disabled.
    backendChannel = FlutterMethodChannel(name: "picnique/backend", binaryMessenger: messenger)
    backendChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "backend_unavailable", message: "Application delegate unavailable", details: nil))
        return
      }
      if call.method == "diagnosticDirectories" || call.method == "shareDiagnosticFiles" {
        self.handleDiagnostics(call, result)
        return
      }
      if call.method == "rwfitOtaAvailable" {
        // Link capability, not a claim that this ring or firmware is eligible.
        #if canImport(iOSMcuManagerLibrary)
        result(self.selectedBackend == "rwfit" && NSClassFromString("DHNordicOtaManager") != nil)
        #else
        result(false)
        #endif
        return
      }
      if call.method == "rwfitBluetoothState", self.selectedBackend == "rwfit" {
        result(self.rwfitBluetooth.currentState())
        return
      }
      guard call.method == "selectBackend" else { result(FlutterMethodNotImplemented); return }
      guard let args = call.arguments as? [String: Any],
            let backend = args["backend"] as? String,
            backend == "qring" || backend == "rwfit" else {
        result(FlutterError(code: "invalid_backend", message: "Unknown BLE backend", details: nil)); return
      }
      if let selected = self.selectedBackend, selected != backend {
        result(FlutterError(code: "backend_locked", message: "Restart to change BLE backend", details: nil)); return
      }
      self.selectedBackend = backend
      result(true)
    }
    let bgChannel = FlutterMethodChannel(
      name: "com.example.picnique_ring/background_keepalive",
      binaryMessenger: messenger
    )
    bgChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "startBackgroundKeepalive", "stopBackgroundKeepalive", "clearPendingHealthRecords":
        result(true)
      case "fetchPendingHealthSnapshot":
        result(["records": [], "fetchedLineCount": 0])
      case "fetchPendingHealthRecords":
        result([])
      case "replacePendingHealthRecords":
        result(true)
      case "collectPendingHealthNow":
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // Charging Live Activity — Dart BLE path does not create IosBleBridge,
    // so register this channel on the Flutter engine directly.
    let chargingChannel = FlutterMethodChannel(
      name: "com.example.picnique_ring/charging_live_activity",
      binaryMessenger: messenger
    )
    chargingChannel.setMethodCallHandler { call, result in
      guard call.method == "syncChargingActivity" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      let isCharging = args?["isCharging"] as? Bool ?? false
      let battery = args?["battery"] as? Int
      let isConnected = args?["isConnected"] as? Bool ?? false
      let ringName = args?["ringName"] as? String ?? "스마트링"
      if #available(iOS 16.2, *) {
        if !isCharging || !isConnected {
          RingChargingLiveActivityManager.endAll()
          result(true)
          return
        }
        guard let battery, (0...100).contains(battery) else {
          result(false)
          return
        }
        RingChargingLiveActivityManager.sync(
          isCharging: true,
          battery: battery,
          isConnected: isConnected,
          ringName: ringName
        )
        result(true)
      } else {
        result(false)
      }
    }

    let healthEvents = FlutterEventChannel(
      name: "com.example.picnique_ring/health_events",
      binaryMessenger: messenger
    )
    healthEvents.setStreamHandler(RingHealthEventStreamHandler())
  }
}

private extension AppDelegate {
  func handleDiagnostics(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    do {
      let fm = FileManager.default
      let cache = try fm.url(for: .cachesDirectory, in: .userDomainMask,
                             appropriateFor: nil, create: true).appendingPathComponent("picnique_diagnostics")
      if call.method == "diagnosticDirectories" {
        var logs = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                              appropriateFor: nil, create: true).appendingPathComponent("picnique_diagnostics")
        try fm.createDirectory(at: logs, withIntermediateDirectories: true,
                               attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try logs.setResourceValues(flags)
        result(["logs": logs.path, "export": cache.path])
        return
      }
      guard let names = call.arguments as? [String], (1...30).contains(names.count),
            let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .first(where: { $0.activationState == .foregroundActive }),
            let host = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController,
            host.presentedViewController == nil else { throw CocoaError(.fileReadUnknown) }
      let files = try names.map { name -> URL in
        let file = cache.appendingPathComponent(name)
        guard name.range(of: #"^Picnique-[0-9]{4}-[0-9]{2}-[0-9]{2}\.txt$"#, options: .regularExpression) != nil,
              file.resolvingSymlinksInPath().deletingLastPathComponent().path == cache.resolvingSymlinksInPath().path,
              fm.isReadableFile(atPath: file.path) else { throw CocoaError(.fileReadUnknown) }
        return file
      }
      let sheet = UIActivityViewController(activityItems: files, applicationActivities: nil)
      if let pop = sheet.popoverPresentationController {
        pop.sourceView = host.view
        pop.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
        pop.permittedArrowDirections = []
      }
      host.present(sheet, animated: true) { result(true) }
    } catch {
      result(FlutterError(code: "diagnostics_unavailable", message: nil, details: nil))
    }
  }
}

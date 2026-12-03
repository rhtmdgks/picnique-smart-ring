import Flutter
import HealthKit

/// On-demand, write-only bridge. Never queries Health, never sends ring identifiers or data to a server.
final class RingAppleHealth {
  private let store = HKHealthStore()
  private let kinds: [String: HKQuantityTypeIdentifier] = ["hr": .heartRate, "bo": .oxygenSaturation]
  private func types() -> [String: HKQuantityType] {
    kinds.compactMapValues { HKObjectType.quantityType(forIdentifier: $0) }
  }
  private func status() -> [String: Any] {
    let available = HKHealthStore.isHealthDataAvailable()
    var fields: [String: Any] = ["available": available]
    for (key, type) in types() where available {
      switch store.authorizationStatus(for: type) {
      case .sharingAuthorized: fields[key] = "authorized"
      case .sharingDenied: fields[key] = "denied"
      default: fields[key] = "unknown"
      }
    }
    return fields
  }
  func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "picnique/apple_health", binaryMessenger: messenger)
    channel.setMethodCallHandler { [self] call, reply in
      if call.method == "status" { reply(status()); return }
      guard HKHealthStore.isHealthDataAvailable() else { reply(FlutterError(code: "unavailable", message: nil, details: nil)); return }
      switch call.method {
      case "authorize":
        store.requestAuthorization(toShare: Set(types().values.map { $0 as HKSampleType }), read: []) { success, error in
          DispatchQueue.main.async {
            guard success, error == nil else { reply(FlutterError(code: "authorization_failed", message: nil, details: nil)); return }
            reply(self.status())
          }
        }
      case "export":
        guard let rows = call.arguments as? [[String: Any]], rows.count <= 2 else {
          reply(FlutterError(code: "invalid_samples", message: nil, details: nil)); return
        }
        var samples: [HKSample] = []
        var seen: Set<String> = []
        for row in rows {
          guard let key = row["kind"] as? String, seen.insert(key).inserted, let type = types()[key],
                let value = row["value"] as? Int, let epoch = row["seconds"] as? Int,
                epoch > 0, Double(epoch) <= Date().timeIntervalSince1970,
                let id = row["syncId"] as? String, id.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil,
                value > 0, value <= (key == "bo" ? 100 : 300) else {
            reply(FlutterError(code: "invalid_sample", message: nil, details: nil)); return
          }
          guard store.authorizationStatus(for: type) == .sharingAuthorized else {
            reply(FlutterError(code: "access_changed", message: nil, details: nil)); return
          }
          let when = Date(timeIntervalSince1970: Double(epoch))
          let quantity = key == "hr"
            ? HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: Double(value))
            : HKQuantity(unit: .percent(), doubleValue: Double(value) / 100.0)
          samples.append(HKQuantitySample(type: type, quantity: quantity, start: when, end: when,
            metadata: [HKMetadataKeySyncIdentifier: "picnique.v1." + id, HKMetadataKeySyncVersion: 1]))
        }
        guard !samples.isEmpty else { reply(false); return }
        store.save(samples) { saved, error in
          DispatchQueue.main.async {
            if saved && error == nil { reply(true) }
            else { reply(FlutterError(code: "save_failed", message: nil, details: nil)) }
          }
        }
      default: reply(FlutterMethodNotImplemented)
      }
    }
  }
}

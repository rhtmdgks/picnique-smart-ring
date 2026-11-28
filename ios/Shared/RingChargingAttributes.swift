import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct RingChargingAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var battery: Int
    var isCharging: Bool
    /// Epoch seconds when charging session started (device local).
    var startedAtEpoch: Double
    var isConnected: Bool
  }

  var ringName: String
}

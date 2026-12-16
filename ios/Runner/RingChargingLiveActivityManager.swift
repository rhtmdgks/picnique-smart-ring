import ActivityKit
import Foundation

@available(iOS 16.2, *)
enum RingChargingLiveActivityManager {
  @MainActor private static var currentActivity: Activity<RingChargingAttributes>?
  @MainActor private static var pending: Task<Void, Never>?

  static func sync(
    isCharging: Bool,
    battery: Int,
    isConnected: Bool = true,
    ringName: String = "스마트링"
  ) {
    if !isCharging || !isConnected {
      endAll()
      return
    }
    guard (0...100).contains(battery) else { return }
    DispatchQueue.main.async {
      enqueue {
        await startOrUpdate(battery: battery, ringName: ringName)
      }
    }
  }

  static func endAll() {
    DispatchQueue.main.async {
      enqueue { await endAllNow() }
    }
  }

  @MainActor private static func enqueue(_ operation: @escaping @MainActor () async -> Void) {
    let prior = pending
    pending = Task { @MainActor in
      await prior?.value
      await operation()
    }
  }

  @MainActor private static func usable(_ activity: Activity<RingChargingAttributes>) -> Bool {
    activity.activityState == .active || activity.activityState == .stale
  }

  @MainActor private static func startOrUpdate(battery: Int, ringName: String) async {
    let candidates = ([currentActivity].compactMap { $0 } +
      Activity<RingChargingAttributes>.activities)
    let existing = candidates.first(where: usable)
    let state = RingChargingAttributes.ContentState(
      battery: battery,
      isCharging: true,
      startedAtEpoch: existing?.content.state.startedAtEpoch ?? Date().timeIntervalSince1970,
      isConnected: true
    )
    let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(15 * 60))
    if let existing = existing {
      currentActivity = existing
      await existing.update(content)
      return
    }

    currentActivity = nil
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      currentActivity = try Activity.request(
        attributes: RingChargingAttributes(ringName: ringName),
        content: content,
        pushType: nil
      )
    } catch {
      NSLog("[RingChargingLiveActivity] start unavailable")
    }
  }

  @MainActor private static func endAllNow() async {
    let activities = ([currentActivity].compactMap { $0 } +
      Activity<RingChargingAttributes>.activities)
    currentActivity = nil
    var seen = Set<String>()
    for activity in activities where seen.insert(activity.id).inserted && usable(activity) {
      let finalState = RingChargingAttributes.ContentState(
        battery: activity.content.state.battery,
        isCharging: false,
        startedAtEpoch: activity.content.state.startedAtEpoch,
        isConnected: false
      )
      await activity.end(
        ActivityContent(state: finalState, staleDate: nil),
        dismissalPolicy: .immediate
      )
    }
  }
}

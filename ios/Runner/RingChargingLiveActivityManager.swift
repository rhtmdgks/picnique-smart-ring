import ActivityKit
import Foundation

@available(iOS 16.2, *)
enum RingChargingLiveActivityManager {
  private static var currentActivity: Activity<RingChargingAttributes>?
  private static var sessionStartedAt: Date?

  static func sync(
    isCharging: Bool,
    battery: Int,
    isConnected: Bool = true,
    ringName: String = "스마트링"
  ) {
    if isCharging {
      startOrUpdate(
        battery: battery,
        isConnected: isConnected,
        ringName: ringName
      )
    } else {
      endAll()
    }
  }

  private static func startOrUpdate(
    battery: Int,
    isConnected: Bool,
    ringName: String
  ) {
    if sessionStartedAt == nil {
      sessionStartedAt = Date()
    }
    let started = sessionStartedAt ?? Date()
    let state = RingChargingAttributes.ContentState(
      battery: max(0, min(100, battery)),
      isCharging: true,
      startedAtEpoch: started.timeIntervalSince1970,
      isConnected: isConnected
    )

    if let activity = currentActivity {
      Task {
        await activity.update(
          ActivityContent(state: state, staleDate: Date().addingTimeInterval(15 * 60))
        )
      }
      return
    }

    // Reattach if process restarted while Live Activity still alive.
    if let existing = Activity<RingChargingAttributes>.activities.first {
      currentActivity = existing
      Task {
        await existing.update(
          ActivityContent(state: state, staleDate: Date().addingTimeInterval(15 * 60))
        )
      }
      return
    }

    let auth = ActivityAuthorizationInfo()
    guard auth.areActivitiesEnabled else {
      NSLog("[RingChargingLiveActivity] activities disabled by user/system")
      return
    }

    let attributes = RingChargingAttributes(ringName: ringName)
    do {
      let activity = try Activity.request(
        attributes: attributes,
        content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(15 * 60)),
        pushType: nil
      )
      currentActivity = activity
      NSLog("[RingChargingLiveActivity] started id=\(activity.id)")
    } catch {
      NSLog("[RingChargingLiveActivity] request failed: \(error.localizedDescription)")
    }
  }

  static func endAll() {
    sessionStartedAt = nil
    let activities = Activity<RingChargingAttributes>.activities
    guard !activities.isEmpty || currentActivity != nil else { return }

    let targets = activities.isEmpty
      ? (currentActivity.map { [$0] } ?? [])
      : Array(activities)

    for activity in targets {
      let finalState = RingChargingAttributes.ContentState(
        battery: activity.content.state.battery,
        isCharging: false,
        startedAtEpoch: activity.content.state.startedAtEpoch,
        isConnected: activity.content.state.isConnected
      )
      Task {
        await activity.end(
          ActivityContent(state: finalState, staleDate: nil),
          dismissalPolicy: .after(.now + 2)
        )
      }
    }
    currentActivity = nil
  }
}

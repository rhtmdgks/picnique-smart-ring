import ActivityKit
import SwiftUI
import WidgetKit

@available(iOS 16.2, *)
struct RingChargingLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: RingChargingAttributes.self) { context in
      lockScreenView(context: context)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "bolt.circle.fill")
            .foregroundColor(.green)
            .font(.title2)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text("\(context.state.battery)%")
            .font(.title2)
            .bold()
            .monospacedDigit()
        }
        DynamicIslandExpandedRegion(.center) {
          Text(context.isStale ? "상태 확인 필요" : "충전 중")
            .font(.headline)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(elapsedText(context.state.startedAtEpoch))
            Spacer()
            Text(context.isStale ? "마지막 확인 수치" : (context.state.isConnected ? "연결됨" : "연결 끊김"))
              .foregroundColor(context.state.isConnected ? Color.secondary : Color.orange)
          }
          .font(.caption)
        }
      } compactLeading: {
        Image(systemName: "bolt.fill")
          .foregroundColor(.green)
      } compactTrailing: {
        Text("\(context.state.battery)%")
          .font(.caption2)
          .monospacedDigit()
      } minimal: {
        Image(systemName: "bolt.fill")
          .foregroundColor(.green)
      }
      .keylineTint(.green)
    }
  }

  @ViewBuilder
  private func lockScreenView(
    context: ActivityViewContext<RingChargingAttributes>
  ) -> some View {
    HStack(spacing: 12) {
      ZStack {
        Circle()
          .fill(Color.green.opacity(0.18))
          .frame(width: 40, height: 40)
        Image(systemName: "bolt.fill")
          .foregroundColor(.green)
          .font(.system(size: 18, weight: .semibold))
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(context.attributes.ringName)
          .font(.caption)
          .foregroundColor(.secondary)
        Text(context.isStale ? "마지막 확인 · \(context.state.battery)%" : "충전 중 · \(context.state.battery)%")
          .font(.headline)
        HStack(spacing: 8) {
          Label(elapsedText(context.state.startedAtEpoch), systemImage: "clock")
          Label(
            context.isStale ? "업데이트 대기" : (context.state.isConnected ? "연결됨" : "끊김"),
            systemImage: context.state.isConnected
              ? "antenna.radiowaves.left.and.right"
              : "antenna.radiowaves.left.and.right.slash"
          )
        }
        .font(.caption2)
        .foregroundColor(.secondary)
      }
      Spacer(minLength: 0)
      ProgressView(value: Double(context.state.battery), total: 100)
        .progressViewStyle(.circular)
        .tint(.green)
        .frame(width: 28, height: 28)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .activityBackgroundTint(Color.black.opacity(0.72))
    .activitySystemActionForegroundColor(.white)
  }

  private func elapsedText(_ startedAtEpoch: Double) -> String {
    let start = Date(timeIntervalSince1970: startedAtEpoch)
    let seconds = max(0, Int(Date().timeIntervalSince(start)))
    let h = seconds / 3600
    let m = (seconds % 3600) / 60
    if h > 0 {
      return String(format: "%d시간 %02d분", h, m)
    }
    return String(format: "%d분", m)
  }
}

@available(iOS 16.2, *)
@main
struct RingChargingWidgetBundle: WidgetBundle {
  var body: some Widget {
    RingChargingLiveActivityWidget()
  }
}

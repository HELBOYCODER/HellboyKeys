import ActivityKit
import SwiftUI
import WidgetKit

/// Persian RTL Live Activity / Dynamic Island shown while HellboyKeys is
/// recording or processing voice. Layout direction is forced RTL so leading
/// and trailing regions mirror for Persian.
struct HellboyVoiceLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HellboyVoiceActivityAttributes.self) { context in
            LockScreenVoiceView(state: context.state)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "fa_IR"))
                .activityBackgroundTint(HellboyTheme.charcoal)
                .activitySystemActionForegroundColor(HellboyTheme.accent)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ExpandedIconView(state: context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ExpandedStatusPill(state: context.state)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text("HellboyKeys")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(HellboyTheme.text)
                        if context.state.phase == .recording {
                            Text(context.state.startedAt, style: .timer)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(HellboyTheme.accentSoft)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.detail)
                        .font(.system(size: 12))
                        .foregroundColor(HellboyTheme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.top, 2)
                }
            } compactLeading: {
                Image(systemName: context.state.phase.symbolName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(HellboyTheme.accent)
            } compactTrailing: {
                if context.state.phase == .recording {
                    Text(context.state.startedAt, style: .timer)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(HellboyTheme.accent)
                        .frame(maxWidth: 44)
                } else {
                    Text(context.state.phase.titleFA)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(HellboyTheme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: 48)
                }
            } minimal: {
                Image(systemName: context.state.phase.symbolName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(HellboyTheme.accent)
            }
            .keylineTint(HellboyTheme.accent)
            .widgetURL(URL(string: "hellboykeys://voice"))
        }
    }
}

// MARK: - Lock Screen / StandBy banner

private struct LockScreenVoiceView: View {
    let state: HellboyVoiceActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(HellboyTheme.accent.opacity(0.18))
                Image(systemName: state.phase.symbolName)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(HellboyTheme.accent)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text("HellboyKeys")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                Text(state.detail)
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 3) {
                Text(state.phase.titleFA)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(HellboyTheme.accent)
                if state.phase == .recording {
                    Text(state.startedAt, style: .timer)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(HellboyTheme.accentSoft)
                }
            }
        }
        .padding(14)
    }
}

// MARK: - Dynamic Island expanded regions

private struct ExpandedIconView: View {
    let state: HellboyVoiceActivityAttributes.ContentState

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(HellboyTheme.accent.opacity(0.16))
            Image(systemName: state.phase.symbolName)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(HellboyTheme.accent)
        }
        .frame(width: 34, height: 34)
        .padding(.leading, 4)
    }
}

private struct ExpandedStatusPill: View {
    let state: HellboyVoiceActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(HellboyTheme.accent)
                .frame(width: 6, height: 6)
            Text(state.phase.titleFA)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(HellboyTheme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(HellboyTheme.accent.opacity(0.14)))
        .padding(.trailing, 4)
    }
}

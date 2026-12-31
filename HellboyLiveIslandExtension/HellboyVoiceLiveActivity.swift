import ActivityKit
import SwiftUI
import WidgetKit

/// HellboyKeys Live Activity / Dynamic Island.
///
/// Design: obsidian charcoal `#111518` surface, hairline orange `#FF7A18`
/// border, one restrained accent moment per state, SF Pro rounded for the mark,
/// monospaced-digit timer, and a multi-bar waveform driven by the host app's
/// microphone level. No gradients or glow — sharp Apple-native proportions
/// on an 8pt rhythm. All colour pairs meet WCAG 2.2 AA on charcoal
/// (text 17:1, muted 9.2:1, accent 7.0:1, success 11.7:1, danger 8.0:1).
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
                    HellboyIconTile(phase: context.state.phase, size: 34)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    HellboyStatusBadge(state: context.state)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 1) {
                        Text("HellboyKeys")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundColor(HellboyTheme.text)
                        Text(context.state.detail)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(HellboyTheme.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HellboyActivityFooter(state: context.state)
                        .padding(.top, 2)
                }
            } compactLeading: {
                HellboyCompactGlyph(phase: context.state.phase)
            } compactTrailing: {
                if context.state.phase == .recording {
                    Text(context.state.startedAt, style: .timer)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(HellboyTheme.accent)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 46)
                } else {
                    HellboyCompactStatusText(phase: context.state.phase)
                        .frame(maxWidth: 50)
                }
            } minimal: {
                HellboyMinimalGlyph(phase: context.state.phase)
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                HellboyIconTile(phase: state.phase, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text("HellboyKeys")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundColor(HellboyTheme.text)
                    Text(state.detail)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(HellboyTheme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 8)

                trailingColumn
            }

            HStack(spacing: 10) {
                HellboyWaveform(level: state.level, phase: state.phase, barCount: 14, maxHeight: 22, barWidth: 3)
                Spacer(minLength: 6)
                Text(state.phase.titleFA)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(phaseTint)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(HellboyTheme.charcoal)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(HellboyTheme.accent.opacity(0.30), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private var trailingColumn: some View {
        if state.phase == .recording {
            VStack(alignment: .trailing, spacing: 2) {
                Text(state.startedAt, style: .timer)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(HellboyTheme.accent)
                    .frame(maxWidth: 68, alignment: .trailing)
                Text("زنده")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(HellboyTheme.textMuted)
            }
        } else {
            HellboyStatusBadge(state: state)
        }
    }

    private var phaseTint: Color {
        switch state.phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        default: return HellboyTheme.accent
        }
    }
}

// MARK: - Dynamic Island expanded footer

private struct HellboyActivityFooter: View {
    let state: HellboyVoiceActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 10) {
            if state.phase == .recording {
                HellboyWaveform(level: state.level, phase: state.phase, barCount: 11, maxHeight: 18, barWidth: 3)
                Spacer(minLength: 4)
                Text(state.startedAt, style: .timer)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(HellboyTheme.accent)
                    .frame(maxWidth: 56, alignment: .trailing)
            } else if state.phase == .transcribing {
                HellboyWaveform(level: 0, phase: .transcribing, barCount: 11, maxHeight: 18, barWidth: 3)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Image(systemName: "waveform")
                        .font(.system(size: 11, weight: .bold))
                    Text("tinyasr")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                }
                .foregroundColor(HellboyTheme.accentSoft)
            } else {
                Text(state.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(state.phase == .unavailable ? HellboyTheme.danger : HellboyTheme.success)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Image(systemName: state.phase.symbolName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(state.phase == .unavailable ? HellboyTheme.danger : HellboyTheme.success)
            }
        }
    }
}

// MARK: - Shared pieces

private struct HellboyIconTile: View {
    let phase: HellboyVoicePhase
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(HellboyTheme.accent.opacity(0.16))
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .stroke(tint.opacity(0.55), lineWidth: 1)
            Image(systemName: phase.symbolName)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(tint)
        }
        .frame(width: size, height: size)
    }

    private var tint: Color {
        switch phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        default: return HellboyTheme.accent
        }
    }
}

private struct HellboyStatusBadge: View {
    let state: HellboyVoiceActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 5) {
            if state.phase == .transcribing {
                Image(systemName: "waveform")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(HellboyTheme.accentSoft)
            } else {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
            }
            Text(shortLabel)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule(style: .continuous).fill(tint.opacity(0.14)))
    }

    private var shortLabel: String {
        switch state.phase {
        case .recording: return "ضبط"
        case .transcribing: return "تبدیل"
        case .ready: return "آماده"
        case .unavailable: return "خطا"
        }
    }

    private var tint: Color {
        switch state.phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        case .transcribing: return HellboyTheme.accentSoft
        default: return HellboyTheme.accent
        }
    }
}

/// Multi-bar live waveform. Bar heights are deterministic per index (a fixed
/// organic envelope) and scale with the host's normalized mic level while
/// recording. The middle two bars carry the accent; the rest sit at 55% so the
/// silhouette reads as a sharp Hellboy level meter, not a glow.
private struct HellboyWaveform: View {
    let level: Double
    let phase: HellboyVoicePhase
    let barCount: Int
    let maxHeight: CGFloat
    let barWidth: CGFloat

    private let envelope: [CGFloat] = [0.32, 0.55, 0.82, 0.48, 1.0, 0.66, 0.9, 0.42, 0.74, 0.58, 0.36]

    var body: some View {
        HStack(alignment: .center, spacing: barWidth) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(color(index: index))
                    .frame(width: barWidth, height: height(index: index))
            }
        }
        .frame(height: maxHeight, alignment: .center)
    }

    private func height(index: Int) -> CGFloat {
        let factor = envelope[index % envelope.count]
        switch phase {
        case .recording:
            let energy = CGFloat(min(max(level, 0.06), 1.0))
            return max(4, maxHeight * (0.16 + 0.84 * energy * factor))
        case .transcribing:
            // Calm, shorter "thinking" envelope.
            return max(4, maxHeight * (0.18 + 0.34 * factor))
        case .ready:
            return max(3, maxHeight * (0.14 + 0.16 * factor))
        case .unavailable:
            return 3
        }
    }

    private func color(index: Int) -> Color {
        switch phase {
        case .unavailable:
            return HellboyTheme.danger.opacity(0.55)
        case .ready:
            return HellboyTheme.success.opacity(0.7)
        case .transcribing:
            let mid = abs(index - (barCount / 2))
            return mid <= 1 ? HellboyTheme.accentSoft : HellboyTheme.accent.opacity(0.45)
        case .recording:
            let mid = abs(index - (barCount / 2))
            return mid <= 1 ? HellboyTheme.accent : HellboyTheme.accent.opacity(0.55)
        }
    }
}

private struct HellboyCompactGlyph: View {
    let phase: HellboyVoicePhase

    var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.16))
                .frame(width: 22, height: 22)
            Image(systemName: phase.symbolName)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(tint)
        }
    }

    private var tint: Color {
        switch phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        default: return HellboyTheme.accent
        }
    }
}

private struct HellboyCompactStatusText: View {
    let phase: HellboyVoicePhase

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var label: String {
        switch phase {
        case .recording: return "ضبط"
        case .transcribing: return "تبدیل"
        case .ready: return "آماده"
        case .unavailable: return "خطا"
        }
    }

    private var tint: Color {
        switch phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        case .transcribing: return HellboyTheme.accentSoft
        default: return HellboyTheme.accent
        }
    }
}

/// Crisp single-ring minimal glyph: an orange ring with a centred recording dot.
private struct HellboyMinimalGlyph: View {
    let phase: HellboyVoicePhase

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.65), lineWidth: 1.5)
                .frame(width: 15, height: 15)
            Image(systemName: phase == .recording ? "circle.fill" : phase.symbolName)
                .font(.system(size: phase == .recording ? 5 : 8, weight: .bold))
                .foregroundColor(tint)
        }
    }

    private var tint: Color {
        switch phase {
        case .unavailable: return HellboyTheme.danger
        case .ready: return HellboyTheme.success
        default: return HellboyTheme.accent
        }
    }
}

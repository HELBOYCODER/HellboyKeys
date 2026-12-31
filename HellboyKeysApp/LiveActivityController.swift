import ActivityKit
import Foundation

/// Starts, updates and ends the HellboyKeys Live Activity / Dynamic Island
/// while the host app is recording or processing voice.
///
/// Lifecycle contract:
/// - `startRecording` ends any stale activity from a previous session and
///   requests a fresh `.recording` activity (or resets the existing one).
/// - While recording, `updateLevel` refreshes `level` and the `staleDate` so the
///   activity never looks stale during a long dictation.
/// - `.transcribing` → `.ready`/`.unavailable` are terminal states; `finish`
///   shows them briefly and then ends the activity.
/// - `end()` is idempotent and called on stop/cancel too.
@MainActor
final class HellboyLiveActivityController {
    private var activity: Activity<HellboyVoiceActivityAttributes>?
    private let authorization = ActivityAuthorizationInfo()

    var isEnabled: Bool {
        authorization.areActivitiesEnabled
    }

    func startRecording(language: String) {
        guard authorization.areActivitiesEnabled else { return }

        let currentID = activity?.id
        for stale in Activity<HellboyVoiceActivityAttributes>.activities where stale.id != currentID {
            Task { await stale.end(nil, dismissalPolicy: .immediate) }
        }

        let startedAt = Date()
        if activity != nil {
            update(phase: .recording, detail: "در حال شنیدن…", startedAt: startedAt, level: 0)
            return
        }

        let attributes = HellboyVoiceActivityAttributes(language: language)
        let state = HellboyVoiceActivityAttributes.ContentState(
            phase: .recording,
            detail: "در حال شنیدن…",
            startedAt: startedAt,
            level: 0
        )
        do {
            let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(120))
            activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
        } catch {
            activity = nil
        }
    }

    func update(phase: HellboyVoicePhase, detail: String, startedAt: Date? = nil, level: Double? = nil) {
        guard let current = activity else { return }
        let previous = current.content.state
        let state = HellboyVoiceActivityAttributes.ContentState(
            phase: phase,
            detail: detail,
            startedAt: startedAt ?? previous.startedAt,
            level: level ?? (phase == .recording ? previous.level : 0)
        )
        let content = ActivityContent(
            state: state,
            staleDate: Date().addingTimeInterval(phase == .recording ? 120 : 60)
        )
        Task {
            await current.update(content)
        }
    }

    /// Pushes a new microphone level into the live recording activity.
    func updateLevel(_ level: Double) {
        guard let current = activity, current.content.state.phase == .recording else { return }
        update(phase: .recording, detail: current.content.state.detail, level: level)
    }

    /// Shows the terminal state briefly, then dismisses the Live Activity.
    func finish(phase: HellboyVoicePhase, detail: String) {
        guard activity != nil else { return }
        update(phase: phase, detail: detail, level: 0)
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            self.end()
        }
    }

    func end() {
        guard let current = activity else { return }
        activity = nil
        Task {
            await current.end(nil, dismissalPolicy: .immediate)
        }
    }
}

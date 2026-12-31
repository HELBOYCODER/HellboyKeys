import ActivityKit
import Foundation

/// Starts, updates and ends the HellboyKeys Live Activity / Dynamic Island
/// while the host app is recording or processing voice.
@MainActor
final class HellboyLiveActivityController {
    private var activity: Activity<HellboyVoiceActivityAttributes>?
    private let authorization = ActivityAuthorizationInfo()

    var isEnabled: Bool {
        authorization.areActivitiesEnabled
    }

    func startRecording(language: String) {
        guard authorization.areActivitiesEnabled else { return }

        if activity == nil {
            for stale in Activity<HellboyVoiceActivityAttributes>.activities {
                Task { await stale.end(nil, dismissalPolicy: .immediate) }
            }
            let attributes = HellboyVoiceActivityAttributes(language: language)
            let state = HellboyVoiceActivityAttributes.ContentState(
                phase: .recording,
                detail: "در حال شنیدن…",
                startedAt: Date()
            )
            do {
                let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(120))
                activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
            } catch {
                activity = nil
            }
        } else {
            update(phase: .recording, detail: "در حال شنیدن…")
        }
    }

    func update(phase: HellboyVoicePhase, detail: String) {
        guard let current = activity else { return }
        let state = HellboyVoiceActivityAttributes.ContentState(
            phase: phase,
            detail: detail,
            startedAt: current.content.state.startedAt
        )
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(120))
        Task {
            await current.update(content)
        }
    }

    /// Shows the final state briefly, then dismisses the Live Activity.
    func finish(phase: HellboyVoicePhase, detail: String) {
        guard activity != nil else { return }
        update(phase: phase, detail: detail)
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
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

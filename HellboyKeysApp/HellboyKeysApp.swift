import SwiftUI

@main
struct HellboyKeysApp: App {
    @StateObject private var voice = VoiceCoordinator()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(voice)
                .preferredColorScheme(.dark)
                .tint(HellboyTheme.accent)
                .environment(\.layoutDirection, .rightToLeft)
                .onOpenURL { url in
                    guard url.scheme == HellboyFlowIPC.urlScheme else { return }
                    if url.host == "voice" || url.path == "/voice" {
                        voice.startSessionIfNeeded()
                    }
                }
        }
    }
}

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        if hasCompletedOnboarding {
            MainTabView()
        } else {
            OnboardingView {
                hasCompletedOnboarding = true
            }
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("خانه", systemImage: "house.fill")
                }

            LayoutPreviewView()
                .tabItem {
                    Label("پیش‌نمایش", systemImage: "keyboard")
                }

            SettingsView()
                .tabItem {
                    Label("تنظیمات", systemImage: "gearshape.fill")
                }
        }
    }
}

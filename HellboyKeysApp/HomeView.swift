import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var voice: VoiceCoordinator

    var body: some View {
        ZStack {
            HellboyTheme.charcoal.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    sessionCard
                    engineCard
                    lastResultCard
                    howItWorksCard
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HellboyBrandMark(size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text("HellboyKeys")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(HellboyTheme.text)
                Text("کیبورد فارسی و انگلیسی")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.textMuted)            }
            Spacer()
        }
    }

    private var sessionCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("جلسهٔ صوتی")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(HellboyTheme.text)
                    Spacer()
                    HellboyStatusPill(
                        text: sessionPillText,
                        color: sessionPillColor
                    )
                }

                Text(voice.statusText)
                    .font(.system(size: 14))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    voice.toggleSession()
                } label: {
                    Label(
                        voice.sessionActive ? "خاموش کردن جلسهٔ صوتی" : "روشن کردن جلسهٔ صوتی",
                        systemImage: voice.sessionActive ? "stop.fill" : "mic.fill"
                    )
                }
                .buttonStyle(HellboyPrimaryButtonStyle())

                if voice.sessionActive {
                    Button {
                        voice.toggleInAppRecording()
                    } label: {
                        Label(
                            voice.inAppRecording ? "توقف ضبط و رونویسی" : "ضبط آزمایشی در برنامه",
                            systemImage: voice.inAppRecording ? "stop.circle.fill" : "waveform"
                        )
                    }
                    .buttonStyle(HellboySecondaryButtonStyle())
                }

                Text("تا وقتی این جلسه روشن است، کیبورد در هر برنامه‌ای می‌تواند ضبط را شروع و متوقف کند. نشانگر نارنجی میکروفون iOS در پس‌زمینه می‌ماند.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sessionPillText: String {
        if voice.capturing { return "در حال ضبط" }
        if voice.busy { return "در حال پردازش" }
        return voice.sessionActive ? "فعال" : "خاموش"
    }

    private var sessionPillColor: Color {
        if voice.capturing { return HellboyTheme.accent }
        if voice.busy { return HellboyTheme.warning }
        return voice.sessionActive ? HellboyTheme.success : HellboyTheme.textMuted
    }

    private var engineCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("موتور تشخیص گفتار")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                Text(voice.engineName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(HellboyTheme.accent)
                Text("موتور آفلاین tinyasr با مدل en-fa (فارسی و انگلیسی) داخل برنامه لینک شده و مدل و Silero VAD همراه بسته‌اند. رونویسی کاملاً روی گوشی انجام می‌شود و هیچ صدایی به اینترنت نمی‌رود؛ اگر صدایی تشخیص داده نشود یا خطایی رخ دهد، هیچ متن ساختگی درج نمی‌شود.")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    HellboyStatusPill(
                        text: voice.liveActivityEnabled ? "لایو آیلند فعال است" : "لایو آیلند خاموش است",
                        color: voice.liveActivityEnabled ? HellboyTheme.success : HellboyTheme.warning
                    )
                    Spacer()
                }
            }
        }
    }

    private var lastResultCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("آخرین خروجی")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                if voice.lastTranscript.isEmpty {
                    Text("هنوز متنی تولید نشده است. بعد از ضبط، متن تشخیص‌داده‌شده اینجا نمایش داده می‌شود و در کیبورد درج می‌شود.")
                        .font(.system(size: 13))
                        .foregroundColor(HellboyTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(voice.lastTranscript)
                        .font(.system(size: 15))
                        .foregroundColor(HellboyTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private var howItWorksCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("چطور کار می‌کند")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                instructionRow(icon: "1.circle.fill", text: "در هر برنامه‌ای کیبورد HellboyKeys را انتخاب کن.")
                instructionRow(icon: "2.circle.fill", text: "دکمهٔ نارنجی میکروفون را بزن؛ ضبط در برنامه شروع می‌شود.")
                instructionRow(icon: "3.circle.fill", text: "دوباره میکروفون را بزن تا ضبط تمام شود و متن برگردد.")
                Text("نشانگر نارنجی میکروفون iOS طبیعی است: iOS اجازهٔ دسترسی مستقیم به میکروفون را به افزونهٔ کیبورد نمی‌دهد، پس میکروفون در برنامهٔ میزبان روشن می‌ماند. صدا فقط در حافظهٔ برنامه ضبط و بعد از رونویسی دور ریخته می‌شود.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func instructionRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(HellboyTheme.accent)
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(HellboyTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

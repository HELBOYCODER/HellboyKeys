import SwiftUI
import UIKit

struct OnboardingView: View {
    @EnvironmentObject private var voice: VoiceCoordinator
    @Environment(\.openURL) private var openURL
    let onFinish: () -> Void

    var body: some View {
        ZStack {
            HellboyTheme.charcoal.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    stepOne
                    stepTwo
                    stepThree
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 24)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HellboyBrandMark(size: 64)
            Text("HellboyKeys")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundColor(HellboyTheme.text)
            Text("کیبورد فارسی و انگلیسی با چیدمان Gboard و معماری ورودی صوتی آفلاین")
                .font(.system(size: 15))
                .foregroundColor(HellboyTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stepOne: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                stepHeader(number: "۱", title: "افزودن کیبورد")
                Text("تنظیمات ← عمومی ← کیبورد ← کیبوردها ← افزودن کیبورد جدید ← HellboyKeys")
                    .font(.system(size: 14))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("می‌توانید از دکمهٔ زیر صفحهٔ تنظیمات را باز کنید و این مسیر را خودتان کامل کنید.")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    Label("باز کردن تنظیمات iOS", systemImage: "gearshape.fill")
                }
                .buttonStyle(HellboySecondaryButtonStyle())
            }
        }
    }

    private var stepTwo: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                stepHeader(number: "۲", title: "روشن کردن دسترسی کامل")
                Text("در همان صفحهٔ کیبورد، کلید HellboyKeys را باز کنید و «Allow Full Access» را روشن کنید. این دسترسی برای اتصال داخلی کیبورد به برنامه (بدون App Group)، خواندن کلیپ‌بورد و باز کردن برنامه لازم است.")
                    .font(.system(size: 14))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("HellboyKeys هیچ داده‌ای به اینترنت نمی‌فرستد؛ صدا و متن فقط روی گوشی جابه‌جا می‌شوند و مدل آفلاین داخل برنامه است.")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var stepThree: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                stepHeader(number: "۳", title: "روشن کردن جلسهٔ صوتی")
                Text("برنامه میکروفون را در اختیار دارد و کیبورد فقط سیگنال ضبط می‌فرستد. برای شروع، جلسهٔ صوتی را روشن کنید و اجازهٔ میکروفون را بدهید.")
                    .font(.system(size: 14))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    HellboyStatusPill(
                        text: voice.sessionActive ? "جلسه فعال است" : "جلسه خاموش است",
                        color: voice.sessionActive ? HellboyTheme.success : HellboyTheme.warning
                    )
                    Spacer()
                }
                Button {
                    voice.toggleSession()
                } label: {
                    Label(
                        voice.sessionActive ? "خاموش کردن جلسهٔ صوتی" : "روشن کردن جلسهٔ صوتی",
                        systemImage: voice.sessionActive ? "stop.fill" : "mic.fill"
                    )
                }
                .buttonStyle(HellboyPrimaryButtonStyle())
                Text(voice.statusText)
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                onFinish()
            } label: {
                Text("شروع استفاده از برنامه")
            }
            .buttonStyle(HellboyPrimaryButtonStyle())
            Text("فاز ۲: موتور آفلاین tinyasr با مدل en-fa فعال است، حروف روی touchDown درج می‌شوند و اندازه، حالت یک‌دست، پاپ‌آپ، ایموجی و تنظیمات سریع داخل کیبورد آماده‌اند. رونویسی کاملاً روی گوشی انجام می‌شود.")
                .font(.system(size: 12))
                .foregroundColor(HellboyTheme.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stepHeader(number: String, title: String) -> some View {
        HStack(spacing: 8) {
            Text(number)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(HellboyTheme.onAccent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(HellboyTheme.accent))
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(HellboyTheme.text)
        }
    }
}

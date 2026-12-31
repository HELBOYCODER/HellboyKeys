import Foundation

/// Phase 2 keyboard preferences shared by the host app (Settings UI) and the
/// keyboard extension. There is no App Group: each process stores the same JSON
/// blob in its own `UserDefaults.standard`, and the keyboard pulls the host
/// app's copy over the loopback settings endpoint whenever it opens with Full
/// Access enabled.
struct KeyboardSettings: Codable, Equatable {
    // MARK: Size & layout

    /// Keyboard height in points, excluding the bottom safe area.
    /// The default (300) reproduces the proportions of the stock iPhone
    /// keyboard; the slider overrides it from 210 to 340.
    var keyboardHeight: Double = 300
    /// "off" | "left" | "right"
    var oneHandedMode: String = OneHandedMode.off.rawValue

    // MARK: Keys & typing

    var showNumberRow: Bool = true
    var showKeyBorders: Bool = false
    var keyPressPopup: Bool = true
    var showZWNJKey: Bool = true
    var autoCapitalization: Bool = true
    var doubleSpacePeriod: Bool = true
    var spaceCursorDrag: Bool = true
    /// Characters per step multiplier: 0.5 = slower/finer, 2.0 = faster.
    var spaceCursorSensitivity: Double = 1.0
    var compactKeyLabels: Bool = false
    /// "orange" (#FF7A18) | "amber" (#FFB347) | "ember" (#FF5A3C)
    var accentChoice: String = AccentChoice.orange.rawValue

    // MARK: Feedback & toolbar

    var hapticEnabled: Bool = true
    /// "light" | "medium" | "heavy"
    var hapticIntensity: String = HapticIntensity.light.rawValue
    var keyClickSound: Bool = true
    var clipboardStrip: Bool = true
    var quickToolbar: Bool = true

    // MARK: Voice engine

    /// "fa" | "en" — the language the host app asks tinyasr to decode.
    var speechLanguage: String = "fa"

    // MARK: Ranges & presets

    static let heightRange: ClosedRange<Double> = 210...340
    static let sensitivityRange: ClosedRange<Double> = 0.5...2.0

    struct HeightPreset: Equatable {
        let titleFA: String
        let value: Double
    }

    static let heightPresets: [HeightPreset] = [
        HeightPreset(titleFA: "کوتاه", value: 250),
        HeightPreset(titleFA: "استاندارد", value: 300),
        HeightPreset(titleFA: "بلند", value: 320),
        HeightPreset(titleFA: "خیلی بلند", value: 340)
    ]

    enum OneHandedMode: String, CaseIterable {
        case off
        case left
        case right

        var titleFA: String {
            switch self {
            case .off: return "خاموش"
            case .left: return "چپ"
            case .right: return "راست"
            }
        }
    }

    enum HapticIntensity: String, CaseIterable {
        case light
        case medium
        case heavy

        var titleFA: String {
            switch self {
            case .light: return "ملایم"
            case .medium: return "متوسط"
            case .heavy: return "قوی"
            }
        }
    }

    enum AccentChoice: String, CaseIterable {
        case orange
        case amber
        case ember

        var titleFA: String {
            switch self {
            case .orange: return "نارنجی هلو"
            case .amber: return "کهربایی"
            case .ember: return "اخگر"
            }
        }

        var hex: UInt32 {
            switch self {
            case .orange: return 0xFF7A18
            case .amber: return 0xFFB347
            case .ember: return 0xFF5A3C
            }
        }
    }

    var oneHanded: OneHandedMode {
        get { OneHandedMode(rawValue: oneHandedMode) ?? .off }
        set { oneHandedMode = newValue.rawValue }
    }

    var haptic: HapticIntensity {
        get { HapticIntensity(rawValue: hapticIntensity) ?? .light }
        set { hapticIntensity = newValue.rawValue }
    }

    var accent: AccentChoice {
        get { AccentChoice(rawValue: accentChoice) ?? .orange }
        set { accentChoice = newValue.rawValue }
    }

    var accentHex: UInt32 {
        accent.hex
    }

    // MARK: Tolerant decoding
    // Missing keys (e.g. a payload written by an older build) fall back to the
    // default instead of failing the whole decode.

    init() {}

    enum CodingKeys: String, CodingKey {
        case keyboardHeight, oneHandedMode, showNumberRow, showKeyBorders, keyPressPopup
        case showZWNJKey, autoCapitalization, doubleSpacePeriod, spaceCursorDrag
        case spaceCursorSensitivity, compactKeyLabels, accentChoice
        case hapticEnabled, hapticIntensity, keyClickSound, clipboardStrip, quickToolbar
        case speechLanguage
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = KeyboardSettings()
        keyboardHeight = try c.decodeIfPresent(Double.self, forKey: .keyboardHeight) ?? defaults.keyboardHeight
        oneHandedMode = try c.decodeIfPresent(String.self, forKey: .oneHandedMode) ?? defaults.oneHandedMode
        showNumberRow = try c.decodeIfPresent(Bool.self, forKey: .showNumberRow) ?? defaults.showNumberRow
        showKeyBorders = try c.decodeIfPresent(Bool.self, forKey: .showKeyBorders) ?? defaults.showKeyBorders
        keyPressPopup = try c.decodeIfPresent(Bool.self, forKey: .keyPressPopup) ?? defaults.keyPressPopup
        showZWNJKey = try c.decodeIfPresent(Bool.self, forKey: .showZWNJKey) ?? defaults.showZWNJKey
        autoCapitalization = try c.decodeIfPresent(Bool.self, forKey: .autoCapitalization) ?? defaults.autoCapitalization
        doubleSpacePeriod = try c.decodeIfPresent(Bool.self, forKey: .doubleSpacePeriod) ?? defaults.doubleSpacePeriod
        spaceCursorDrag = try c.decodeIfPresent(Bool.self, forKey: .spaceCursorDrag) ?? defaults.spaceCursorDrag
        spaceCursorSensitivity = try c.decodeIfPresent(Double.self, forKey: .spaceCursorSensitivity) ?? defaults.spaceCursorSensitivity
        compactKeyLabels = try c.decodeIfPresent(Bool.self, forKey: .compactKeyLabels) ?? defaults.compactKeyLabels
        accentChoice = try c.decodeIfPresent(String.self, forKey: .accentChoice) ?? defaults.accentChoice
        hapticEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticEnabled) ?? defaults.hapticEnabled
        hapticIntensity = try c.decodeIfPresent(String.self, forKey: .hapticIntensity) ?? defaults.hapticIntensity
        keyClickSound = try c.decodeIfPresent(Bool.self, forKey: .keyClickSound) ?? defaults.keyClickSound
        clipboardStrip = try c.decodeIfPresent(Bool.self, forKey: .clipboardStrip) ?? defaults.clipboardStrip
        quickToolbar = try c.decodeIfPresent(Bool.self, forKey: .quickToolbar) ?? defaults.quickToolbar
        speechLanguage = try c.decodeIfPresent(String.self, forKey: .speechLanguage) ?? defaults.speechLanguage
        clamp()
    }

    /// Keeps values inside their supported ranges after a decode or remote sync.
    mutating func clamp() {
        keyboardHeight = min(max(keyboardHeight, KeyboardSettings.heightRange.lowerBound), KeyboardSettings.heightRange.upperBound)
        spaceCursorSensitivity = min(max(spaceCursorSensitivity, KeyboardSettings.sensitivityRange.lowerBound), KeyboardSettings.sensitivityRange.upperBound)
    }
}

/// Per-process persistence for `KeyboardSettings`.
enum KeyboardSettingsStore {
    static let storageKey = "hellboy.keyboard.settings.v1"
    static let didChangeNotification = Notification.Name("ir.kalaqertas.hellboykeys.settings.didChange")

    static func load(from defaults: UserDefaults = .standard) -> KeyboardSettings {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = decode(data) else {
            return KeyboardSettings()
        }
        return decoded
    }

    static func save(_ settings: KeyboardSettings, to defaults: UserDefaults = .standard) {
        var value = settings
        value.clamp()
        if let data = encode(value) {
            defaults.set(data, forKey: storageKey)
        }
        NotificationCenter.default.post(name: didChangeNotification, object: nil)
    }

    static func reset(to defaults: UserDefaults = .standard) -> KeyboardSettings {
        let fresh = KeyboardSettings()
        save(fresh, to: defaults)
        return fresh
    }

    static func encode(_ settings: KeyboardSettings) -> Data? {
        try? JSONEncoder().encode(settings)
    }

    static func decode(_ data: Data) -> KeyboardSettings? {
        try? JSONDecoder().decode(KeyboardSettings.self, from: data)
    }
}

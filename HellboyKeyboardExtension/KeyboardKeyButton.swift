import UIKit

/// Hellboy-styled keyboard keycap tuned to feel like the stock iPhone keyboard:
/// matte lifted surfaces (#262B30 letters, #1B2024 modifiers), 5.5pt continuous
/// corners, a 1pt bottom drop shadow, instant pressed state and an invisible
/// hit-target extension into the row gaps.
final class KeyboardKeyButton: UIButton {
    var keyAction: KeyAction?
    let keyID: String

    private let keyStyle: KeySpec.Style
    private let accentUI: UIColor
    private var normalBackground: UIColor
    private var emphasized: Bool

    private let cornerRadius: CGFloat
    private let showsShadow: Bool

    init(
        spec: KeySpec,
        fontSize: CGFloat,
        borderEnabled: Bool,
        accentColor: UIColor,
        emphasized: Bool = false,
        compact: Bool = false,
        cornerRadius: CGFloat = 5.5,
        showsShadow: Bool = true
    ) {
        self.keyID = spec.id
        self.keyStyle = spec.style
        self.accentUI = accentColor
        self.emphasized = emphasized
        self.cornerRadius = cornerRadius
        self.showsShadow = showsShadow

        let baseBackground: UIColor
        switch spec.style {
        case .letter:
            baseBackground = HellboyTheme.keyFillUI
        case .function:
            baseBackground = HellboyTheme.keyFunctionUI
        case .accent:
            baseBackground = accentColor
        }
        self.normalBackground = (emphasized || spec.style == .accent) ? accentColor : baseBackground

        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        backgroundColor = normalBackground
        layer.borderWidth = borderEnabled ? 1 : 0
        layer.borderColor = HellboyTheme.borderUI.cgColor

        if showsShadow {
            layer.shadowColor = HellboyTheme.keyShadowUI.cgColor
            layer.shadowOpacity = 0.35
            layer.shadowRadius = 0
            layer.shadowOffset = CGSize(width: 0, height: 1)
        }

        let foreground: UIColor = (emphasized || spec.style == .accent) ? HellboyTheme.onAccentUI : HellboyTheme.keyTextUI
        let scale: CGFloat = compact ? 0.88 : 1.0

        if let systemImage = spec.systemImage {
            let configuration = UIImage.SymbolConfiguration(pointSize: fontSize * scale * 0.82, weight: .semibold)
            setImage(UIImage(systemName: systemImage, withConfiguration: configuration), for: .normal)
            tintColor = foreground
            imageView?.contentMode = .scaleAspectFit
            setTitle(nil, for: .normal)
        } else {
            setTitle(spec.title, for: .normal)
            setTitleColor(foreground, for: .normal)
            let weight: UIFont.Weight = spec.style == .letter ? .regular : .semibold
            let adjusted: CGFloat
            if spec.style == .letter {
                adjusted = spec.title.count > 1 ? fontSize * 0.74 : fontSize * scale
            } else {
                adjusted = spec.title.count > 1 ? min(fontSize * scale * 0.62, 13) : fontSize * scale * 0.78
            }
            titleLabel?.font = UIFont.systemFont(ofSize: adjusted, weight: weight)
            titleLabel?.adjustsFontSizeToFitWidth = true
            titleLabel?.minimumScaleFactor = 0.5
            titleLabel?.lineBreakMode = .byClipping
            titleLabel?.textAlignment = .center
        }

        accessibilityIdentifier = "hellboykey-\(spec.id)"
        if spec.style == .letter {
            accessibilityLabel = spec.title
        }
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.04)
            CATransaction.setDisableActions(false)
            backgroundColor = isHighlighted ? pressedBackground() : normalBackground
            CATransaction.commit()
        }
    }

    private func pressedBackground() -> UIColor {
        if emphasized || keyStyle == .accent {
            return accentUI.withAlphaComponent(0.78)
        }
        return HellboyTheme.keyPressedUI
    }

    /// Used for Shift active state / toolbar emphasis without rebuilding the key.
    func setEmphasized(_ active: Bool) {
        guard emphasized != active else { return }
        emphasized = active
        normalBackground = active ? accentUI : (keyStyle == .letter ? HellboyTheme.keyFillUI : HellboyTheme.keyFunctionUI)
        let foreground: UIColor = active ? HellboyTheme.onAccentUI : HellboyTheme.keyTextUI
        tintColor = foreground
        setTitleColor(foreground, for: .normal)
        backgroundColor = isHighlighted ? pressedBackground() : normalBackground
    }

    /// Updates the visible glyph in place (Shift case flip) without rebuilding views.
    func updateTitle(_ title: String, systemImage: String? = nil, fontSize: CGFloat, compact: Bool = false) {
        if let systemImage {
            let configuration = UIImage.SymbolConfiguration(pointSize: fontSize * (compact ? 0.88 : 1.0) * 0.82, weight: .semibold)
            setImage(UIImage(systemName: systemImage, withConfiguration: configuration), for: .normal)
            setTitle(nil, for: .normal)
            accessibilityLabel = title.isEmpty ? nil : title
        } else {
            setTitle(title, for: .normal)
            let scale: CGFloat = compact ? 0.88 : 1.0
            let adjusted = title.count > 1 ? fontSize * 0.74 : fontSize * scale
            titleLabel?.font = UIFont.systemFont(ofSize: adjusted, weight: keyStyle == .letter ? .regular : .semibold)
            accessibilityLabel = title
        }
    }

    /// Generous invisible hit target into the gaps between keys (2pt sideways,
    /// 3pt vertically) without overlapping neighbouring keys.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -2, dy: -3).contains(point)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if showsShadow {
            layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: cornerRadius).cgPath
        }
    }
}

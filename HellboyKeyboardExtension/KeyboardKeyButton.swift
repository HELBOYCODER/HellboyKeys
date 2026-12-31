import UIKit

/// Hellboy-styled keyboard key. One reusable control for letters, function keys,
/// the spacebar and the high-contrast orange mic trigger.
final class KeyboardKeyButton: UIButton {
    var keyAction: KeyAction?

    private let keyStyle: KeySpec.Style

    init(spec: KeySpec, fontSize: CGFloat = 17) {
        self.keyStyle = spec.style
        self.keyAction = spec.action
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = HellboyTheme.radiusSmall
        layer.cornerCurve = .continuous
        clipsToBounds = true

        let foreground: UIColor
        switch spec.style {
        case .letter:
            backgroundColor = HellboyTheme.keyFillUI
            foreground = HellboyTheme.keyTextUI
        case .function:
            backgroundColor = HellboyTheme.keyFunctionUI
            foreground = HellboyTheme.keyTextUI
        case .accent:
            backgroundColor = HellboyTheme.accentUI
            foreground = HellboyTheme.onAccentUI
        }

        if let systemImage = spec.systemImage {
            let configuration = UIImage.SymbolConfiguration(pointSize: fontSize, weight: .semibold)
            setImage(UIImage(systemName: systemImage, withConfiguration: configuration), for: .normal)
            tintColor = foreground
            imageView?.contentMode = .scaleAspectFit
        } else {
            setTitle(spec.title, for: .normal)
            setTitleColor(foreground, for: .normal)
            titleLabel?.font = UIFont.systemFont(
                ofSize: fontSize,
                weight: spec.style == .letter ? .medium : .semibold
            )
            titleLabel?.adjustsFontSizeToFitWidth = true
            titleLabel?.minimumScaleFactor = 0.55
            titleLabel?.lineBreakMode = .byClipping
            titleLabel?.textAlignment = .center
        }

        accessibilityIdentifier = "hellboykey-\(spec.id)"
        if spec.style == .letter {
            accessibilityLabel = spec.title
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            alpha = isHighlighted ? 0.55 : 1.0
        }
    }
}

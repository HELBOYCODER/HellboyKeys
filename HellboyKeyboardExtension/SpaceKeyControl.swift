import UIKit

/// Native-feel spacebar. Handles tap vs. horizontal cursor-drag itself so a
/// tap always inserts exactly one space and a drag past a clean 11pt threshold
/// only ever moves the cursor (never a trailing space on lift).
///
/// Drag direction follows the text flow visually: dragging right moves the
/// cursor right in English (forward = `+1`) and left in Persian (backward =
/// `-1`), so the caret stays glued to the finger on screen. Fractional
/// movement is kept in `accumulator` between steps so cursor motion is crisp
/// character-by-character without sticking or reversing.
final class SpaceKeyControl: UIControl {
    var onTap: (@MainActor () -> Void)?
    var onCursorStep: (@MainActor (Int) -> Void)?
    var onDragStateChange: (@MainActor (Bool) -> Void)?

    var dragEnabled: Bool = true
    /// +1 in LTR (English), -1 in RTL (Persian).
    var dragDirection: CGFloat = 1
    /// Points of finger travel per one character step.
    var dragStepDistance: CGFloat = 14

    private let titleLabel = UILabel()
    private let cornerRadius: CGFloat = 5.5

    private var startX: CGFloat = 0
    private var lastX: CGFloat = 0
    private var accumulator: CGFloat = 0
    private var isDragging = false
    private let dragThreshold: CGFloat = 11

    init(title: String, fontSize: CGFloat, borderEnabled: Bool, compact: Bool, showsShadow: Bool = true) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        backgroundColor = HellboyTheme.keyFillUI
        layer.borderWidth = borderEnabled ? 1 : 0
        layer.borderColor = HellboyTheme.borderUI.cgColor
        if showsShadow {
            layer.shadowColor = HellboyTheme.keyShadowUI.cgColor
            layer.shadowOpacity = 0.35
            layer.shadowRadius = 0
            layer.shadowOffset = CGSize(width: 0, height: 1)
        }

        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.textColor = HellboyTheme.keyTextUI
        titleLabel.font = UIFont.systemFont(ofSize: fontSize * (compact ? 0.74 : 0.82), weight: .regular)
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.6
        titleLabel.isUserInteractionEnabled = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -4)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        accessibilityLabel = title
        accessibilityIdentifier = "hellboykey-space"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setDraggingVisual(_ active: Bool) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.04)
        backgroundColor = active ? HellboyTheme.keyPressedUI : HellboyTheme.keyFillUI
        CATransaction.commit()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: cornerRadius).cgPath
    }

    // MARK: - Touch tracking

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        startX = touch.location(in: self).x
        lastX = startX
        accumulator = 0
        isDragging = false
        setDraggingVisual(true)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        let x = touch.location(in: self).x
        let delta = x - lastX
        lastX = x

        if !isDragging {
            guard dragEnabled else { return true }
            guard abs(x - startX) >= dragThreshold else { return true }
            isDragging = true
            accumulator = x - startX
            onDragStateChange?(true)
        } else {
            accumulator += delta
        }

        let step = max(dragStepDistance, 4)
        let steps = Int(accumulator / step) // truncates toward zero: works in both drag directions
        if steps != 0 {
            accumulator -= CGFloat(steps) * step
            onCursorStep?(steps * (dragDirection < 0 ? -1 : 1))
        }
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        setDraggingVisual(false)
        if isDragging {
            onDragStateChange?(false)
            isDragging = false
            return
        }
        onTap?()
    }

    override func cancelTracking(with event: UIEvent?) {
        setDraggingVisual(false)
        if isDragging {
            onDragStateChange?(false)
        }
        isDragging = false
    }
}

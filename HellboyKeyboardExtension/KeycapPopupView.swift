import UIKit

/// One pooled, lightweight keycap preview bubble reused for every press.
/// No view is allocated per tap: the same layer is repositioned with
/// `CATransaction.setDisableActions(true)` and a 90ms ease-out transform/opacity
/// animation, so the pop appears with zero layout work.
final class KeycapPopupView: UIView {
    private let label = UILabel()
    private var isVisible = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous
        backgroundColor = UIColor(hex: 0x32383D)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.38
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)

        label.textAlignment = .center
        label.textColor = HellboyTheme.keyTextUI
        label.font = UIFont.systemFont(ofSize: 26, weight: .regular)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -4)
        ])
        alpha = 0
        isHidden = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shows the bubble above `keyFrame` (in `host` coordinates).
    func show(title: String, keyFrame: CGRect, in host: UIView, fontSize: CGFloat) {
        label.text = title
        label.font = UIFont.systemFont(ofSize: max(fontSize * 1.28, 18), weight: .regular)

        let width = max(keyFrame.width * 1.28, 34)
        let height = max(keyFrame.height * 1.18, 46)
        var originX = keyFrame.midX - width / 2
        originX = min(max(originX, 2), host.bounds.width - width - 2)
        var originY = keyFrame.minY - height + 3
        originY = max(originY, 2)

        let targetFrame = CGRect(x: originX, y: originY, width: width, height: height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.shadowPath = UIBezierPath(roundedRect: CGRect(origin: .zero, size: targetFrame.size), cornerRadius: 8).cgPath
        frame = targetFrame
        CATransaction.commit()

        if !isVisible {
            isHidden = false
            isVisible = true
            transform = CGAffineTransform(scaleX: 0.94, y: 0.94).translatedBy(x: 0, y: 6)
            alpha = 0
            UIView.animate(
                withDuration: 0.09,
                delay: 0,
                options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction],
                animations: {
                    self.transform = .identity
                    self.alpha = 1
                }
            )
        }
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        UIView.animate(
            withDuration: 0.06,
            delay: 0,
            options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction],
            animations: {
                self.alpha = 0
            },
            completion: { _ in
                if !self.isVisible {
                    self.isHidden = true
                }
            }
        )
    }
}

/// Pre-prepared haptic generators so typing feedback has zero wake-up delay.
final class KeyboardHaptics {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let selection = UISelectionFeedbackGenerator()

    func prepare() {
        light.prepare()
        medium.prepare()
        heavy.prepare()
        selection.prepare()
    }

    func keyTap(intensity: KeyboardSettings.HapticIntensity) {
        switch intensity {
        case .light:
            light.impactOccurred(intensity: 0.65)
            light.prepare()
        case .medium:
            medium.impactOccurred(intensity: 0.8)
            medium.prepare()
        case .heavy:
            heavy.impactOccurred(intensity: 0.95)
            heavy.prepare()
        }
    }

    func cursorTick() {
        selection.selectionChanged()
        selection.prepare()
    }
}

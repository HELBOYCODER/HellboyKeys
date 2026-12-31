import UIKit

/// In-keyboard Gboard-style quick settings sheet: height slider + preset chips,
/// one-handed mode, typing toggles and cursor step buttons. Everything mutates
/// the local `KeyboardSettings` (persisted in `UserDefaults.standard`).
final class QuickSettingsPanel: UIScrollView {
    var onChange: (@MainActor (KeyboardSettings) -> Void)?
    var onClose: (@MainActor () -> Void)?
    var onCursorStep: (@MainActor (Bool) -> Void)?

    private(set) var settings = KeyboardSettings()

    private let stack = UIStackView()
    private let heightSlider = UISlider()
    private let heightValueLabel = UILabel()
    private let closeButton = UIButton(type: .system)

    private var oneHandedButtons: [UIButton] = []
    private var presetButtons: [UIButton] = []
    private var toggleButtons: [(key: String, button: UIButton)] = []

    private var accent: UIColor { HellboyTheme.accentUI(for: settings.accent) }

    init(settings: KeyboardSettings) {
        self.settings = settings
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        alwaysBounceVertical = false
        delaysContentTouches = false
        canCancelContentTouches = false
        backgroundColor = .clear

        stack.axis = .vertical
        stack.spacing = 5
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor, constant: 2),
            stack.leadingAnchor.constraint(equalTo: contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor, constant: -2),
            stack.widthAnchor.constraint(equalTo: frameLayoutGuide.widthAnchor)
        ])

        buildHeader()
        buildHeightRow()
        buildOneHandedRow()
        buildPresetRow()
        buildToggleRow()
        buildFooterRow()
        refreshChips()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Rows

    private func buildHeader() {
        let title = UILabel()
        title.text = "تنظیمات سریع کیبورد"
        title.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        title.textColor = HellboyTheme.keyTextUI
        title.textAlignment = .right

        var config = UIButton.Configuration.plain()
        config.image = UIImage(
            systemName: "checkmark.circle.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        )
        config.baseForegroundColor = accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4)
        closeButton.configuration = config
        closeButton.accessibilityLabel = "بستن تنظیمات سریع"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [title, closeButton])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .fill
        row.heightAnchor.constraint(equalToConstant: 26).isActive = true
        stack.addArrangedSubview(row)
    }

    private func buildHeightRow() {
        heightSlider.minimumValue = Float(KeyboardSettings.heightRange.lowerBound)
        heightSlider.maximumValue = Float(KeyboardSettings.heightRange.upperBound)
        heightSlider.value = Float(settings.keyboardHeight)
        heightSlider.minimumTrackTintColor = accent
        heightSlider.maximumTrackTintColor = HellboyTheme.elevatedUI
        heightSlider.addTarget(self, action: #selector(heightChanged), for: .valueChanged)
        heightSlider.accessibilityLabel = "ارتفاع کیبورد"
        heightSlider.heightAnchor.constraint(equalToConstant: 28).isActive = true

        heightValueLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        heightValueLabel.textColor = HellboyTheme.keyTextMutedUI
        heightValueLabel.textAlignment = .center
        heightValueLabel.widthAnchor.constraint(equalToConstant: 52).isActive = true

        let row = UIStackView(arrangedSubviews: [heightSlider, heightValueLabel])
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        row.heightAnchor.constraint(equalToConstant: 28).isActive = true
        stack.addArrangedSubview(row)
    }

    private func buildOneHandedRow() {
        let row = equalChipRow()
        for (index, mode) in KeyboardSettings.OneHandedMode.allCases.enumerated() {
            let button = makeChip(title: mode == .off ? "یک‌دست: خاموش" : "یک‌دست: \(mode.titleFA)")
            button.tag = index
            button.addAction(UIAction { [weak self] _ in
                Task { @MainActor in self?.selectOneHanded(index) }
            }, for: .touchUpInside)
            oneHandedButtons.append(button)
            row.addArrangedSubview(button)
        }
        stack.addArrangedSubview(row)
    }

    private func buildPresetRow() {
        let row = equalChipRow()
        for (index, preset) in KeyboardSettings.heightPresets.enumerated() {
            let button = makeChip(title: preset.titleFA)
            button.tag = index
            button.addAction(UIAction { [weak self] _ in
                Task { @MainActor in self?.selectPreset(index) }
            }, for: .touchUpInside)
            presetButtons.append(button)
            row.addArrangedSubview(button)
        }
        stack.addArrangedSubview(row)
    }

    private func buildToggleRow() {
        let keys = [
            ("numberRow", "ردیف اعداد"),
            ("borders", "خط کلیدها"),
            ("popup", "پاپ‌آپ کلید"),
            ("zwnj", "کلید نیم‌فاصله"),
            ("haptics", "لرزش"),
            ("sound", "صدای کلیک"),
            ("clipboard", "نوار کلیپ‌بورد"),
            ("toolbar", "نوار ابزار"),
            ("drag", "کشیدن نوار فاصله")
        ]
        var chips: [UIButton] = []
        for entry in keys {
            let button = makeChip(title: entry.1)
            let key = entry.0
            button.addAction(UIAction { [weak self] _ in
                Task { @MainActor in self?.toggle(key) }
            }, for: .touchUpInside)
            toggleButtons.append((key: key, button: button))
            chips.append(button)
        }
        stack.addArrangedSubview(scrollChipRow(chips))
    }

    private func buildFooterRow() {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        row.heightAnchor.constraint(equalToConstant: 28).isActive = true

        let left = makeCursorButton(symbol: "chevron.left", label: "حرکت نشانگر به چپ", visualLeft: true)
        let right = makeCursorButton(symbol: "chevron.right", label: "حرکت نشانگر به راست", visualLeft: false)
        let reset = makeChip(title: "بازنشانی")
        reset.addAction(UIAction { [weak self] _ in
            Task { @MainActor in self?.resetAll() }
        }, for: .touchUpInside)

        let hint = UILabel()
        hint.text = "حرکت نشانگر"
        hint.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        hint.textColor = HellboyTheme.keyTextMutedUI
        hint.textAlignment = .right
        hint.setContentHuggingPriority(.defaultLow, for: .horizontal)

        row.addArrangedSubview(hint)
        row.addArrangedSubview(left)
        row.addArrangedSubview(right)
        row.addArrangedSubview(reset)
        stack.addArrangedSubview(row)
    }

    // MARK: - Factories

    private func equalChipRow() -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 4
        row.alignment = .center
        row.distribution = .fillEqually
        row.heightAnchor.constraint(equalToConstant: 28).isActive = true
        return row
    }

    private func scrollChipRow(_ buttons: [UIButton]) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceHorizontal = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let row = UIStackView(arrangedSubviews: buttons)
        row.axis = .horizontal
        row.spacing = 4
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(row)
        NSLayoutConstraint.activate([
            scroll.heightAnchor.constraint(equalToConstant: 30),
            row.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        return scroll
    }

    private func makeCursorButton(symbol: String, label: String, visualLeft: Bool) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold))
        config.baseBackgroundColor = HellboyTheme.elevatedUI
        config.baseForegroundColor = HellboyTheme.keyTextUI
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        button.configuration = config
        button.accessibilityLabel = label
        button.widthAnchor.constraint(equalToConstant: 34).isActive = true
        button.addAction(UIAction { [weak self] _ in
            Task { @MainActor in self?.onCursorStep?(visualLeft) }
        }, for: .touchUpInside)
        return button
    }

    private func makeChip(title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.65
        button.accessibilityLabel = title
        applyChip(button, title: title)
        return button
    }

    private func applyChip(_ button: UIButton, title: String) {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseBackgroundColor = HellboyTheme.elevatedUI
        config.baseForegroundColor = HellboyTheme.keyTextUI
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 5, bottom: 3, trailing: 5)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 11, weight: .semibold)
            return outgoing
        }
        button.configuration = config
    }

    // MARK: - Actions

    private func selectOneHanded(_ index: Int) {
        let modes = KeyboardSettings.OneHandedMode.allCases
        guard index < modes.count else { return }
        settings.oneHanded = modes[index]
        emit()
    }

    private func selectPreset(_ index: Int) {
        guard index < KeyboardSettings.heightPresets.count else { return }
        let preset = KeyboardSettings.heightPresets[index]
        settings.keyboardHeight = preset.value
        heightSlider.value = Float(preset.value)
        emit()
    }

    private func toggle(_ key: String) {
        switch key {
        case "numberRow": settings.showNumberRow.toggle()
        case "borders": settings.showKeyBorders.toggle()
        case "popup": settings.keyPressPopup.toggle()
        case "zwnj": settings.showZWNJKey.toggle()
        case "haptics": settings.hapticEnabled.toggle()
        case "sound": settings.keyClickSound.toggle()
        case "clipboard": settings.clipboardStrip.toggle()
        case "toolbar": settings.quickToolbar.toggle()
        case "drag": settings.spaceCursorDrag.toggle()
        default: break
        }
        emit()
    }

    private func resetAll() {
        settings = KeyboardSettings()
        heightSlider.value = Float(settings.keyboardHeight)
        emit()
    }

    private func emit() {
        refreshChips()
        onChange?(settings)
    }

    func refreshChips() {
        heightValueLabel.text = "\(Int(settings.keyboardHeight)) pt"

        let modes = KeyboardSettings.OneHandedMode.allCases
        for (index, button) in oneHandedButtons.enumerated() where index < modes.count {
            let selected = settings.oneHanded == modes[index]
            setChipSelection(button, selected: selected)
        }

        for button in presetButtons where button.tag < KeyboardSettings.heightPresets.count {
            let preset = KeyboardSettings.heightPresets[button.tag]
            setChipSelection(button, selected: abs(settings.keyboardHeight - preset.value) < 0.5)
        }

        for entry in toggleButtons {
            setChipSelection(entry.button, selected: isToggleOn(entry.key))
        }
    }

    private func isToggleOn(_ key: String) -> Bool {
        switch key {
        case "numberRow": return settings.showNumberRow
        case "borders": return settings.showKeyBorders
        case "popup": return settings.keyPressPopup
        case "zwnj": return settings.showZWNJKey
        case "haptics": return settings.hapticEnabled
        case "sound": return settings.keyClickSound
        case "clipboard": return settings.clipboardStrip
        case "toolbar": return settings.quickToolbar
        case "drag": return settings.spaceCursorDrag
        default: return false
        }
    }

    private func setChipSelection(_ button: UIButton, selected: Bool) {
        button.configuration?.baseBackgroundColor = selected ? accent : HellboyTheme.elevatedUI
        button.configuration?.baseForegroundColor = selected ? HellboyTheme.onAccentUI : HellboyTheme.keyTextUI
    }

    func update(settings: KeyboardSettings) {
        self.settings = settings
        heightSlider.value = Float(settings.keyboardHeight)
        refreshChips()
    }

    @objc private func heightChanged() {
        settings.keyboardHeight = Double(heightSlider.value)
        emit()
    }

    @objc private func closeTapped() {
        onClose?()
    }
}

import UIKit

extension KeyboardViewController: UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

/// HellboyKeys keyboard extension.
///
/// iOS forbids microphone access inside a keyboard extension, so the keyboard
/// only sends Darwin notifications (start / stop / cancel) and pulls the final
/// text from the host app's loopback server — no App Group is needed. Settings
/// changed in the host app arrive through the same loopback server
/// (`GET_SETTINGS`).
///
/// Native-feel contract:
/// - letters / digits / emoji / ZWNJ insert on `touchDown` (instant, like the
///   stock keyboard); modifier keys act on `touchUpInside` so swipe-off cancels;
/// - Shift flips update existing key buttons in place (no view rebuild);
/// - Space (`SpaceKeyControl`) owns its tap-vs-drag logic: a tap always inserts
///   exactly one space, a drag past 11pt only moves the caret with fractional
///   step accumulation;
/// - Backspace deletes on `touchDown`, then repeats with acceleration and word
///   deletion, cancelling on every touch end path;
/// - keycaps and the key preview bubble are reused views with a 1pt bottom
///   shadow and pre-prepared haptics.
final class KeyboardViewController: UIInputViewController {
    private enum Mode {
        case idle
        case recording
        case processing
    }

    // MARK: - State

    private var settings = KeyboardSettings()
    private var language: KeyboardLanguage = .persian
    private var page: KeyboardPage = .letters
    private var shifted = false
    private var mode: Mode = .idle
    private var sessionActive = false
    private var awaitingPong = false
    private var pingToken: UUID?
    private var timeoutToken: UUID?
    private var isPanelOpen = false

    // MARK: - Views

    private let rootStack = UIStackView()
    private let topBar = UIStackView()
    private let statusLabel = UILabel()
    private let cursorLeftButton = UIButton(type: .system)
    private let cursorRightButton = UIButton(type: .system)
    private let gearButton = UIButton(type: .system)
    private let expandButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let clipboardButton = UIButton(type: .system)
    private let rowsStack = UIStackView()
    private lazy var quickPanel = QuickSettingsPanel(settings: settings)
    private let keycapPopup = KeycapPopupView()

    // MARK: - Constraints

    private var heightConstraint: NSLayoutConstraint!
    private var topBarHeight: NSLayoutConstraint!
    private var clipboardHeight: NSLayoutConstraint!
    private var leadingConstraint: NSLayoutConstraint!
    private var trailingConstraint: NSLayoutConstraint!
    private var bottomConstraint: NSLayoutConstraint!
    private var rowHeightSpecs: [(constraint: NSLayoutConstraint, unit: CGFloat)] = []
    private var bottomRowHeight: NSLayoutConstraint?

    // MARK: - Live key references (cheap Shift flips)

    private struct ShiftEntry {
        let button: KeyboardKeyButton
        let lower: String
        let upper: String
        let fontSize: CGFloat
        let compact: Bool
    }

    private var shiftEntries: [ShiftEntry] = []
    private weak var shiftButton: KeyboardKeyButton?
    private weak var spaceControl: SpaceKeyControl?

    // MARK: - Backspace repeat state

    private var backspaceTimer: Timer?
    private var backspaceTicks = 0
    private var backspaceWordMode = false

    private let haptics = KeyboardHaptics()
    private var lastLaidOutWidth: CGFloat = 0

    private var accentUI: UIColor { HellboyTheme.accentUI(for: settings.accent) }

    // Native-keyboard geometry: 6pt horizontal gaps, 3pt side insets, 9pt row
    // spacing, 42pt bottom row, 5.5pt corners and 1pt bottom shadow.
    private let sideInset: CGFloat = 3
    private let rowSpacing: CGFloat = 8
    private let bottomRowFixedHeight: CGFloat = 42

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = HellboyTheme.charcoalUI
        view.semanticContentAttribute = .forceLeftToRight
        settings = KeyboardSettingsStore.load()

        configureRoot()
        configureTopBar()
        configureClipboardButton()
        configureRowsStack()
        configureQuickPanel()

        view.addSubview(keycapPopup)

        wireIPC()
        applyChrome()
        buildRows()
        setStatus("آماده")
        refreshClipboardStrip()
        haptics.prepare()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadSettingsFromDisk()
        refreshClipboardStrip()
        pingSession()
        haptics.prepare()
        syncSettingsFromHostApp()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopBackspaceRepeat()
        keycapPopup.hide()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        applyMetrics()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if abs(view.bounds.width - lastLaidOutWidth) > 0.5 {
            lastLaidOutWidth = view.bounds.width
            applyOneHanded()
            applyMetrics()
        }
    }

    // MARK: - Layout scaffolding

    private func configureRoot() {
        rootStack.axis = .vertical
        rootStack.spacing = 4
        rootStack.alignment = .fill
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)

        heightConstraint = view.heightAnchor.constraint(equalToConstant: CGFloat(settings.keyboardHeight))
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true

        leadingConstraint = rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: sideInset)
        trailingConstraint = rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -sideInset)
        bottomConstraint = rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            leadingConstraint,
            trailingConstraint,
            bottomConstraint
        ])
    }

    private func configureTopBar() {
        topBar.axis = .horizontal
        topBar.alignment = .center
        topBar.spacing = 2
        topBar.semanticContentAttribute = .forceLeftToRight
        topBarHeight = topBar.heightAnchor.constraint(equalToConstant: 28)
        topBarHeight.isActive = true

        statusLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .semibold)
        statusLabel.textColor = HellboyTheme.keyTextMutedUI
        statusLabel.textAlignment = .left
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.7
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusLabel.isAccessibilityElement = true

        configureToolbarButton(expandButton, symbol: "arrow.up.left.and.arrow.down.right", label: "خروج از حالت یک‌دست", action: #selector(expandTapped))
        configureToolbarButton(cursorLeftButton, symbol: "chevron.left", label: "حرکت نشانگر به چپ", action: #selector(cursorLeftTapped))
        configureToolbarButton(cursorRightButton, symbol: "chevron.right", label: "حرکت نشانگر به راست", action: #selector(cursorRightTapped))
        configureToolbarButton(gearButton, symbol: "slider.horizontal.3", label: "تنظیمات سریع کیبورد", action: #selector(gearTapped))
        configureToolbarButton(cancelButton, symbol: "xmark.circle.fill", label: "لغو ضبط", action: #selector(cancelTapped))
        cancelButton.tintColor = HellboyTheme.dangerUI
        cancelButton.isHidden = true
        expandButton.isHidden = true

        topBar.addArrangedSubview(statusLabel)
        topBar.addArrangedSubview(expandButton)
        topBar.addArrangedSubview(cursorLeftButton)
        topBar.addArrangedSubview(cursorRightButton)
        topBar.addArrangedSubview(gearButton)
        topBar.addArrangedSubview(cancelButton)
        rootStack.addArrangedSubview(topBar)
    }

    private func configureToolbarButton(_ button: UIButton, symbol: String, label: String, action: Selector) {
        let configuration = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        button.setImage(UIImage(systemName: symbol, withConfiguration: configuration), for: .normal)
        button.tintColor = HellboyTheme.keyTextMutedUI
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 32).isActive = true
        button.heightAnchor.constraint(equalToConstant: 28).isActive = true
        button.accessibilityLabel = label
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func configureClipboardButton() {
        clipboardButton.titleLabel?.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        clipboardButton.setTitleColor(HellboyTheme.keyTextMutedUI, for: .normal)
        clipboardButton.setTitleColor(HellboyTheme.keyTextMutedUI.withAlphaComponent(0.45), for: .disabled)
        clipboardButton.backgroundColor = HellboyTheme.surfaceUI
        clipboardButton.layer.cornerRadius = HellboyTheme.radiusSmall
        clipboardButton.layer.cornerCurve = .continuous
        clipboardButton.semanticContentAttribute = .forceRightToLeft
        clipboardButton.contentHorizontalAlignment = .right
        clipboardButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        clipboardHeight = clipboardButton.heightAnchor.constraint(equalToConstant: 22)
        clipboardHeight.isActive = true
        clipboardButton.accessibilityHint = "متن کلیپ‌بورد را در محل نشانگر درج می‌کند"
        clipboardButton.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)
        rootStack.addArrangedSubview(clipboardButton)
    }

    private func configureRowsStack() {
        rowsStack.axis = .vertical
        rowsStack.spacing = rowSpacing
        rowsStack.alignment = .fill
        rowsStack.semanticContentAttribute = .forceLeftToRight
        rootStack.addArrangedSubview(rowsStack)
    }

    private func configureQuickPanel() {
        quickPanel.isHidden = true
        quickPanel.setContentHuggingPriority(UILayoutPriority(1), for: .vertical)
        quickPanel.onChange = { [weak self] newSettings in
            self?.quickPanelChanged(newSettings)
        }
        quickPanel.onClose = { [weak self] in
            self?.closePanel()
        }
        quickPanel.onCursorStep = { [weak self] visualLeft in
            self?.stepCursor(visualLeft: visualLeft)
        }
        rootStack.addArrangedSubview(quickPanel)
    }

    // MARK: - Metrics

    private struct LayoutMetrics {
        let keyboardHeight: CGFloat
        let topBarHeight: CGFloat
        let clipboardHeight: CGFloat
        let rowSpacing: CGFloat
        let bottomRowHeight: CGFloat
        let dataRowCount: Int
        let unitHeight: CGFloat
    }

    private func currentMetrics() -> LayoutMetrics {
        let keyboardHeight = CGFloat(settings.keyboardHeight)
        let topBarHeight: CGFloat = settings.quickToolbar ? 28 : 22
        let clipboardHeight: CGFloat = settings.clipboardStrip ? 22 : 0
        let dataRows: Int
        switch page {
        case .letters:
            dataRows = settings.showNumberRow ? 4 : 3
        case .symbols:
            dataRows = 3
        case .emoji:
            dataRows = KeyboardLayoutData.emojiRows.count
        }
        // Top 4 + bottom 4 inside the keyboard height; rootStack spacing 4
        // appears once (no clipboard) or twice (toolbar → clipboard → rows).
        let stackGaps: CGFloat = settings.clipboardStrip ? 8 : 4
        let rowsArea = keyboardHeight - 8 - topBarHeight - stackGaps - clipboardHeight
        let totalRowsArea = max(rowsArea - bottomRowFixedHeight, 80)
        let sumUnits: CGFloat = (page == .letters && settings.showNumberRow) ? 3.72 : CGFloat(dataRows)
        let count = CGFloat(dataRows)
        var spacing = rowSpacing
        var unit = (totalRowsArea - spacing * count) / sumUnits
        if unit > 46 {
            // Keep native key height (~43pt) and let the extra height breathe
            // into the gaps between rows instead of giant keys.
            unit = 46
            let leftover = totalRowsArea - unit * sumUnits
            spacing = min(max(leftover / count, rowSpacing), 18)
        }
        unit = min(max(unit, 24), 46)
        return LayoutMetrics(
            keyboardHeight: keyboardHeight,
            topBarHeight: topBarHeight,
            clipboardHeight: clipboardHeight,
            rowSpacing: spacing,
            bottomRowHeight: bottomRowFixedHeight,
            dataRowCount: dataRows,
            unitHeight: unit
        )
    }

    private func applyMetrics() {
        let metrics = currentMetrics()
        let safeBottom = view.safeAreaInsets.bottom
        heightConstraint.constant = metrics.keyboardHeight + safeBottom
        bottomConstraint.constant = -(safeBottom + 4)
        topBarHeight.constant = metrics.topBarHeight
        clipboardHeight.constant = settings.clipboardStrip ? 22 : 0
        rowsStack.spacing = metrics.rowSpacing
        for spec in rowHeightSpecs {
            spec.constraint.constant = metrics.unitHeight * spec.unit
        }
        bottomRowHeight?.constant = metrics.bottomRowHeight
        view.setNeedsLayout()
    }

    private func applyOneHanded() {
        let width = view.bounds.width
        guard width > 0 else { return }
        let inset = width * 0.17
        switch settings.oneHanded {
        case .off:
            leadingConstraint.constant = sideInset
            trailingConstraint.constant = -sideInset
        case .left:
            leadingConstraint.constant = sideInset
            trailingConstraint.constant = -(inset + sideInset)
        case .right:
            leadingConstraint.constant = inset + sideInset
            trailingConstraint.constant = -sideInset
        }
        expandButton.isHidden = settings.oneHanded == .off
    }

    private func applyChrome() {
        let toolbar = settings.quickToolbar
        cursorLeftButton.isHidden = !toolbar
        cursorRightButton.isHidden = !toolbar
        gearButton.isHidden = !toolbar
        expandButton.isHidden = settings.oneHanded == .off
        cancelButton.isHidden = mode == .idle
        clipboardButton.isHidden = !settings.clipboardStrip || isPanelOpen
        rowsStack.isHidden = isPanelOpen
        quickPanel.isHidden = !isPanelOpen
        gearButton.tintColor = isPanelOpen ? accentUI : HellboyTheme.keyTextMutedUI
    }

    // MARK: - Building rows

    private func stopBackspaceRepeat() {
        backspaceTimer?.invalidate()
        backspaceTimer = nil
        backspaceTicks = 0
        backspaceWordMode = false
    }

    private func buildRows() {
        stopBackspaceRepeat()
        keycapPopup.hide()
        rowsStack.arrangedSubviews.forEach { subview in
            rowsStack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
        rowHeightSpecs.removeAll()
        shiftEntries.removeAll()
        shiftButton = nil
        spaceControl = nil
        bottomRowHeight = nil

        guard !isPanelOpen else {
            applyMetrics()
            return
        }

        let metrics = currentMetrics()

        if page == .letters && settings.showNumberRow {
            let specs = KeyboardLayoutData.numberRow(language: language)
            rowsStack.addArrangedSubview(makeRow(specs, unit: 0.72, metrics: metrics))
        }
        for rowSpecs in KeyboardLayoutData.letterRows(language: language, page: page, shifted: shifted) {
            rowsStack.addArrangedSubview(makeRow(rowSpecs, unit: 1, metrics: metrics))
        }
        rowsStack.addArrangedSubview(makeBottomRow(metrics: metrics))
        applyMetrics()
    }

    private func makeRow(_ specs: [KeySpec], unit: CGFloat, metrics: LayoutMetrics) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .fill
        row.distribution = .fillEqually
        row.semanticContentAttribute = .forceLeftToRight

        let rowHeight = metrics.unitHeight * unit
        let heightConstraint = row.heightAnchor.constraint(equalToConstant: rowHeight)
        heightConstraint.isActive = true
        rowHeightSpecs.append((heightConstraint, unit))

        for spec in specs {
            row.addArrangedSubview(makeButton(for: spec, rowHeight: rowHeight))
        }
        return row
    }

    private func makeButton(for spec: KeySpec, rowHeight: CGFloat) -> KeyboardKeyButton {
        let baseFont = fontSize(for: spec, rowHeight: rowHeight)
        var emphasized = false
        if case .shift = spec.action {
            emphasized = shifted
        }
        let compact = settings.compactKeyLabels
        let button = KeyboardKeyButton(
            spec: spec,
            fontSize: baseFont,
            borderEnabled: settings.showKeyBorders,
            accentColor: accentUI,
            emphasized: emphasized,
            compact: compact
        )

        switch spec.action {
        case .insert:
            // Instant insertion on touchDown like the stock keyboard.
            button.addTarget(self, action: #selector(insertKeyDown(_:)), for: .touchDown)
            for event in [UIControl.Event.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit] {
                button.addTarget(self, action: #selector(keyLifted(_:)), for: event)
            }
        case .backspace:
            button.addTarget(self, action: #selector(backspaceDown(_:)), for: .touchDown)
            for event in [UIControl.Event.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit] {
                button.addTarget(self, action: #selector(backspaceUp(_:)), for: event)
            }
        default:
            button.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)
        }

        if case .shift = spec.action {
            shiftButton = button
        }

        if language == .english, page == .letters, spec.style == .letter,
           case .insert(let lower) = spec.action, lower.count == 1 {
            shiftEntries.append(
                ShiftEntry(
                    button: button,
                    lower: lower.lowercased(),
                    upper: lower.uppercased(),
                    fontSize: baseFont,
                    compact: compact
                )
            )
        }
        return button
    }

    private func fontSize(for spec: KeySpec, rowHeight: CGFloat) -> CGFloat {
        if page == .emoji {
            return min(max(rowHeight * 0.54, 16), 26)
        }
        switch spec.style {
        case .accent:
            return min(max(rowHeight * 0.46, 14), 22)
        case .function:
            return min(max(rowHeight * 0.36, 11), 16)
        case .letter:
            return min(max(rowHeight * 0.5, 15), 24)
        }
    }

    private func makeBottomRow(metrics: LayoutMetrics) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .fill
        row.distribution = .fill
        row.semanticContentAttribute = .forceLeftToRight

        let height = metrics.bottomRowHeight
        let heightConstraint = row.heightAnchor.constraint(equalToConstant: height)
        heightConstraint.isActive = true
        bottomRowHeight = heightConstraint

        let pageTitle: String
        switch page {
        case .letters: pageTitle = "123"
        case .symbols, .emoji: pageTitle = "ABC"
        }
        let pageSpec = KeySpec(id: "page-toggle", title: pageTitle, systemImage: nil, action: .pageToggle, style: .function)
        let pageButton = makeButton(for: pageSpec, rowHeight: height)
        pageButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
        row.addArrangedSubview(pageButton)

        let languageSpec = KeySpec(id: "language-toggle", title: language.shortLabel, systemImage: nil, action: .languageToggle, style: .function)
        let languageButton = makeButton(for: languageSpec, rowHeight: height)
        languageButton.widthAnchor.constraint(equalToConstant: 40).isActive = true
        row.addArrangedSubview(languageButton)

        if page == .letters && language == .persian && settings.showZWNJKey {
            let zwnjSpec = KeySpec(id: "zwnj", title: "نیم‌فاصله", systemImage: nil, action: .insert(KeyboardLayoutData.zwnj), style: .function)
            let zwnjButton = makeButton(for: zwnjSpec, rowHeight: height)
            zwnjButton.widthAnchor.constraint(equalToConstant: 58).isActive = true
            zwnjButton.accessibilityLabel = "نیم‌فاصله"
            row.addArrangedSubview(zwnjButton)
        } else if page == .letters && language == .english {
            let dotSpec = KeyboardLayoutData.characterKey(".", idPrefix: "en-dot")
            let dotButton = makeButton(for: dotSpec, rowHeight: height)
            dotButton.widthAnchor.constraint(equalToConstant: 36).isActive = true
            row.addArrangedSubview(dotButton)
        }

        if page != .letters {
            // Symbol and emoji rows have no inline backspace, so give the
            // bottom row its own generous backspace target.
            let backspaceButton = makeButton(for: KeyboardLayoutData.backspaceKey, rowHeight: height)
            backspaceButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
            row.addArrangedSubview(backspaceButton)
        }

        let emojiSpec = KeySpec(
            id: "emoji-toggle",
            title: "",
            systemImage: page == .emoji ? "keyboard" : "face.smiling",
            action: .emojiToggle,
            style: .function
        )
        let emojiButton = makeButton(for: emojiSpec, rowHeight: height)
        emojiButton.widthAnchor.constraint(equalToConstant: 40).isActive = true
        emojiButton.accessibilityLabel = page == .emoji ? "بازگشت به حروف" : "ایموجی‌ها"
        row.addArrangedSubview(emojiButton)

        let micSpec = KeySpec(
            id: "mic",
            title: "",
            systemImage: mode == .recording ? "stop.fill" : "mic.fill",
            action: .mic,
            style: .accent
        )
        let micButton = makeButton(for: micSpec, rowHeight: height)
        micButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
        micButton.accessibilityLabel = mode == .recording ? "توقف ضبط" : "شروع ضبط صدا"
        row.addArrangedSubview(micButton)

        let spaceHeight = height
        let spaceFont = min(max(spaceHeight * 0.36, 12), 16)
        let space = SpaceKeyControl(
            title: KeyboardLayoutData.spaceTitle(language: language),
            fontSize: spaceFont,
            borderEnabled: settings.showKeyBorders,
            compact: settings.compactKeyLabels
        )
        space.dragEnabled = settings.spaceCursorDrag
        // Visual direction: dragging right moves the caret right. In Persian
        // (RTL) moving right is logically backward, so the sign flips.
        space.dragDirection = language == .persian ? -1 : 1
        space.dragStepDistance = 14 / CGFloat(max(settings.spaceCursorSensitivity, 0.1))
        space.onTap = { [weak self] in self?.handleSpaceTap() }
        space.onCursorStep = { [weak self] delta in self?.moveCursor(by: delta) }
        space.setContentHuggingPriority(UILayoutPriority(1), for: .horizontal)
        space.setContentCompressionResistancePriority(UILayoutPriority(1), for: .horizontal)
        row.addArrangedSubview(space)
        spaceControl = space

        let returnSpec = KeySpec(
            id: "return",
            title: KeyboardLayoutData.returnTitle(language: language),
            systemImage: nil,
            action: .ret,
            style: .accent
        )
        let returnButton = makeButton(for: returnSpec, rowHeight: height)
        returnButton.widthAnchor.constraint(equalToConstant: 54).isActive = true
        row.addArrangedSubview(returnButton)

        return row
    }

    // MARK: - Feedback

    private func playKeyFeedback() {
        if settings.hapticEnabled {
            haptics.keyTap(intensity: settings.hapticIntensity)
        }
        if settings.keyClickSound {
            UIDevice.current.playInputClick()
        }
    }

    // MARK: - Key actions

    @objc private func insertKeyDown(_ sender: KeyboardKeyButton) {
        guard let action = sender.keyAction, case .insert(let text) = action else { return }
        playKeyFeedback()

        if settings.keyPressPopup, text.count <= 2, let title = sender.title(for: .normal), !title.isEmpty {
            let keyFrame = view.convert(sender.bounds, from: sender)
            let pointSize = sender.titleLabel?.font.pointSize ?? 20
            keycapPopup.show(title: title, keyFrame: keyFrame, in: view, fontSize: pointSize)
        }

        textDocumentProxy.insertText(text)

        if shifted && language == .english && page == .letters {
            // Single-shot shift: drop back to lowercase without rebuilding views.
            shifted = false
            refreshShiftInPlace()
        }
        updateAutoShiftFromContext()
    }

    @objc private func keyLifted(_ sender: KeyboardKeyButton) {
        keycapPopup.hide()
    }

    @objc private func keyTapped(_ sender: KeyboardKeyButton) {
        guard let action = sender.keyAction else { return }
        switch action {
        case .insert:
            insertKeyDown(sender)
        case .backspace:
            break
        case .shift:
            playKeyFeedback()
            shifted.toggle()
            refreshShiftInPlace()
        case .pageToggle:
            playKeyFeedback()
            switch page {
            case .letters:
                switchPage(.symbols)
            case .symbols, .emoji:
                switchPage(.letters)
            }
        case .emojiToggle:
            playKeyFeedback()
            switchPage(page == .emoji ? .letters : .emoji)
        case .languageToggle:
            playKeyFeedback()
            language = (language == .persian) ? .english : .persian
            page = .letters
            shifted = (language == .english && settings.autoCapitalization) ? shouldAutoCapitalize() : false
            buildRows()
        case .space:
            handleSpaceTap()
        case .ret:
            playKeyFeedback()
            textDocumentProxy.insertText("\n")
        case .mic:
            playKeyFeedback()
            micTapped()
        }
    }

    private func switchPage(_ newPage: KeyboardPage) {
        page = newPage
        shifted = (language == .english && page == .letters && settings.autoCapitalization) ? shouldAutoCapitalize() : false
        buildRows()
    }

    // MARK: - Shift & auto-capitalization

    private func refreshShiftInPlace() {
        let compact = settings.compactKeyLabels
        for entry in shiftEntries {
            entry.button.updateTitle(shifted ? entry.upper : entry.lower, fontSize: entry.fontSize, compact: compact)
        }
        if let shiftButton {
            let unit = currentMetrics().unitHeight
            let shiftSpec = KeyboardLayoutData.shiftKey(active: shifted)
            shiftButton.setEmphasized(shifted)
            shiftButton.updateTitle(
                "",
                systemImage: shifted ? "shift.fill" : "shift",
                fontSize: fontSize(for: shiftSpec, rowHeight: unit),
                compact: compact
            )
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoShiftFromContext()
    }

    private func updateAutoShiftFromContext() {
        guard settings.autoCapitalization, language == .english, page == .letters else { return }
        let desired = shouldAutoCapitalize()
        if desired != shifted {
            shifted = desired
            refreshShiftInPlace()
        }
    }

    private func shouldAutoCapitalize() -> Bool {
        guard let context = textDocumentProxy.documentContextBeforeInput else { return true }
        if context.isEmpty { return true }
        let trimmed = context.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        if let last = trimmed.last, ".!?؟\n".contains(last) { return true }
        return false
    }

    // MARK: - Space & double-space period

    private func handleSpaceTap() {
        playKeyFeedback()
        if settings.doubleSpacePeriod,
           let context = textDocumentProxy.documentContextBeforeInput,
           context.hasSuffix(" ") {
            let characters = Array(context)
            if characters.count >= 2 {
                let beforeSpace = characters[characters.count - 2]
                if beforeSpace.isLetter || beforeSpace.isNumber {
                    // "word " + space → "word. " (one clean replace, no double space left)
                    textDocumentProxy.deleteBackward()
                    textDocumentProxy.insertText(". ")
                    if language == .english && settings.autoCapitalization {
                        shifted = true
                        refreshShiftInPlace()
                    }
                    return
                }
            }
        }
        textDocumentProxy.insertText(" ")
    }

    // MARK: - Cursor movement

    /// Moves the caret by logical characters; positive = forward in the string.
    /// `adjustTextPosition` uses logical order: in Persian (RTL) forward moves
    /// the caret visually left, in English forward moves it visually right.
    private func moveCursor(by logicalDelta: Int) {
        guard logicalDelta != 0 else { return }
        textDocumentProxy.adjustTextPosition(byCharacterOffset: logicalDelta)
        if settings.hapticEnabled {
            haptics.cursorTick()
        }
    }

    /// Dedicated toolbar arrows move the caret in the direction they point on
    /// screen regardless of the text direction.
    private func stepCursor(visualLeft: Bool) {
        let forward: Bool
        if language == .persian {
            // RTL: visually left = forward.
            forward = visualLeft
        } else {
            // LTR: visually right = forward.
            forward = !visualLeft
        }
        moveCursor(by: forward ? 1 : -1)
    }

    @objc private func cursorLeftTapped() {
        stepCursor(visualLeft: true)
    }

    @objc private func cursorRightTapped() {
        stepCursor(visualLeft: false)
    }

    // MARK: - Backspace repeat

    private var hasDeletableText: Bool {
        textDocumentProxy.hasText
    }

    private func deleteOneBackward() {
        guard textDocumentProxy.hasText else { return }
        // deleteBackward removes one grapheme cluster, so surrogate pairs,
        // ZWJ emoji and Persian letters with ZWNJ behave like the system keyboard.
        textDocumentProxy.deleteBackward()
    }

    private func deleteWordBackward() {
        guard textDocumentProxy.hasText else { return }
        guard let context = textDocumentProxy.documentContextBeforeInput, !context.isEmpty else {
            deleteOneBackward()
            return
        }
        let characters = Array(context)
        var index = characters.count
        while index > 0, characters[index - 1].isWhitespace {
            index -= 1
        }
        if index == 0 {
            // Only whitespace before the caret: remove it all.
            for _ in 0..<characters.count where textDocumentProxy.hasText {
                textDocumentProxy.deleteBackward()
            }
            return
        }
        while index > 0 {
            let character = characters[index - 1]
            if character.isWhitespace || character.isPunctuation || character.isSymbol {
                break
            }
            index -= 1
        }
        let count = characters.count - index
        if count == 0 {
            deleteOneBackward()
            return
        }
        for _ in 0..<count where textDocumentProxy.hasText {
            textDocumentProxy.deleteBackward()
        }
    }

    @objc private func backspaceDown(_ sender: KeyboardKeyButton) {
        stopBackspaceRepeat()
        playKeyFeedback()
        deleteOneBackward()
        guard hasDeletableText else { return }
        let timer = Timer(
            timeInterval: 0.42,
            target: self,
            selector: #selector(backspaceRepeatStarted),
            userInfo: nil,
            repeats: false
        )
        RunLoop.main.add(timer, forMode: .common)
        backspaceTimer = timer
    }

    @objc private func backspaceRepeatStarted() {
        backspaceTicks = 0
        if hasDeletableText {
            scheduleBackspaceTick(0.085)
        }
    }

    private func scheduleBackspaceTick(_ interval: TimeInterval) {
        let timer = Timer(
            timeInterval: interval,
            target: self,
            selector: #selector(backspaceTick),
            userInfo: nil,
            repeats: false
        )
        RunLoop.main.add(timer, forMode: .common)
        backspaceTimer = timer
    }

    @objc private func backspaceTick() {
        backspaceTicks += 1
        if backspaceTicks >= 22 {
            backspaceWordMode = true
        }
        if backspaceWordMode {
            deleteWordBackward()
        } else {
            deleteOneBackward()
        }
        guard hasDeletableText else {
            stopBackspaceRepeat()
            return
        }
        let next: TimeInterval
        if backspaceWordMode {
            next = 0.11
        } else if backspaceTicks >= 8 {
            next = 0.045
        } else {
            next = 0.085
        }
        scheduleBackspaceTick(next)
    }

    @objc private func backspaceUp(_ sender: KeyboardKeyButton) {
        stopBackspaceRepeat()
    }

    // MARK: - Quick settings panel

    @objc private func gearTapped() {
        playKeyFeedback()
        isPanelOpen.toggle()
        if isPanelOpen {
            quickPanel.update(settings: settings)
            applyChrome()
        } else {
            applyChrome()
            buildRows()
        }
        applyMetrics()
    }

    private func closePanel() {
        guard isPanelOpen else { return }
        isPanelOpen = false
        applyChrome()
        buildRows()
    }

    private func quickPanelChanged(_ newSettings: KeyboardSettings) {
        var clamped = newSettings
        clamped.clamp()
        guard clamped != settings else { return }
        let old = settings
        settings = clamped
        KeyboardSettingsStore.save(settings)

        var heightOnly = old
        heightOnly.keyboardHeight = settings.keyboardHeight
        if heightOnly == settings {
            // Live height drag: only metrics change, no view rebuild.
            applyMetrics()
            applyOneHanded()
        } else {
            applyChrome()
            applyOneHanded()
            if isPanelOpen {
                applyMetrics()
            } else {
                buildRows()
            }
        }
        quickPanel.update(settings: settings)
    }

    @objc private func expandTapped() {
        playKeyFeedback()
        settings.oneHanded = .off
        KeyboardSettingsStore.save(settings)
        applyOneHanded()
        applyChrome()
        quickPanel.update(settings: settings)
    }

    // MARK: - Settings sync

    private func reloadSettingsFromDisk() {
        let loaded = KeyboardSettingsStore.load()
        guard loaded != settings else { return }
        settings = loaded
        applySettingsChange()
    }

    private func applySettingsChange() {
        applyChrome()
        applyOneHanded()
        if isPanelOpen {
            quickPanel.update(settings: settings)
            applyMetrics()
        } else {
            buildRows()
        }
    }

    private func syncSettingsFromHostApp() {
        guard hasFullAccess else { return }
        SettingsClient.fetch { [weak self] remote in
            guard let self, var merged = remote else { return }
            merged.clamp()
            guard merged != self.settings else { return }
            self.settings = merged
            KeyboardSettingsStore.save(merged)
            self.applySettingsChange()
        }
    }

    // MARK: - Clipboard

    @objc private func pasteTapped() {
        guard hasFullAccess else {
            setStatus("برای چسباندن، دسترسی کامل لازم است")
            return
        }
        guard let string = UIPasteboard.general.string, !string.isEmpty else {
            setStatus("کلیپ‌بورد خالی است")
            refreshClipboardStrip()
            return
        }
        playKeyFeedback()
        textDocumentProxy.insertText(string)
        setStatus("از کلیپ‌بورد چسبانده شد")
    }

    private func refreshClipboardStrip() {
        let title = KeyboardLayoutData.clipboardTitle(
            hasFullAccess: hasFullAccess,
            hasStrings: UIPasteboard.general.hasStrings
        )
        clipboardButton.setTitle(title, for: .normal)
        clipboardButton.isEnabled = hasFullAccess && UIPasteboard.general.hasStrings
        clipboardButton.accessibilityLabel = title
    }

    // MARK: - Voice trigger

    @objc private func cancelTapped() {
        timeoutToken = UUID()
        mode = .idle
        HellboyDarwinCenter.shared.post(HellboyFlowIPC.cancel)
        setStatus("ضبط لغو شد")
        refreshAfterModeChange()
    }

    private func micTapped() {
        switch mode {
        case .idle:
            if sessionActive {
                mode = .recording
                setStatus("در حال ضبط…")
                HellboyDarwinCenter.shared.post(HellboyFlowIPC.start)
                refreshAfterModeChange()
            } else {
                openHostApp()
            }
        case .recording:
            mode = .processing
            setStatus("در حال پردازش…")
            HellboyDarwinCenter.shared.post(HellboyFlowIPC.stop)
            refreshAfterModeChange()
            scheduleProcessingTimeout()
        case .processing:
            break
        }
    }

    private func refreshAfterModeChange() {
        applyChrome()
        if isPanelOpen {
            applyMetrics()
        } else {
            buildRows()
        }
    }

    private func openHostApp() {
        guard hasFullAccess else {
            setStatus("برای اتصال، دسترسی کامل را روشن کن")
            return
        }
        guard let url = URL(string: "\(HellboyFlowIPC.urlScheme)://voice") else { return }
        setStatus("در حال باز کردن برنامه…")
        extensionContext?.open(url) { [weak self] success in
            Task { @MainActor in
                guard let self else { return }
                if success {
                    self.setStatus("برنامه باز شد؛ دوباره میکروفون را بزن")
                } else {
                    self.setStatus("برنامه HellboyKeys را دستی باز کن")
                }
            }
        }
    }

    private func scheduleProcessingTimeout() {
        let token = UUID()
        timeoutToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in
            Task { @MainActor in
                guard let self, self.timeoutToken == token, self.mode == .processing else { return }
                self.mode = .idle
                self.setStatus("پاسخی از برنامه نرسید")
                self.refreshAfterModeChange()
            }
        }
    }

    // MARK: - IPC

    private func wireIPC() {
        let center = HellboyDarwinCenter.shared
        center.on(HellboyFlowIPC.pong) { [weak self] in
            Task { @MainActor in self?.handlePong() }
        }
        center.on(HellboyFlowIPC.done) { [weak self] in
            Task { @MainActor in self?.handleDone() }
        }
        center.on(HellboyFlowIPC.fail) { [weak self] in
            Task { @MainActor in self?.handleFail() }
        }
    }

    private func pingSession() {
        guard hasFullAccess else {
            sessionActive = false
            if mode == .idle {
                setStatus("دسترسی کامل خاموش است")
            }
            return
        }
        awaitingPong = true
        let token = UUID()
        pingToken = token
        HellboyDarwinCenter.shared.post(HellboyFlowIPC.ping)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            Task { @MainActor in
                guard let self, self.pingToken == token, self.awaitingPong else { return }
                self.awaitingPong = false
                self.sessionActive = false
                if self.mode == .idle {
                    self.setStatus("برنامه باز نیست؛ میکروفون را بزن")
                }
            }
        }
    }

    private func handlePong() {
        awaitingPong = false
        sessionActive = true
        if mode == .idle {
            setStatus("آماده")
        }
    }

    private func handleDone() {
        timeoutToken = UUID()
        ResultClient.fetch { [weak self] text in
            guard let self else { return }
            self.mode = .idle
            defer { self.refreshAfterModeChange() }
            guard let text, !text.isEmpty else {
                self.setStatus("متنی از برنامه نرسید")
                return
            }
            self.textDocumentProxy.insertText(text)
            self.setStatus("متن درج شد")
            self.updateAutoShiftFromContext()
        }
    }

    private func handleFail() {
        timeoutToken = UUID()
        ResultClient.fetch { [weak self] text in
            guard let self else { return }
            self.mode = .idle
            self.setStatus(text ?? "خطای نامشخص در برنامه")
            self.refreshAfterModeChange()
        }
    }

    // MARK: - Status

    private func setStatus(_ text: String) {
        statusLabel.text = text
        statusLabel.accessibilityLabel = text
    }
}

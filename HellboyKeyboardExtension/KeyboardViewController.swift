import UIKit

/// HellboyKeys keyboard extension.
/// iOS forbids microphone access inside a keyboard extension, so the keyboard
/// only sends Darwin notifications (start / stop / cancel) and pulls the final
/// text from the host app's loopback server — no App Group is needed.
final class KeyboardViewController: UIInputViewController {
    private enum Mode {
        case idle
        case recording
        case processing
    }

    // State
    private var language: KeyboardLanguage = .persian
    private var page: KeyboardPage = .letters
    private var shifted = false
    private var mode: Mode = .idle
    private var sessionActive = false
    private var awaitingPong = false
    private var pingToken: UUID?
    private var timeoutToken: UUID?

    // Views
    private let rootStack = UIStackView()
    private let topBar = UIStackView()
    private let statusLabel = UILabel()
    private let suggestionStack = UIStackView()
    private let cancelButton = UIButton(type: .system)
    private let clipboardButton = UIButton(type: .system)
    private let rowsStack = UIStackView()
    private var heightConstraint: NSLayoutConstraint!
    private var bottomConstraint: NSLayoutConstraint!

    // Spacebar cursor drag state
    private var cursorAccumulated: CGFloat = 0
    private var cursorSteps = 0

    private let feedback = UIImpactFeedbackGenerator(style: .light)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = HellboyTheme.charcoalUI
        view.semanticContentAttribute = .forceLeftToRight

        configureRoot()
        configureTopBar()
        configureClipboardButton()
        configureRowsStack()

        rootStack.addArrangedSubview(topBar)
        rootStack.addArrangedSubview(clipboardButton)
        rootStack.addArrangedSubview(rowsStack)

        wireIPC()
        render()
        setStatus("آماده")
        refreshClipboardStrip()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshClipboardStrip()
        pingSession()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        let bottom = view.safeAreaInsets.bottom
        bottomConstraint.constant = -(bottom > 0 ? bottom + 4 : 6)
        heightConstraint.constant = 286 + bottom
    }

    // MARK: - Layout scaffolding

    private func configureRoot() {
        rootStack.axis = .vertical
        rootStack.spacing = 4
        rootStack.alignment = .fill
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)

        heightConstraint = view.heightAnchor.constraint(equalToConstant: 286)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true

        bottomConstraint = rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6)
        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            bottomConstraint
        ])
    }

    private func configureTopBar() {
        topBar.axis = .horizontal
        topBar.alignment = .center
        topBar.spacing = 6
        topBar.semanticContentAttribute = .forceRightToLeft
        topBar.heightAnchor.constraint(equalToConstant: 28).isActive = true

        statusLabel.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        statusLabel.textColor = HellboyTheme.keyTextMutedUI
        statusLabel.textAlignment = .right
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.65
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusLabel.isAccessibilityElement = true

        suggestionStack.axis = .horizontal
        suggestionStack.spacing = 3
        suggestionStack.alignment = .center
        for _ in 0..<3 {
            let chip = UILabel()
            chip.text = "…"
            chip.font = UIFont.systemFont(ofSize: 12, weight: .bold)
            chip.textColor = HellboyTheme.keyTextMutedUI
            chip.textAlignment = .center
            chip.backgroundColor = HellboyTheme.surfaceUI
            chip.layer.cornerRadius = 5
            chip.layer.masksToBounds = true
            chip.translatesAutoresizingMaskIntoConstraints = false
            chip.widthAnchor.constraint(equalToConstant: 30).isActive = true
            chip.heightAnchor.constraint(equalToConstant: 22).isActive = true
            chip.isAccessibilityElement = true
            chip.accessibilityLabel = "پیشنهاد واژه در فاز ۲"
            suggestionStack.addArrangedSubview(chip)
        }

        let cancelConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        cancelButton.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: cancelConfiguration), for: .normal)
        cancelButton.tintColor = HellboyTheme.dangerUI
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.widthAnchor.constraint(equalToConstant: 26).isActive = true
        cancelButton.isHidden = true
        cancelButton.accessibilityLabel = "لغو ضبط"
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)

        topBar.addArrangedSubview(statusLabel)
        topBar.addArrangedSubview(suggestionStack)
        topBar.addArrangedSubview(cancelButton)
    }

    private func configureClipboardButton() {
        clipboardButton.titleLabel?.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        clipboardButton.setTitleColor(HellboyTheme.keyTextMutedUI, for: .normal)
        clipboardButton.setTitleColor(HellboyTheme.keyTextMutedUI.withAlphaComponent(0.45), for: .disabled)
        clipboardButton.backgroundColor = HellboyTheme.surfaceUI
        clipboardButton.layer.cornerRadius = HellboyTheme.radiusSmall
        clipboardButton.semanticContentAttribute = .forceRightToLeft
        clipboardButton.contentHorizontalAlignment = .right
        clipboardButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        clipboardButton.heightAnchor.constraint(equalToConstant: 24).isActive = true
        clipboardButton.accessibilityHint = "متن کلیپ‌بورد را در محل نشانگر درج می‌کند"
        clipboardButton.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)
    }

    private func configureRowsStack() {
        rowsStack.axis = .vertical
        rowsStack.spacing = 4
        rowsStack.alignment = .fill
        rowsStack.semanticContentAttribute = .forceLeftToRight
    }

    // MARK: - Rendering

    private func render() {
        rowsStack.arrangedSubviews.forEach { subview in
            rowsStack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }

        rowsStack.addArrangedSubview(makeRow(KeyboardLayoutData.numberRow(language: language), height: 32, fillEqually: true))
        for row in KeyboardLayoutData.letterRows(language: language, page: page, shifted: shifted) {
            rowsStack.addArrangedSubview(makeRow(row, height: 40, fillEqually: true))
        }
        rowsStack.addArrangedSubview(makeBottomRow())

        cancelButton.isHidden = (mode == .idle)
    }

    private func makeRow(_ specs: [KeySpec], height: CGFloat, fillEqually: Bool) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 4
        row.alignment = .fill
        row.distribution = fillEqually ? .fillEqually : .fill
        row.semanticContentAttribute = .forceLeftToRight
        row.heightAnchor.constraint(equalToConstant: height).isActive = true

        for spec in specs {
            let button = makeButton(for: spec)
            row.addArrangedSubview(button)
        }
        return row
    }

    private func makeButton(for spec: KeySpec) -> KeyboardKeyButton {
        let button = KeyboardKeyButton(spec: spec, fontSize: fontSize(for: spec))
        button.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)
        return button
    }

    private func fontSize(for spec: KeySpec) -> CGFloat {
        switch spec.style {
        case .accent:
            return 18
        case .function:
            return spec.title.count > 1 ? 11 : 13
        case .letter:
            return spec.title.count > 1 ? 14 : 19
        }
    }

    private func makeBottomRow() -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 4
        row.alignment = .fill
        row.distribution = .fill
        row.semanticContentAttribute = .forceLeftToRight
        row.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let pageSpec = KeySpec(
            id: "page-toggle",
            title: page == .letters ? "123" : "ABC",
            systemImage: nil,
            action: .pageToggle,
            style: .function
        )
        let pageButton = makeButton(for: pageSpec)
        pageButton.widthAnchor.constraint(equalToConstant: 42).isActive = true
        row.addArrangedSubview(pageButton)

        let languageSpec = KeySpec(
            id: "language-toggle",
            title: language.shortLabel,
            systemImage: nil,
            action: .languageToggle,
            style: .function
        )
        let languageButton = makeButton(for: languageSpec)
        languageButton.widthAnchor.constraint(equalToConstant: 40).isActive = true
        row.addArrangedSubview(languageButton)

        if language == .persian {
            let zwnjSpec = KeySpec(
                id: "zwnj",
                title: "نیم‌فاصله",
                systemImage: nil,
                action: .insert(KeyboardLayoutData.zwnj),
                style: .function
            )
            let zwnjButton = makeButton(for: zwnjSpec)
            zwnjButton.widthAnchor.constraint(equalToConstant: 56).isActive = true
            zwnjButton.accessibilityLabel = "نیم‌فاصله"
            row.addArrangedSubview(zwnjButton)
        } else {
            let dotSpec = KeyboardLayoutData.characterKey(".", idPrefix: "en-dot")
            let dotButton = makeButton(for: dotSpec)
            dotButton.widthAnchor.constraint(equalToConstant: 34).isActive = true
            row.addArrangedSubview(dotButton)
        }

        let micSpec = KeySpec(
            id: "mic",
            title: "",
            systemImage: mode == .recording ? "stop.fill" : "mic.fill",
            action: .mic,
            style: .accent
        )
        let micButton = makeButton(for: micSpec)
        micButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
        micButton.accessibilityLabel = mode == .recording ? "توقف ضبط" : "شروع ضبط صدا"
        row.addArrangedSubview(micButton)

        let spaceSpec = KeySpec(
            id: "space",
            title: KeyboardLayoutData.spaceTitle(language: language),
            systemImage: nil,
            action: .space,
            style: .letter
        )
        let spaceButton = makeButton(for: spaceSpec)
        spaceButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        spaceButton.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        spaceButton.accessibilityHint = "برای جابه‌جایی نشانگر، انگشت را روی آن بکش"
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleSpacePan(_:)))
        pan.cancelsTouchesInView = true
        spaceButton.addGestureRecognizer(pan)
        row.addArrangedSubview(spaceButton)

        let returnSpec = KeySpec(
            id: "return",
            title: KeyboardLayoutData.returnTitle(language: language),
            systemImage: nil,
            action: .ret,
            style: .function
        )
        let returnButton = makeButton(for: returnSpec)
        returnButton.widthAnchor.constraint(equalToConstant: 52).isActive = true
        row.addArrangedSubview(returnButton)

        return row
    }

    // MARK: - Key actions

    @objc private func keyTapped(_ sender: KeyboardKeyButton) {
        guard let action = sender.keyAction else { return }
        feedback.impactOccurred(intensity: 0.6)
        UIDevice.current.playInputClick()

        switch action {
        case .insert(let text):
            textDocumentProxy.insertText(text)
            if language == .english && shifted {
                shifted = false
                render()
            }
        case .backspace:
            textDocumentProxy.deleteBackward()
        case .shift:
            shifted.toggle()
            render()
        case .pageToggle:
            page = (page == .letters) ? .symbols : .letters
            render()
        case .languageToggle:
            language = (language == .persian) ? .english : .persian
            page = .letters
            shifted = false
            render()
        case .space:
            textDocumentProxy.insertText(" ")
        case .ret:
            textDocumentProxy.insertText("\n")
        case .mic:
            micTapped()
        }
    }

    @objc private func cancelTapped() {
        timeoutToken = UUID()
        mode = .idle
        HellboyDarwinCenter.shared.post(HellboyFlowIPC.cancel)
        setStatus("ضبط لغو شد")
        render()
    }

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
        textDocumentProxy.insertText(string)
        setStatus("از کلیپ‌بورد چسبانده شد")
    }

    @objc private func handleSpacePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            cursorAccumulated = 0
            cursorSteps = 0
        case .changed:
            cursorAccumulated += gesture.translation(in: view).x
            gesture.setTranslation(.zero, in: view)
            let steps = Int(cursorAccumulated / 16)
            let delta = steps - cursorSteps
            if delta != 0 {
                textDocumentProxy.adjustTextPosition(byCharacterOffset: delta)
                cursorSteps = steps
            }
        case .ended, .cancelled, .failed:
            cursorAccumulated = 0
            cursorSteps = 0
        default:
            break
        }
    }

    // MARK: - Voice trigger

    private func micTapped() {
        switch mode {
        case .idle:
            if sessionActive {
                mode = .recording
                setStatus("در حال ضبط…")
                HellboyDarwinCenter.shared.post(HellboyFlowIPC.start)
                render()
            } else {
                openHostApp()
            }
        case .recording:
            mode = .processing
            setStatus("در حال پردازش…")
            HellboyDarwinCenter.shared.post(HellboyFlowIPC.stop)
            render()
            scheduleProcessingTimeout()
        case .processing:
            break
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            Task { @MainActor in
                guard let self, self.timeoutToken == token, self.mode == .processing else { return }
                self.mode = .idle
                self.setStatus("پاسخی از برنامه نرسید")
                self.render()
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
            defer { self.render() }
            guard let text, !text.isEmpty else {
                self.setStatus("متنی از برنامه نرسید")
                return
            }
            self.textDocumentProxy.insertText(text)
            self.setStatus("متن درج شد")
        }
    }

    private func handleFail() {
        timeoutToken = UUID()
        ResultClient.fetch { [weak self] text in
            guard let self else { return }
            self.mode = .idle
            self.setStatus(text ?? "خطای نامشخص در برنامه")
            self.render()
        }
    }

    // MARK: - Status & clipboard

    private func setStatus(_ text: String) {
        statusLabel.text = text
        statusLabel.accessibilityLabel = text
    }

    private func refreshClipboardStrip() {
        let title = KeyboardLayoutData.clipboardTitle(hasFullAccess: hasFullAccess, hasStrings: UIPasteboard.general.hasStrings)
        clipboardButton.setTitle(title, for: .normal)
        clipboardButton.isEnabled = hasFullAccess && UIPasteboard.general.hasStrings
        clipboardButton.accessibilityLabel = title
    }
}

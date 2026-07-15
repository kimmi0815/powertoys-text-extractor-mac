import AppKit

@MainActor
final class ShortcutRecorderWindowController: NSWindowController, NSWindowDelegate {
    var onChange: ((HotKeyDefinition) -> Bool)?

    private let shortcutButton = NSButton()
    private let errorLabel = NSTextField(labelWithString: "")
    private var current: HotKeyDefinition
    private var eventMonitor: Any?
    private var isRecording = false

    init(current: HotKeyDefinition) {
        self.current = current
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 210),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.shortcutTitle
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        window.delegate = self
        configureContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        stopRecording()
        shortcutButton.title = current.displayString
        errorLabel.stringValue = ""
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        stopRecording()
    }

    private func configureContent() {
        guard let contentView = window?.contentView else { return }

        let title = NSTextField(labelWithString: L10n.shortcutTitle)
        title.font = .systemFont(ofSize: 18, weight: .semibold)
        let instruction = NSTextField(wrappingLabelWithString: L10n.shortcutInstruction)
        instruction.font = .systemFont(ofSize: 12.5)
        instruction.textColor = .secondaryLabelColor
        instruction.maximumNumberOfLines = 3

        shortcutButton.title = current.displayString
        shortcutButton.font = .monospacedSystemFont(ofSize: 19, weight: .medium)
        shortcutButton.bezelStyle = .rounded
        shortcutButton.controlSize = .large
        shortcutButton.target = self
        shortcutButton.action = #selector(toggleRecording)

        errorLabel.font = .systemFont(ofSize: 11.5)
        errorLabel.textColor = .systemRed

        let stack = NSStackView(views: [title, instruction, shortcutButton, errorLabel])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(18, after: instruction)
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -20),
            instruction.widthAnchor.constraint(equalTo: stack.widthAnchor),
            shortcutButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
            shortcutButton.heightAnchor.constraint(equalToConstant: 42)
        ])
    }

    @objc private func toggleRecording() {
        isRecording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        isRecording = true
        shortcutButton.title = L10n.pressShortcut
        errorLabel.stringValue = ""
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event)
            return nil
        }
    }

    private func stopRecording() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        isRecording = false
        shortcutButton.title = current.displayString
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == 53 {
            stopRecording()
            return
        }
        guard let definition = HotKeyDefinition.from(event: event) else {
            errorLabel.stringValue = L10n.shortcutNeedsModifier
            return
        }
        guard onChange?(definition) == true else {
            errorLabel.stringValue = L10n.hotKeyUnavailable
            return
        }

        current = definition
        stopRecording()
        window?.close()
    }
}

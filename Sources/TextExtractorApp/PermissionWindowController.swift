import AppKit
import CoreGraphics

@MainActor
final class PermissionWindowController: NSWindowController, NSWindowDelegate {
    var onPermissionGranted: (() -> Void)?

    private let bodyLabel = NSTextField(wrappingLabelWithString: L10n.permissionBody)
    private let primaryButton = NSButton()
    private let secondaryButton = NSButton()
    private var showsDeniedState = false

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 230),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Text Extractor"
        window.isReleasedWhenClosed = false
        window.animationBehavior = .documentWindow
        window.center()
        super.init(window: window)
        window.delegate = self
        configureContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present(denied: Bool = false) {
        showsDeniedState = denied
        updateState()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    private func configureContent() {
        guard let contentView = window?.contentView else { return }

        let icon = NSImageView(image: NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = .controlAccentColor
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 34, weight: .regular)

        let title = NSTextField(labelWithString: L10n.permissionTitle)
        title.font = .systemFont(ofSize: 18, weight: .semibold)
        bodyLabel.font = .systemFont(ofSize: 13)
        bodyLabel.textColor = .secondaryLabelColor
        bodyLabel.maximumNumberOfLines = 4

        primaryButton.bezelStyle = .rounded
        primaryButton.controlSize = .large
        primaryButton.keyEquivalent = "\r"
        primaryButton.target = self
        primaryButton.action = #selector(primaryAction)

        secondaryButton.title = L10n.notNow
        secondaryButton.bezelStyle = .rounded
        secondaryButton.target = self
        secondaryButton.action = #selector(closeWindow)

        let buttonRow = NSStackView(views: [secondaryButton, primaryButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10
        buttonRow.alignment = .centerY

        let textStack = NSStackView(views: [title, bodyLabel, buttonRow])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 12
        textStack.setCustomSpacing(20, after: bodyLabel)

        [icon, textStack].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        buttonRow.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 26),
            icon.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 30),
            icon.widthAnchor.constraint(equalToConstant: 44),
            icon.heightAnchor.constraint(equalToConstant: 44),

            textStack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 20),
            textStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -26),
            textStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 28),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24),
            bodyLabel.widthAnchor.constraint(equalTo: textStack.widthAnchor),
            buttonRow.trailingAnchor.constraint(equalTo: textStack.trailingAnchor)
        ])
    }

    private func updateState() {
        bodyLabel.stringValue = showsDeniedState ? L10n.permissionDeniedBody : L10n.permissionBody
        primaryButton.title = showsDeniedState ? L10n.openSystemSettings : L10n.allowScreenRecording
    }

    @objc private func primaryAction() {
        if CGPreflightScreenCaptureAccess() {
            close()
            onPermissionGranted?()
            return
        }

        if showsDeniedState {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
            return
        }

        let granted = CGRequestScreenCaptureAccess()
        if granted || CGPreflightScreenCaptureAccess() {
            close()
            onPermissionGranted?()
        } else {
            showsDeniedState = true
            updateState()
        }
    }

    @objc private func closeWindow() {
        close()
    }
}

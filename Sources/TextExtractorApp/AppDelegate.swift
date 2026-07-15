import AppKit
import CoreGraphics
import ServiceManagement
import TextExtractorCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var settings: AppSettings!
    private var hotKeyService: HotKeyService!
    private var coordinator: ExtractionCoordinator!
    private var permissionWindow: PermissionWindowController!
    private var shortcutWindow: ShortcutRecorderWindowController?
    private var hud: HUDPresenter!

    private var statusItem: NSStatusItem!
    private var extractItem: NSMenuItem!
    private var smartItem: NSMenuItem!
    private var preserveItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var pendingExtractionAfterPermission = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settings = AppSettings()
        hotKeyService = HotKeyService()
        hud = HUDPresenter()
        permissionWindow = PermissionWindowController()

        let captureService = ScreenCaptureService()
        let ocrService = VisionOCRService()
        coordinator = ExtractionCoordinator(
            captureService: captureService,
            ocrService: ocrService,
            formatter: TextFormatter(),
            clipboard: PasteboardWriter(),
            overlay: SelectionOverlayController(),
            hud: hud,
            cleanupMode: { [weak self] in self?.settings.cleanupMode ?? .smart },
            onPermissionRequired: { [weak self] in self?.showPermissionWindow(forExtraction: true) }
        )

        permissionWindow.onPermissionGranted = { [weak self] in
            guard let self else { return }
            self.coordinator.prepare()
            if self.pendingExtractionAfterPermission {
                self.pendingExtractionAfterPermission = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    self.coordinator.startExtraction()
                }
            }
        }

        configureStatusItem()
        hotKeyService.onPressed = { [weak self] in
            self?.coordinator.startExtraction()
        }
        if !hotKeyService.register(settings.hotKey) {
            hud.show(L10n.hotKeyUnavailable, kind: .error)
        }

        coordinator.prepare()
        #if TEXT_EXTRACTOR_INTERNAL_TESTING
        if ProcessInfo.processInfo.arguments.contains("--internal-pipeline-check") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.runInternalPipelineCheck()
            }
        } else if ProcessInfo.processInfo.arguments.contains("--internal-overlay-check") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.coordinator.runInternalOverlayCheck()
            }
        }
        #endif
        if !CGPreflightScreenCaptureAccess(), !settings.didShowPermissionOnboarding {
            settings.didShowPermissionOnboarding = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.showPermissionWindow(forExtraction: false)
            }
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard pendingExtractionAfterPermission, CGPreflightScreenCaptureAccess() else { return }
        permissionWindow.close()
        pendingExtractionAfterPermission = false
        coordinator.prepare()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.coordinator.startExtraction()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.cancel()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuState()
    }

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "Text Extractor")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Text Extractor"
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        extractItem = NSMenuItem(title: "", action: #selector(startExtraction), keyEquivalent: "")
        extractItem.target = self
        menu.addItem(extractItem)

        let shortcutItem = NSMenuItem(title: L10n.changeShortcut, action: #selector(changeShortcut), keyEquivalent: "")
        shortcutItem.target = self
        menu.addItem(shortcutItem)
        menu.addItem(.separator())

        let formattingItem = NSMenuItem(title: L10n.formatting, action: nil, keyEquivalent: "")
        let formattingMenu = NSMenu()
        smartItem = NSMenuItem(title: L10n.smartCleanup, action: #selector(useSmartCleanup), keyEquivalent: "")
        preserveItem = NSMenuItem(title: L10n.preserveLayout, action: #selector(usePreserveLayout), keyEquivalent: "")
        smartItem.target = self
        preserveItem.target = self
        formattingMenu.addItem(smartItem)
        formattingMenu.addItem(preserveItem)
        formattingItem.submenu = formattingMenu
        menu.addItem(formattingItem)

        loginItem = NSMenuItem(title: L10n.launchAtLogin, action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.quit, action: #selector(quit), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        refreshMenuState()
    }

    private func refreshMenuState() {
        extractItem.title = "\(L10n.extract)    \(settings.hotKey.displayString)"
        smartItem.state = settings.cleanupMode == .smart ? .on : .off
        preserveItem.state = settings.cleanupMode == .preserveLayout ? .on : .off

        switch SMAppService.mainApp.status {
        case .enabled:
            loginItem.state = .on
        case .requiresApproval:
            loginItem.state = .mixed
        default:
            loginItem.state = .off
        }
    }

    private func showPermissionWindow(forExtraction: Bool) {
        pendingExtractionAfterPermission = forExtraction
        settings.didShowPermissionOnboarding = true
        permissionWindow.present(denied: false)
    }

    #if TEXT_EXTRACTOR_INTERNAL_TESTING
    private func runInternalPipelineCheck() {
        guard CGPreflightScreenCaptureAccess(), let screen = NSScreen.main else {
            showPermissionWindow(forExtraction: false)
            return
        }
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let displayID = (screen.deviceDescription[key] as? NSNumber)?.uint32Value else { return }
        coordinator.runInternalPipelineCheck(
            ScreenSelection(
                displayID: displayID,
                rectInDisplayPoints: CGRect(origin: .zero, size: screen.frame.size),
                scale: screen.backingScaleFactor
            )
        )
    }
    #endif

    @objc private func startExtraction() {
        coordinator.startExtraction()
    }

    @objc private func changeShortcut() {
        let window = ShortcutRecorderWindowController(current: settings.hotKey)
        window.onChange = { [weak self] definition in
            guard let self, self.hotKeyService.register(definition) else { return false }
            self.settings.hotKey = definition
            self.refreshMenuState()
            return true
        }
        shortcutWindow = window
        window.present()
    }

    @objc private func useSmartCleanup() {
        settings.cleanupMode = .smart
        refreshMenuState()
    }

    @objc private func usePreserveLayout() {
        settings.cleanupMode = .preserveLayout
        refreshMenuState()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled {
                try service.unregister()
                settings.launchAtLoginRequested = false
            } else {
                try service.register()
                settings.launchAtLoginRequested = true
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
            refreshMenuState()
        } catch {
            hud.show(L10n.loginItemFailed, kind: .error)
            refreshMenuState()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

import AppKit
import TextExtractorCore

@MainActor
final class SelectionOverlayController {
    private var panels: [SelectionPanel] = []
    private weak var activeView: SelectionView?
    private var completion: ((ScreenSelection?) -> Void)?
    private var keyMonitor: Any?

    var isPresented: Bool { !panels.isEmpty }

    func present(completion: @escaping (ScreenSelection?) -> Void) {
        if isPresented {
            dismiss(with: nil)
        }

        self.completion = completion
        panels = NSScreen.screens.compactMap { screen in
            guard displayID(for: screen) != nil else { return nil }
            let view = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.onBegin = { [weak self, weak view] in
                guard let self, let view else { return false }
                return self.beginSelection(in: view)
            }
            view.onComplete = { [weak self, weak screen] rect in
                guard let self, let screen else { return }
                self.complete(rect: rect, on: screen)
            }
            view.onCancel = { [weak self] in
                self?.dismiss(with: nil)
            }
            return SelectionPanel(screen: screen, selectionView: view)
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.dismiss(with: nil)
                return nil
            }
            return event
        }

        for panel in panels {
            panel.orderFrontRegardless()
        }

        let mouseLocation = NSEvent.mouseLocation
        let keyPanel = panels.first { $0.targetScreen.frame.contains(mouseLocation) } ?? panels.first
        keyPanel?.makeKey()
    }

    func cancel() {
        dismiss(with: nil)
    }

    private func beginSelection(in view: SelectionView) -> Bool {
        if let activeView {
            return activeView === view
        }
        activeView = view
        view.window?.makeKey()
        return true
    }

    private func complete(rect: CGRect, on screen: NSScreen) {
        guard rect.width >= 4, rect.height >= 4, let displayID = displayID(for: screen) else {
            dismiss(with: nil)
            return
        }
        let selection = ScreenSelection(
            displayID: displayID,
            rectInDisplayPoints: rect,
            scale: screen.backingScaleFactor
        )
        dismiss(with: selection)
    }

    private func dismiss(with result: ScreenSelection?) {
        guard isPresented || completion != nil else { return }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        activeView = nil

        let callback = completion
        completion = nil
        callback?(result)
    }

    private func displayID(for screen: NSScreen) -> UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
    }
}

@MainActor
private final class SelectionPanel: NSPanel {
    let targetScreen: NSScreen

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(screen: NSScreen, selectionView: SelectionView) {
        self.targetScreen = screen
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        setFrame(screen.frame, display: false)
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
        isReleasedWhenClosed = false
        title = "Text Extractor"
        setAccessibilityTitle("Text Extractor")
        contentView = selectionView
    }
}

@MainActor
private final class SelectionView: NSView {
    var onBegin: (() -> Bool)?
    var onComplete: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?

    private var dragStart: CGPoint?
    private var selectionRect: CGRect?

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.isOpaque = false
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(L10n.selectionOverlay)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        guard event.type == .leftMouseDown, onBegin?() == true else { return }
        let point = SelectionGeometry.clamp(convert(event.locationInWindow, from: nil), to: bounds)
        dragStart = point
        selectionRect = CGRect(origin: point, size: .zero)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragStart else { return }
        let point = convert(event.locationInWindow, from: nil)
        selectionRect = SelectionGeometry.normalizedRect(from: dragStart, to: point, inside: bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let dragStart else { return }
        let point = convert(event.locationInWindow, from: nil)
        let finalRect = SelectionGeometry.normalizedRect(from: dragStart, to: point, inside: bounds)
        self.dragStart = nil
        selectionRect = finalRect
        needsDisplay = true
        onComplete?(finalRect)
    }

    override func rightMouseDown(with event: NSEvent) {
        onCancel?()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.setFillColor(NSColor.black.withAlphaComponent(0.30).cgColor)
        context.fill(bounds)

        if let selectionRect, selectionRect.width > 0, selectionRect.height > 0 {
            context.setBlendMode(.clear)
            context.fill(selectionRect)
            context.setBlendMode(.normal)

            let scale = window?.backingScaleFactor ?? 2
            let inset = 0.5 / scale
            let borderRect = selectionRect.insetBy(dx: inset, dy: inset)
            context.setStrokeColor(NSColor.black.withAlphaComponent(0.55).cgColor)
            context.setLineWidth(3 / scale)
            context.stroke(borderRect)
            context.setStrokeColor(NSColor.white.withAlphaComponent(0.98).cgColor)
            context.setLineWidth(1 / scale)
            context.stroke(borderRect)
        }
        context.restoreGState()
    }
}

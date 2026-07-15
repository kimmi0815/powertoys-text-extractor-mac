import AppKit
import CoreGraphics
import TextExtractorCore

@MainActor
final class ExtractionCoordinator {
    enum State: Equatable {
        case idle
        case selecting
        case recognizing(UUID)
        case completed
    }

    private(set) var state: State = .idle

    private let captureService: ScreenCapturing
    private let ocrService: TextRecognizing
    private let formatter: TextFormatter
    private let clipboard: ClipboardWriting
    private let overlay: SelectionOverlayController
    private let hud: HUDPresenter
    private let generationGate: GenerationGate
    private let cleanupMode: () -> CleanupMode
    private let onPermissionRequired: () -> Void

    private var recognitionTask: Task<Void, Never>?
    private var previousApplication: NSRunningApplication?

    init(
        captureService: ScreenCapturing,
        ocrService: TextRecognizing,
        formatter: TextFormatter,
        clipboard: ClipboardWriting,
        overlay: SelectionOverlayController,
        hud: HUDPresenter,
        generationGate: GenerationGate = GenerationGate(),
        cleanupMode: @escaping () -> CleanupMode,
        onPermissionRequired: @escaping () -> Void
    ) {
        self.captureService = captureService
        self.ocrService = ocrService
        self.formatter = formatter
        self.clipboard = clipboard
        self.overlay = overlay
        self.hud = hud
        self.generationGate = generationGate
        self.cleanupMode = cleanupMode
        self.onPermissionRequired = onPermissionRequired
    }

    func prepare() {
        ocrService.prewarm()
        guard CGPreflightScreenCaptureAccess() else { return }
        Task { [captureService] in
            try? await captureService.prepare()
        }
    }

    func startExtraction() {
        cancelInFlightWork()

        guard CGPreflightScreenCaptureAccess() else {
            state = .idle
            onPermissionRequired()
            return
        }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        let frontmost = NSWorkspace.shared.frontmostApplication
        previousApplication = frontmost?.processIdentifier == ownPID ? nil : frontmost

        state = .selecting
        overlay.present { [weak self] selection in
            self?.selectionDidFinish(selection)
        }
    }

    func cancel() {
        cancelInFlightWork()
        state = .idle
    }

    #if TEXT_EXTRACTOR_INTERNAL_TESTING
    func runInternalPipelineCheck(_ selection: ScreenSelection) {
        cancelInFlightWork()
        state = .selecting
        selectionDidFinish(selection)
    }

    func runInternalOverlayCheck() {
        cancelInFlightWork()
        state = .selecting
        overlay.present { [weak self] _ in
            self?.state = .idle
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.overlay.cancel()
            self?.state = .idle
        }
    }
    #endif

    private func selectionDidFinish(_ selection: ScreenSelection?) {
        restorePreviousApplicationIfNeeded()
        guard let selection else {
            state = .idle
            return
        }

        let generation = generationGate.begin()
        state = .recognizing(generation)
        recognitionTask = Task { [weak self] in
            guard let self else { return }
            do {
                let image = try await self.captureService.capture(selection)
                try Task.checkCancellation()
                let blocks = try await self.ocrService.recognize(image)
                try Task.checkCancellation()
                let text = self.formatter.format(blocks, mode: self.cleanupMode())

                guard self.generationGate.accepts(generation) else { return }
                guard !text.isEmpty else { throw ExtractionError.noText }
                guard self.clipboard.write(text) else { throw ExtractionError.clipboardWriteFailed }

                self.state = .completed
                self.hud.show(L10n.copied, kind: .success)
                self.finish(generation)
            } catch is CancellationError {
                if self.generationGate.accepts(generation) {
                    self.finish(generation)
                }
            } catch {
                guard self.generationGate.accepts(generation) else { return }
                self.present(error)
                self.finish(generation)
            }
        }
    }

    private func finish(_ generation: UUID) {
        guard generationGate.accepts(generation) else { return }
        generationGate.invalidate()
        recognitionTask = nil
        state = .idle
    }

    private func present(_ error: Error) {
        if let extractionError = error as? ExtractionError {
            switch extractionError {
            case .permissionDenied:
                onPermissionRequired()
            case .noText:
                hud.show(L10n.noText, kind: .error)
            case .clipboardWriteFailed:
                hud.show(L10n.clipboardFailed, kind: .error)
            default:
                hud.show(L10n.captureFailed, kind: .error)
            }
        } else {
            hud.show(L10n.captureFailed, kind: .error)
        }
    }

    private func cancelInFlightWork() {
        overlay.cancel()
        recognitionTask?.cancel()
        recognitionTask = nil
        ocrService.cancelCurrentRequest()
        generationGate.invalidate()
    }

    private func restorePreviousApplicationIfNeeded() {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == ownPID else { return }
        previousApplication?.activate(options: [.activateAllWindows])
    }
}

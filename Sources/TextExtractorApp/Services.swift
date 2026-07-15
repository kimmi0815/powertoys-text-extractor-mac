import AppKit
import CoreGraphics
import TextExtractorCore

protocol ScreenCapturing: AnyObject {
    func prepare() async throws
    func capture(_ selection: ScreenSelection) async throws -> CGImage
}

protocol TextRecognizing: AnyObject {
    func prewarm()
    func recognize(_ image: CGImage) async throws -> [RecognizedBlock]
    func cancelCurrentRequest()
}

protocol ClipboardWriting: AnyObject {
    @MainActor
    func write(_ text: String) -> Bool
}

@MainActor
final class PasteboardWriter: ClipboardWriting {
    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func write(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let previous = pasteboard.string(forType: .string)
        pasteboard.clearContents()
        if pasteboard.setString(text, forType: .string) {
            return true
        }

        if let previous {
            pasteboard.clearContents()
            _ = pasteboard.setString(previous, forType: .string)
        }
        return false
    }
}

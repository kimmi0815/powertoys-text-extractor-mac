import CoreGraphics
import TextExtractorCore

final class VisionOCRService: TextRecognizing, @unchecked Sendable {
    private let recognizer = VisionTextRecognizer()

    func prewarm() {
        recognizer.prewarm()
    }

    func recognize(_ image: CGImage) async throws -> [RecognizedBlock] {
        try await recognizer.recognize(image)
    }

    func cancelCurrentRequest() {
        recognizer.cancelCurrentRequest()
    }
}

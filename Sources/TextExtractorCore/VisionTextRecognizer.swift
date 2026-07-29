import CoreGraphics
import CoreText
import Foundation
import Vision

public final class VisionTextRecognizer: @unchecked Sendable {
    private static let preferredLanguages = ["ja-JP", "en-US", "ru-RU", "uk-UA"]

    private let queue = DispatchQueue(label: "com.kimmi.TextExtractor.ocr", qos: .userInitiated)
    private let lock = NSLock()
    private var currentRequest: VNRecognizeTextRequest?

    public init() {}

    public static func supportedLanguages() -> [String] {
        let request = VNRecognizeTextRequest()
        request.revision = VNRecognizeTextRequestRevision3
        request.recognitionLevel = .accurate
        return (try? request.supportedRecognitionLanguages()) ?? []
    }

    public func prewarm() {
        guard let image = Self.makeWarmupImage() else { return }
        queue.async { [weak self] in
            guard let self else { return }
            let request = self.makeRequest()
            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            try? handler.perform([request])
        }
    }

    public func recognize(_ image: CGImage) async throws -> [RecognizedBlock] {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.async { [weak self] in
                    guard let self else {
                        continuation.resume(throwing: CancellationError())
                        return
                    }

                    let request = self.makeRequest()
                    self.setCurrentRequest(request)
                    defer { self.clearCurrentRequest(if: request) }

                    do {
                        let handler = VNImageRequestHandler(cgImage: image, options: [:])
                        try handler.perform([request])
                        let blocks = (request.results ?? []).compactMap { observation -> RecognizedBlock? in
                            guard let candidate = observation.topCandidates(1).first else { return nil }
                            return RecognizedBlock(
                                text: candidate.string,
                                boundingBox: observation.boundingBox,
                                confidence: candidate.confidence
                            )
                        }
                        continuation.resume(returning: blocks)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: { [weak self] in
            self?.cancelCurrentRequest()
        }
    }

    public func cancelCurrentRequest() {
        lock.lock()
        let request = currentRequest
        lock.unlock()
        request?.cancel()
    }

    private func makeRequest() -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest()
        request.revision = VNRecognizeTextRequestRevision3
        request.recognitionLevel = .accurate
        let supported = Self.supportedLanguages()
        let availablePreferredLanguages = Self.preferredLanguages.filter(supported.contains)
        request.recognitionLanguages = availablePreferredLanguages.isEmpty
            ? Self.preferredLanguages
            : availablePreferredLanguages
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        request.minimumTextHeight = 0
        return request
    }

    private func setCurrentRequest(_ request: VNRecognizeTextRequest) {
        lock.lock()
        currentRequest = request
        lock.unlock()
    }

    private func clearCurrentRequest(if request: VNRecognizeTextRequest) {
        lock.lock()
        if currentRequest === request {
            currentRequest = nil
        }
        lock.unlock()
    }

    private static func makeWarmupImage() -> CGImage? {
        let width = 560
        let height = 80
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.textPosition = CGPoint(x: 12, y: 24)

        let font = CTFontCreateWithName("HiraginoSans-W3" as CFString, 28, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
        ]
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: "Text 日本語 Русский Українська", attributes: attributes)
        )
        CTLineDraw(line, context)
        return context.makeImage()
    }
}

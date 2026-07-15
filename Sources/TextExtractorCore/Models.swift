import CoreGraphics
import Foundation

public enum CleanupMode: String, Codable, CaseIterable, Sendable {
    case smart
    case preserveLayout
}

public struct ScreenSelection: Equatable, Sendable {
    public let displayID: UInt32
    public let rectInDisplayPoints: CGRect
    public let scale: CGFloat

    public init(displayID: UInt32, rectInDisplayPoints: CGRect, scale: CGFloat) {
        self.displayID = displayID
        self.rectInDisplayPoints = rectInDisplayPoints.standardized
        self.scale = scale
    }
}

public struct RecognizedBlock: Equatable, Sendable {
    public let text: String
    public let boundingBox: CGRect
    public let confidence: Float

    public init(text: String, boundingBox: CGRect, confidence: Float) {
        self.text = text
        self.boundingBox = boundingBox
        self.confidence = confidence
    }
}

public enum ExtractionError: LocalizedError, Equatable {
    case permissionDenied
    case displayUnavailable
    case captureFailed
    case noText
    case clipboardWriteFailed

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Screen recording permission is required."
        case .displayUnavailable:
            return "The selected display is no longer available."
        case .captureFailed:
            return "The selected region could not be captured."
        case .noText:
            return "No text was recognized."
        case .clipboardWriteFailed:
            return "The recognized text could not be copied."
        }
    }
}

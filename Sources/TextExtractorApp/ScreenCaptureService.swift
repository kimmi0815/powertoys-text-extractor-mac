import CoreGraphics
import CoreVideo
import Foundation
import ScreenCaptureKit
import TextExtractorCore

@MainActor
final class ScreenCaptureService: ScreenCapturing {
    private var displays: [UInt32: SCDisplay] = [:]
    private var ownApplication: SCRunningApplication?

    func prepare() async throws {
        guard CGPreflightScreenCaptureAccess() else {
            throw ExtractionError.permissionDenied
        }

        let content = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        )
        displays = Dictionary(uniqueKeysWithValues: content.displays.map { ($0.displayID, $0) })
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            ownApplication = content.applications.first { $0.bundleIdentifier == bundleIdentifier }
        }
    }

    func capture(_ selection: ScreenSelection) async throws -> CGImage {
        if displays[selection.displayID] == nil {
            try await prepare()
        }

        do {
            return try await capturePrepared(selection)
        } catch {
            displays.removeAll()
            ownApplication = nil
            try await prepare()
            return try await capturePrepared(selection)
        }
    }

    private func capturePrepared(_ selection: ScreenSelection) async throws -> CGImage {
        guard let display = displays[selection.displayID] else {
            throw ExtractionError.displayUnavailable
        }

        let excludedApplications = ownApplication.map { [$0] } ?? []
        let filter = SCContentFilter(
            display: display,
            excludingApplications: excludedApplications,
            exceptingWindows: []
        )
        let sourceRect = SelectionGeometry.screenCaptureSourceRect(
            fromAppKitLocalRect: selection.rectInDisplayPoints,
            displayHeight: CGFloat(display.height)
        )

        let scale = max(max(CGFloat(filter.pointPixelScale), selection.scale), 1)
        let pixelSize = SelectionGeometry.pixelSize(for: sourceRect, scale: scale)
        let configuration = SCStreamConfiguration()
        configuration.sourceRect = sourceRect
        configuration.width = Int(pixelSize.width)
        configuration.height = Int(pixelSize.height)
        configuration.showsCursor = false
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.queueDepth = 1

        return try await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: configuration
            ) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(throwing: ExtractionError.captureFailed)
                }
            }
        }
    }
}

import CoreGraphics

public enum SelectionGeometry {
    public static func normalizedRect(from start: CGPoint, to end: CGPoint, inside bounds: CGRect) -> CGRect {
        let clampedStart = clamp(start, to: bounds)
        let clampedEnd = clamp(end, to: bounds)
        return CGRect(
            x: min(clampedStart.x, clampedEnd.x),
            y: min(clampedStart.y, clampedEnd.y),
            width: abs(clampedEnd.x - clampedStart.x),
            height: abs(clampedEnd.y - clampedStart.y)
        )
    }

    public static func clamp(_ point: CGPoint, to bounds: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, bounds.minX), bounds.maxX),
            y: min(max(point.y, bounds.minY), bounds.maxY)
        )
    }

    /// Converts an AppKit-local rectangle (origin at bottom-left) into the
    /// top-left-origin logical coordinates expected by ScreenCaptureKit.
    public static func screenCaptureSourceRect(
        fromAppKitLocalRect rect: CGRect,
        displayHeight: CGFloat
    ) -> CGRect {
        let standardized = rect.standardized
        return CGRect(
            x: standardized.minX,
            y: displayHeight - standardized.maxY,
            width: standardized.width,
            height: standardized.height
        )
    }

    /// Returns the output surface size needed to preserve native pixels for a
    /// logical-point selection. Fractional scaled sizes round outward so no
    /// selected edge is lost.
    public static func pixelSize(for rect: CGRect, scale: CGFloat) -> CGSize {
        let standardized = rect.standardized
        let effectiveScale = max(scale, 1)
        return CGSize(
            width: max(1, (standardized.width * effectiveScale).rounded(.up)),
            height: max(1, (standardized.height * effectiveScale).rounded(.up))
        )
    }
}

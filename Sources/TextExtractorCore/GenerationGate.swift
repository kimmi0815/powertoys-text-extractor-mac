import Foundation

public final class GenerationGate: @unchecked Sendable {
    private let lock = NSLock()
    private var current: UUID?

    public init() {}

    @discardableResult
    public func begin() -> UUID {
        let generation = UUID()
        lock.lock()
        current = generation
        lock.unlock()
        return generation
    }

    public func accepts(_ generation: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return current == generation
    }

    public func invalidate() {
        lock.lock()
        current = nil
        lock.unlock()
    }
}

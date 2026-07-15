import Carbon.HIToolbox
import Foundation

private let textExtractorHotKeySignature: OSType = 0x5458_5452 // "TXTR"

private func textExtractorHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData else { return OSStatus(eventNotHandledErr) }
    let service = Unmanaged<HotKeyService>.fromOpaque(userData).takeUnretainedValue()
    DispatchQueue.main.async {
        service.handlePress()
    }
    return noErr
}

@MainActor
final class HotKeyService {
    var onPressed: (() -> Void)?

    private var eventHandler: EventHandlerRef?
    private var eventHotKey: EventHotKeyRef?
    private(set) var currentDefinition: HotKeyDefinition?

    init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            textExtractorHotKeyHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
    }

    deinit {
        if let eventHotKey { UnregisterEventHotKey(eventHotKey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
    }

    func register(_ definition: HotKeyDefinition) -> Bool {
        let previous = currentDefinition
        unregisterCurrent()

        if registerWithoutFallback(definition) {
            return true
        }

        if let previous {
            _ = registerWithoutFallback(previous)
        }
        return false
    }

    func handlePress() {
        onPressed?()
    }

    private func registerWithoutFallback(_ definition: HotKeyDefinition) -> Bool {
        var reference: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: textExtractorHotKeySignature, id: 1)
        let status = RegisterEventHotKey(
            definition.keyCode,
            definition.carbonModifiers,
            identifier,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else { return false }
        eventHotKey = reference
        currentDefinition = definition
        return true
    }

    private func unregisterCurrent() {
        if let eventHotKey {
            UnregisterEventHotKey(eventHotKey)
            self.eventHotKey = nil
        }
        currentDefinition = nil
    }
}

import Carbon.HIToolbox
import Foundation

enum HotKeyError: Error, CustomStringConvertible {
    case installHandler(OSStatus)
    case registerHotKey(OSStatus)

    var description: String {
        switch self {
        case .installHandler(let status):
            return "InstallEventHandler failed: \(status)"
        case .registerHotKey(let status):
            return "RegisterEventHotKey failed: \(status)"
        }
    }
}

final class HotKeyManager {
    var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    func registerControlShiftZ() throws {
        unregister()

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.hotKeyHandler,
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )

        guard handlerStatus == noErr else {
            throw HotKeyError.installHandler(handlerStatus)
        }

        // 'STNA'
        let hotKeyID = EventHotKeyID(signature: OSType(0x53544E41), id: 1)
        let modifiers = UInt32(controlKey) | UInt32(shiftKey)

        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_Z),
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            unregister()
            throw HotKeyError.registerHotKey(registerStatus)
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    deinit {
        unregister()
    }

    private static let hotKeyHandler: EventHandlerUPP = { _, _, userData in
        guard let userData else {
            return noErr
        }

        let manager = Unmanaged<HotKeyManager>
            .fromOpaque(userData)
            .takeUnretainedValue()

        DispatchQueue.main.async {
            manager.onPressed?()
        }

        return noErr
    }
}

import AppKit
import Carbon.HIToolbox

final class HotkeyMonitor {
    var onTrigger: () -> Void = {}
    var isPaused: () -> Bool = { false }
    var opensOnGlobeKey = false

    private(set) var typedBuffer = ""
    private var tap: CFMachPort?
    private var globePressedAt: TimeInterval?

    private let maxBufferLength = 64
    private let globeTapMaxDuration: TimeInterval = 0.5
    private let globeKeyCodes: Set<Int64> = [Int64(kVK_Function), 179]
    private let bufferResettingKeyCodes: Set<Int64> = [
        kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow, kVK_Return, kVK_ANSI_KeypadEnter,
        kVK_Tab, kVK_Escape, kVK_Home, kVK_End, kVK_PageUp, kVK_PageDown, kVK_ForwardDelete
    ].reduce(into: Set<Int64>()) { $0.insert(Int64($1)) }

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        let eventTypes: [CGEventType] = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = eventTypes.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                return monitor.handle(type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func resetBuffer() {
        typedBuffer = ""
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let passThrough = Unmanaged.passUnretained(event)

        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return passThrough
        case _ where event.getIntegerValueField(.eventSourceUserData) == Inserter.syntheticEventMarker:
            return passThrough
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            globePressedAt = nil
            resetBuffer()
            return passThrough
        case .flagsChanged:
            handleFlagsChanged(event)
            return passThrough
        case .keyDown:
            globePressedAt = nil
            if isEmojiShortcut(event) {
                if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                    DispatchQueue.main.async { [weak self] in self?.onTrigger() }
                }
                return nil
            }
            if !isPaused() { recordTyping(event) }
            return passThrough
        default:
            return passThrough
        }
    }

    private func isEmojiShortcut(_ event: CGEvent) -> Bool {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        let isControlCommandSpace = keyCode == kVK_Space
            && flags.contains([.maskControl, .maskCommand])
            && flags.isDisjoint(with: [.maskAlternate, .maskShift])
        let isGlobeE = keyCode == kVK_ANSI_E
            && flags.contains(.maskSecondaryFn)
            && flags.isDisjoint(with: [.maskControl, .maskCommand, .maskAlternate, .maskShift])
        return isControlCommandSpace || isGlobeE
    }

    private func handleFlagsChanged(_ event: CGEvent) {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        guard opensOnGlobeKey, globeKeyCodes.contains(keyCode) else {
            globePressedAt = nil
            return
        }
        let otherModifiers: CGEventFlags = [.maskControl, .maskCommand, .maskAlternate, .maskShift]
        if event.flags.contains(.maskSecondaryFn) {
            globePressedAt = event.flags.isDisjoint(with: otherModifiers) ? ProcessInfo.processInfo.systemUptime : nil
        } else if let pressedAt = globePressedAt {
            globePressedAt = nil
            if ProcessInfo.processInfo.systemUptime - pressedAt < globeTapMaxDuration {
                DispatchQueue.main.async { [weak self] in self?.onTrigger() }
            }
        }
    }

    private func recordTyping(_ event: CGEvent) {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if !event.flags.isDisjoint(with: [.maskCommand, .maskControl]) || bufferResettingKeyCodes.contains(keyCode) {
            resetBuffer()
        } else if keyCode == kVK_Delete {
            if !typedBuffer.isEmpty { typedBuffer.removeLast() }
        } else if let characters = NSEvent(cgEvent: event)?.characters, !characters.isEmpty {
            typedBuffer = String((typedBuffer + characters).suffix(maxBufferLength))
        }
    }
}

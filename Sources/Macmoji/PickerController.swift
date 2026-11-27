import AppKit
import Carbon.HIToolbox
import SwiftUI

private final class PickerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PickerController: NSObject, NSWindowDelegate {
    private let model: PickerModel
    private let panel: PickerPanel
    private var keyMonitor: Any?
    private var completion: ((Emoji) -> Void)?

    var isVisible: Bool { panel.isVisible }

    init(store: EmojiStore) {
        model = PickerModel(store: store)
        panel = PickerPanel(
            contentRect: NSRect(x: 0, y: 0, width: PickerMetrics.width, height: PickerMetrics.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()

        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.delegate = self

        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: PickerMetrics.cornerRadius)

        let hosting = NSHostingView(rootView: PickerView(model: model))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: background.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: background.bottomAnchor)
        ])
        panel.contentView = background

        model.onChoose = { [weak self] emoji in self?.finish(with: emoji) }
    }

    func show(query: String, near caretRect: CGRect?, completion: @escaping (Emoji) -> Void) {
        self.completion = completion
        panel.contentView?.layoutSubtreeIfNeeded()
        model.setQuery(query, updatingField: true)
        panel.setFrameOrigin(origin(near: caretRect))
        panel.makeKeyAndOrderFront(nil)
        if let field = model.searchField {
            panel.makeFirstResponder(field)
            field.currentEditor()?.selectedRange = NSRange(location: (field.stringValue as NSString).length, length: 0)
        }
        installKeyMonitor()
    }

    func dismiss() {
        completion = nil
        hide()
    }

    func windowDidResignKey(_ notification: Notification) {
        dismiss()
    }

    private func finish(with emoji: Emoji) {
        let completion = self.completion
        self.completion = nil
        hide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { completion?(emoji) }
    }

    private func hide() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        panel.orderOut(nil)
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Escape:
            dismiss()
        case kVK_Return, kVK_ANSI_KeypadEnter:
            model.chooseSelected()
        case kVK_LeftArrow:
            model.move(.left)
        case kVK_RightArrow, kVK_Tab:
            model.move(.right)
        case kVK_UpArrow:
            model.move(.up)
        case kVK_DownArrow:
            model.move(.down)
        default:
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" {
                dismiss()
                return true
            }
            return false
        }
        return true
    }

    private func origin(near caretRect: CGRect?) -> NSPoint {
        let size = panel.frame.size
        let gap: CGFloat = 6
        let anchor: NSRect
        if let caretRect, let primaryHeight = NSScreen.screens.first?.frame.height {
            anchor = NSRect(x: caretRect.minX, y: primaryHeight - caretRect.maxY, width: max(caretRect.width, 1), height: caretRect.height)
        } else {
            let mouse = NSEvent.mouseLocation
            anchor = NSRect(x: mouse.x, y: mouse.y, width: 1, height: 1)
        }

        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY)) } ?? NSScreen.main
        let bounds = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)

        var origin = NSPoint(x: anchor.minX - 16, y: anchor.minY - gap - size.height)
        if origin.y < bounds.minY { origin.y = anchor.maxY + gap }
        origin.x = min(max(origin.x, bounds.minX + 8), bounds.maxX - size.width - 8)
        origin.y = min(max(origin.y, bounds.minY + 8), bounds.maxY - size.height - 8)
        return origin
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

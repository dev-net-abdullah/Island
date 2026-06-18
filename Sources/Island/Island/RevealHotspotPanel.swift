import AppKit

/// Invisible top-center strip that reveals the island on hover.
/// Clicks pass through to the menu bar underneath.
final class RevealHotspotPanel: NSPanel {
    var onHover: (() -> Void)?

    init(frame: NSRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        ignoresMouseEvents = false

        let view = RevealHotspotView()
        view.onHover = { [weak self] in
            self?.onHover?()
        }
        contentView = view
    }

    func updateFrame(_ frame: NSRect) {
        setFrame(frame, display: true)
        (contentView as? RevealHotspotView)?.updateTrackingAreas()
    }
}

private final class RevealHotspotView: NSView {
    var onHover: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        onHover?()
    }

    override func mouseMoved(with event: NSEvent) {
        onHover?()
    }
}

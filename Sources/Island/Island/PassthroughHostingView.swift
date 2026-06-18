import AppKit
import SwiftUI

class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    var hitTestPath: ((CGPoint) -> Bool)?
    var onPointerActivity: (() -> Void)?
    var trackingRect: CGRect = .zero {
        didSet {
            guard trackingRect != oldValue else { return }
            updateTrackingAreas()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        wantsLayer = true
        clipsToBounds = false
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = false
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local) else { return nil }
        if let hitTestPath, !hitTestPath(local) {
            return nil
        }
        return super.hitTest(point)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        guard !trackingRect.isEmpty else { return }

        let area = NSTrackingArea(
            rect: trackingRect,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        onPointerActivity?()
    }

    override func mouseMoved(with event: NSEvent) {
        onPointerActivity?()
    }

    override func mouseExited(with event: NSEvent) {
        onPointerActivity?()
    }
}

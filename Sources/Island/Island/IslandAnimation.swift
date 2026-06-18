import AppKit
import SwiftUI

enum IslandAnimation {
    /// System fluid morph — matches Dynamic Island / Control Center motion.
    static let morph = Animation.smooth(duration: 0.3)

    /// Secondary detail (title, scrubber) eases in after the shell.
    static let content = Animation.smooth(duration: 0.24)

    enum Presentation {
        static let revealDuration: TimeInterval = 0.26
        static let dismissDuration: TimeInterval = 0.22

        static func reveal(_ changes: @escaping () -> Void, completion: (() -> Void)? = nil) {
            animate(
                duration: revealDuration,
                timing: CAMediaTimingFunction(name: .easeOut),
                changes: changes,
                completion: completion
            )
        }

        static func dismiss(_ changes: @escaping () -> Void, completion: (() -> Void)? = nil) {
            animate(
                duration: dismissDuration,
                timing: CAMediaTimingFunction(name: .easeIn),
                changes: changes,
                completion: completion
            )
        }

        private static func animate(
            duration: TimeInterval,
            timing: CAMediaTimingFunction,
            changes: @escaping () -> Void,
            completion: (() -> Void)?
        ) {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = duration
                context.timingFunction = timing
                context.allowsImplicitAnimation = true
                context.completionHandler = completion
                changes()
            })
        }
    }
}

import AppKit
import SwiftUI

struct IslandLayout {
    let musicRect: CGRect
    let notificationRect: CGRect
    let notificationSlotRect: CGRect

    var combinedRect: CGRect {
        if notificationSlotRect.isEmpty { return musicRect }
        return musicRect.union(notificationSlotRect)
    }
}

struct IslandMetrics {
    let scale: CGFloat
    let collapsedWidth: CGFloat
    let collapsedHeight: CGFloat
    let expandedWidth: CGFloat
    let expandedHeight: CGFloat

    static func make(scale: CGFloat) -> IslandMetrics {
        IslandMetrics(
            scale: scale,
            collapsedWidth: 200 * scale,
            collapsedHeight: 38 * scale,
            expandedWidth: 400 * scale,
            expandedHeight: 108 * scale
        )
    }

    var notificationBadgeSize: CGFloat { collapsedHeight }
    var notificationGap: CGFloat { 8 * scale }
    var notificationPreviewWidth: CGFloat { 240 * scale }
    var panelVerticalInset: CGFloat { 10 }

    func width(progress: CGFloat) -> CGFloat {
        collapsedWidth + (expandedWidth - collapsedWidth) * progress
    }

    func height(progress: CGFloat) -> CGFloat {
        collapsedHeight + (expandedHeight - collapsedHeight) * progress
    }

    func cornerRadius(progress: CGFloat) -> CGFloat {
        let collapsedR = collapsedHeight / 2
        let expandedR = 24 * collapsedHeight / 38
        return collapsedR + (expandedR - collapsedR) * progress
    }

    func notificationSlotWidth(previewExpanded: Bool) -> CGFloat {
        let notificationWidth = previewExpanded ? notificationPreviewWidth : notificationBadgeSize
        return notificationGap + notificationWidth
    }

    func panelWidth(hasNotification: Bool, notificationPreviewExpanded: Bool, notificationsEnabled: Bool) -> CGFloat {
        if hasNotification {
            return expandedWidth + notificationGap + notificationPreviewWidth
        }
        if notificationsEnabled {
            return expandedWidth + notificationGap + notificationBadgeSize
        }
        return expandedWidth
    }

    var panelHeight: CGFloat { expandedHeight + panelVerticalInset * 2 }

    func layout(
        progress: CGFloat,
        hasNotification: Bool,
        notificationPreviewExpanded: Bool,
        notificationsEnabled: Bool,
        in panelSize: CGSize
    ) -> IslandLayout {
        let musicW = width(progress: progress)
        let musicH = height(progress: progress)
        let slotWidth: CGFloat
        if hasNotification {
            slotWidth = notificationSlotWidth(previewExpanded: true)
        } else if notificationsEnabled {
            slotWidth = notificationSlotWidth(previewExpanded: false)
        } else {
            slotWidth = 0
        }
        let groupW = musicW + slotWidth
        let originX = (panelSize.width - groupW) / 2

        let musicRect = CGRect(x: originX, y: panelVerticalInset, width: musicW, height: musicH)

        let notificationRect: CGRect
        let notificationSlotRect: CGRect
        if hasNotification {
            let slotX = musicRect.maxX + notificationGap
            let slotY = panelVerticalInset + max(0, (musicH - notificationBadgeSize) / 2)
            notificationSlotRect = CGRect(
                x: slotX,
                y: slotY,
                width: notificationPreviewWidth,
                height: notificationBadgeSize
            )
            let notificationW = notificationPreviewExpanded ? notificationPreviewWidth : notificationBadgeSize
            notificationRect = CGRect(
                x: slotX,
                y: slotY,
                width: notificationW,
                height: notificationBadgeSize
            )
        } else {
            notificationRect = .zero
            notificationSlotRect = .zero
        }

        return IslandLayout(
            musicRect: musicRect,
            notificationRect: notificationRect,
            notificationSlotRect: notificationSlotRect
        )
    }
}

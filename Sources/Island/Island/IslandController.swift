import AppKit
import SwiftUI
import Combine

@MainActor
final class IslandController {
    private var panel: IslandPanel?
    private var hostingView: PassthroughHostingView<IslandView>?
    private let viewModel = IslandViewModel()
    private let settings = AppSettings.shared
    private var collapseWorkItem: DispatchWorkItem?
    private var hidePresentationWorkItem: DispatchWorkItem?
    private var screenObserver: NSObjectProtocol?
    private var mouseMonitor: Any?
    private var hotspotPanel: RevealHotspotPanel?
    private var cancellables = Set<AnyCancellable>()
    private var isRevealed = false
    private var isAnimatingPresentation = false

    private let revealZoneWidth: CGFloat = 300

    private var allowsIslandInteraction: Bool { !isAnimatingPresentation }

    func start() {
        viewModel.bindMediaController()
        setupPanel()
        observeScreenChanges()
        observeSettings()
        setupSystemNotifications()
        startPointerMonitors()

        viewModel.$nowPlaying
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handlePlaybackChange()
            }
            .store(in: &cancellables)

        viewModel.$activeSystemNotification
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                if notification != nil {
                    self?.revealIsland()
                } else {
                    self?.schedulePresentationHideIfNeeded()
                }
                self?.repositionPanel()
            }
            .store(in: &cancellables)

        settings.$systemNotificationsEnabled
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.repositionPanel()
            }
            .store(in: &cancellables)
    }

    func destroy() {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        hotspotPanel?.orderOut(nil)
        hotspotPanel = nil
        cancellables.removeAll()
        collapseWorkItem?.cancel()
        hidePresentationWorkItem?.cancel()
        SystemNotificationMonitor.shared.stop()
        panel?.orderOut(nil)
        panel = nil
        hostingView = nil
        MediaController.shared.stop()
    }

    func setExpanded(_ expanded: Bool, animated: Bool = true) {
        collapseWorkItem?.cancel()
        guard viewModel.isExpanded != expanded else { return }

        viewModel.animateExpansion = animated
        viewModel.isExpanded = expanded
    }

    func showTestNotification() {
        revealIsland()
        viewModel.presentSystemNotification(
            SystemNotification(
                id: -1,
                bundleID: "com.apple.MobileSMS",
                title: "Test Notification",
                subtitle: "Island",
                body: "Hover the orb to preview.",
                deliveredAt: Date()
            )
        )
    }

    private func setupPanel() {
        repositionPanel()
        if settings.alwaysVisible {
            revealIsland(animated: false)
        } else {
            panel?.orderOut(nil)
            isRevealed = false
        }
    }

    private func setupSystemNotifications() {
        SystemNotificationMonitor.shared.onNotification = { [weak self] notification in
            self?.revealIsland()
            self?.viewModel.presentSystemNotification(notification)
        }
        SystemNotificationMonitor.shared.start()
    }

    private func startPointerMonitors() {
        setupHotspotPanel()

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleGlobalPointerActivity()
            }
        }
    }

    private func setupHotspotPanel() {
        guard !settings.alwaysVisible else {
            hotspotPanel?.orderOut(nil)
            return
        }

        let frame = revealZone(on: targetScreen())
        if let hotspotPanel {
            hotspotPanel.updateFrame(frame)
            hotspotPanel.orderFrontRegardless()
            return
        }

        let hotspot = RevealHotspotPanel(frame: frame)
        hotspot.onHover = { [weak self] in
            self?.revealFromHotspot()
        }
        hotspot.orderFrontRegardless()
        hotspotPanel = hotspot
    }

    private func revealFromHotspot() {
        guard !settings.alwaysVisible else { return }
        revealIsland()
    }

    private func handleGlobalPointerActivity() {
        if !settings.alwaysVisible, isMouseInRevealZone() {
            revealIsland()
        }

        guard isRevealed, allowsIslandInteraction else { return }
        evaluateHoverState()
        schedulePresentationHideIfNeeded()
    }

    private func handlePlaybackChange() {
        if !viewModel.hasActiveTrack {
            collapseWorkItem?.cancel()
            viewModel.isNotificationPreviewExpanded = false
            if viewModel.isExpanded {
                setExpanded(false, animated: true)
            }
            schedulePresentationHideIfNeeded()
        }
        updateVisibility()
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.repositionPanel()
                self?.setupHotspotPanel()
            }
        }
    }

    private func observeSettings() {
        settings.$pillSize
            .dropFirst()
            .sink { [weak self] _ in
                self?.rebuildPanel()
            }
            .store(in: &cancellables)

        settings.$alwaysVisible
            .dropFirst()
            .sink { [weak self] visible in
                if visible {
                    self?.hotspotPanel?.orderOut(nil)
                    self?.revealIsland(animated: false)
                } else {
                    self?.hideIsland(animated: false)
                    self?.setupHotspotPanel()
                }
            }
            .store(in: &cancellables)

        settings.$themeFromArtwork
            .sink { _ in
                MediaController.shared.refresh()
            }
            .store(in: &cancellables)

        settings.$blurredArtworkBackground
            .sink { [weak self] _ in
                self?.hostingView?.needsDisplay = true
            }
            .store(in: &cancellables)
    }

    private func rebuildPanel() {
        let wasRevealed = isRevealed
        let wasExpanded = viewModel.isExpanded
        let expansion = viewModel.expansion
        collapseWorkItem?.cancel()
        hidePresentationWorkItem?.cancel()
        panel?.orderOut(nil)
        panel = nil
        hostingView = nil
        isRevealed = false
        setupPanel()
        viewModel.isExpanded = wasExpanded
        viewModel.expansion = expansion
        if wasRevealed || settings.alwaysVisible {
            revealIsland(animated: false)
        }
        setupHotspotPanel()
    }

    private func revealIsland(animated: Bool = true) {
        guard let panel else { return }
        if isAnimatingPresentation { return }

        let size = panel.frame.size
        let screen = targetScreen()
        let origins = presentationOrigins(for: size, on: screen)

        if isRevealed, abs(panel.frame.origin.y - origins.rest.y) < 1 {
            return
        }

        hidePresentationWorkItem?.cancel()
        collapseWorkItem?.cancel()
        setExpanded(false, animated: false)
        viewModel.expansion = 0
        viewModel.isNotificationPreviewExpanded = false
        isRevealed = true

        if !animated {
            panel.setFrame(NSRect(origin: origins.rest, size: size), display: true)
            panel.orderFrontRegardless()
            return
        }

        panel.setFrame(NSRect(origin: origins.hidden, size: size), display: true)
        panel.orderFrontRegardless()

        isAnimatingPresentation = true
        let targetFrame = NSRect(origin: origins.rest, size: size)
        IslandAnimation.Presentation.reveal({
            panel.animator().setFrame(targetFrame, display: true)
        }, completion: {
            Task { @MainActor in
                panel.setFrame(targetFrame, display: true)
                self.isAnimatingPresentation = false
            }
        })
    }

    private func hideIsland(animated: Bool = true) {
        guard let panel, isRevealed else { return }
        guard !viewModel.hasNotificationBadge else { return }
        guard !isAnimatingPresentation else { return }

        hidePresentationWorkItem?.cancel()
        collapseWorkItem?.cancel()
        setExpanded(false, animated: false)
        viewModel.expansion = 0
        viewModel.isNotificationPreviewExpanded = false

        let size = panel.frame.size
        let origins = presentationOrigins(for: size, on: targetScreen())

        guard animated else {
            panel.orderOut(nil)
            panel.setFrameOrigin(origins.rest)
            isRevealed = false
            return
        }

        isAnimatingPresentation = true
        let hiddenFrame = NSRect(origin: origins.hidden, size: size)
        IslandAnimation.Presentation.dismiss({
            panel.animator().setFrame(hiddenFrame, display: true)
        }, completion: {
            Task { @MainActor in
                panel.orderOut(nil)
                panel.setFrameOrigin(origins.rest)
                self.isRevealed = false
                self.isAnimatingPresentation = false
            }
        })
    }

    private func showAtRestPosition(animated: Bool) {
        guard let panel else { return }
        isRevealed = true
        let size = panel.frame.size
        let origin = screenOrigin(for: size, on: targetScreen())
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
    }

    private func schedulePresentationHideIfNeeded() {
        guard !settings.alwaysVisible, allowsIslandInteraction else { return }

        hidePresentationWorkItem?.cancel()

        if viewModel.hasNotificationBadge { return }
        if viewModel.isNotificationPreviewExpanded { return }
        if mouseIsInInteractiveArea() || isMouseInRevealZone() { return }

        let delay: TimeInterval = viewModel.hasActiveTrack ? 1.4 : 0.45
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.mouseIsInInteractiveArea() || self.isMouseInRevealZone() { return }
            if self.viewModel.hasNotificationBadge { return }
            self.hideIsland()
        }
        hidePresentationWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func evaluateHoverState() {
        guard isRevealed, panel?.isVisible == true, allowsIslandInteraction else { return }

        let inNotification = mouseIsInNotificationSlot()
        if inNotification {
            collapseWorkItem?.cancel()
            hidePresentationWorkItem?.cancel()
            if !viewModel.isNotificationPreviewExpanded {
                viewModel.setNotificationPreviewExpanded(true)
            }
            return
        }

        if viewModel.isNotificationPreviewExpanded {
            viewModel.setNotificationPreviewExpanded(false)
        }

        if mouseIsInMusicPill() {
            collapseWorkItem?.cancel()
            hidePresentationWorkItem?.cancel()
            if viewModel.hasActiveTrack, !viewModel.isExpanded {
                setExpanded(true)
            }
            return
        }

        if mouseIsInInteractiveArea() {
            collapseWorkItem?.cancel()
            return
        }

        scheduleCollapse()
        schedulePresentationHideIfNeeded()
    }

    private func scheduleCollapse() {
        guard !viewModel.isNotificationPreviewExpanded else { return }
        collapseWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.mouseIsInInteractiveArea() else { return }
            self.setExpanded(false)
        }
        collapseWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func interactionMusicProgress() -> CGFloat {
        viewModel.isExpanded || viewModel.expansion > 0.01 ? 1 : 0
    }

    private func makeLayout(musicProgress: CGFloat) -> IslandLayout {
        let metrics = currentMetrics()
        let panelSize = currentPanelSize(metrics: metrics)
        return metrics.layout(
            progress: musicProgress,
            hasNotification: viewModel.hasNotificationBadge,
            notificationPreviewExpanded: viewModel.isNotificationPreviewExpanded,
            notificationsEnabled: settings.systemNotificationsEnabled,
            in: panelSize
        )
    }

    private func currentPanelSize(metrics: IslandMetrics? = nil) -> CGSize {
        let metrics = metrics ?? currentMetrics()
        return CGSize(
            width: metrics.panelWidth(
                hasNotification: viewModel.hasNotificationBadge,
                notificationPreviewExpanded: viewModel.isNotificationPreviewExpanded,
                notificationsEnabled: settings.systemNotificationsEnabled
            ),
            height: metrics.panelHeight
        )
    }

    private func repositionPanel() {
        let metrics = currentMetrics()
        let size = NSSize(width: currentPanelSize(metrics: metrics).width, height: metrics.panelHeight)
        let origin = screenOrigin(for: size, on: targetScreen())

        if let panel {
            if !isAnimatingPresentation {
                panel.setFrame(NSRect(origin: origin, size: size), display: true)
            }
            updateTrackingRect()
            updateVisibility()
            setupHotspotPanel()
            return
        }

        let panel = IslandPanel(contentRect: NSRect(origin: origin, size: size))
        let islandView = IslandView(viewModel: viewModel, settings: settings, metrics: metrics)
        let hosting = PassthroughHostingView(rootView: islandView)
        hosting.hitTestPath = { [weak self] point in
            guard let self, self.allowsIslandInteraction else { return false }
            return self.mouseIsInInteractiveArea(at: point)
        }
        hosting.onPointerActivity = { [weak self] in
            guard let self, self.allowsIslandInteraction else { return }
            self.handleGlobalPointerActivity()
        }

        panel.contentView = hosting

        self.panel = panel
        self.hostingView = hosting

        updateTrackingRect()
        updateVisibility()
        setupHotspotPanel()
    }

    private func updateVisibility() {
        guard let panel else { return }

        if settings.alwaysVisible {
            if !isRevealed {
                showAtRestPosition(animated: false)
            } else {
                panel.orderFrontRegardless()
            }
            return
        }

        if !isRevealed {
            panel.orderOut(nil)
        }
    }

    private func currentMetrics() -> IslandMetrics {
        IslandMetrics.make(scale: settings.pillSize.scale)
    }

    private func targetScreen() -> NSScreen {
        screenContainingMouse() ?? NSScreen.main ?? NSScreen.screens.first!
    }

    private func screenContainingMouse() -> NSScreen? {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) }
    }

    private func anchorX(for screen: NSScreen) -> CGFloat {
        let screenFrame = screen.frame
        if hasNotch(on: screen) {
            let leftWidth = screen.auxiliaryTopLeftArea?.width ?? 0
            let rightWidth = screen.auxiliaryTopRightArea?.width ?? 0
            let notchWidth = screenFrame.width - leftWidth - rightWidth
            return screenFrame.minX + leftWidth + notchWidth / 2
        }
        return screenFrame.midX
    }

    private func revealZone(on screen: NSScreen) -> CGRect {
        let screenFrame = screen.frame
        let menuBarHeight = screenFrame.maxY - screen.visibleFrame.maxY
        let anchorX = anchorX(for: screen)
        let height = max(menuBarHeight + 14, 30)
        return CGRect(
            x: anchorX - revealZoneWidth / 2,
            y: screenFrame.maxY - height,
            width: revealZoneWidth,
            height: height
        )
    }

    private func isMouseInRevealZone() -> Bool {
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else {
            return revealZone(on: targetScreen()).contains(point)
        }
        return revealZone(on: screen).contains(point)
    }

    private func screenOrigin(for size: NSSize, on screen: NSScreen) -> NSPoint {
        let screenFrame = screen.frame
        let menuBarHeight = screenFrame.maxY - screen.visibleFrame.maxY
        let metrics = currentMetrics()
        let layout = makeLayout(musicProgress: 1)
        let anchorX = anchorX(for: screen)

        let x = anchorX - layout.musicRect.midX
        let y = screenFrame.maxY - menuBarHeight - metrics.panelHeight - 4
        return NSPoint(x: x, y: y)
    }

    private struct PresentationOrigins {
        let rest: NSPoint
        let hidden: NSPoint
    }

    /// Rest = island hanging below the menu bar. Hidden = tucked up so the collapsed pill sits in the bar.
    private func presentationOrigins(for size: NSSize, on screen: NSScreen) -> PresentationOrigins {
        let rest = screenOrigin(for: size, on: screen)
        let metrics = currentMetrics()
        let screenFrame = screen.frame
        let menuBarHeight = screenFrame.maxY - screen.visibleFrame.maxY
        let menuBarBottom = screenFrame.maxY - menuBarHeight

        let tuckedHeight = metrics.collapsedHeight + metrics.panelVerticalInset
        let hiddenY = menuBarBottom - tuckedHeight

        return PresentationOrigins(
            rest: rest,
            hidden: NSPoint(x: rest.x, y: hiddenY)
        )
    }

    private func hasNotch(on screen: NSScreen) -> Bool {
        (screen.auxiliaryTopLeftArea?.width ?? 0) > 0 || (screen.auxiliaryTopRightArea?.width ?? 0) > 0
    }

    private func mouseLocationInHostingView() -> CGPoint? {
        guard let hostingView, let window = hostingView.window else { return nil }
        return hostingView.convert(window.mouseLocationOutsideOfEventStream, from: nil)
    }

    private func mouseIsInInteractiveArea(at point: CGPoint? = nil) -> Bool {
        let local = point ?? mouseLocationInHostingView()
        guard let local else { return false }
        return makeLayout(musicProgress: interactionMusicProgress())
            .combinedRect
            .insetBy(dx: -10, dy: -10)
            .contains(local)
    }

    private func mouseIsInMusicPill(at point: CGPoint? = nil) -> Bool {
        let local = point ?? mouseLocationInHostingView()
        guard let local else { return false }
        let progress: CGFloat = viewModel.isExpanded ? interactionMusicProgress() : 0
        return makeLayout(musicProgress: progress)
            .musicRect
            .insetBy(dx: -6, dy: -6)
            .contains(local)
    }

    private func mouseIsInNotificationSlot(at point: CGPoint? = nil) -> Bool {
        guard viewModel.hasNotificationBadge else { return false }
        let local = point ?? mouseLocationInHostingView()
        guard let local else { return false }
        return makeLayout(musicProgress: interactionMusicProgress())
            .notificationSlotRect
            .insetBy(dx: -4, dy: -4)
            .contains(local)
    }

    private func updateTrackingRect() {
        let metrics = currentMetrics()
        let panelSize = currentPanelSize(metrics: metrics)
        let layout = metrics.layout(
            progress: 1,
            hasNotification: viewModel.hasNotificationBadge,
            notificationPreviewExpanded: viewModel.hasNotificationBadge,
            notificationsEnabled: settings.systemNotificationsEnabled,
            in: panelSize
        )
        hostingView?.trackingRect = layout.combinedRect.insetBy(dx: -14, dy: -14)
    }
}

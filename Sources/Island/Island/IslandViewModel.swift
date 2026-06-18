import AppKit
import SwiftUI

@MainActor
final class IslandViewModel: ObservableObject {
    @Published var isExpanded = false
    @Published var expansion: CGFloat = 0
    var animateExpansion = true
    @Published var nowPlaying: NowPlaying?
    @Published var accentColor: Color = Color(red: 0.4, green: 0.6, blue: 1.0)
    @Published var displayPosition: TimeInterval = 0
    @Published var isHoveringProgress = false
    @Published var activeSystemNotification: SystemNotification?
    @Published var isNotificationPreviewExpanded = false

    private var interpolationTimer: Timer?
    private var notificationDismissTask: Task<Void, Never>?
    private var lastSyncDate = Date()
    private var lastKnownPosition: TimeInterval = 0
    private var lastKnownDuration: TimeInterval = 0
    private var lastKnownPlaying = false
    private var lastTrackKey = ""

    var hasActiveTrack: Bool {
        nowPlaying?.hasContent == true
    }

    var hasNotificationBadge: Bool {
        activeSystemNotification != nil
    }

    func bindMediaController() {
        MediaController.shared.onUpdate = { [weak self] info in
            self?.applyNowPlaying(info)
        }
        NotificationCenter.default.addObserver(
            forName: .artworkCacheUpdated,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                MediaController.shared.refresh()
            }
        }
        MediaController.shared.start()
    }

    func applyNowPlaying(_ info: NowPlaying?) {
        let previousKey = lastTrackKey

        if let info {
            let trackKey = "\(info.sourceName)|\(info.title)|\(info.artist)"
            let trackChanged = trackKey != previousKey

            nowPlaying = info
            lastTrackKey = trackKey
            lastKnownDuration = max(info.duration, 0)
            lastKnownPlaying = info.isPlaying

            if trackChanged || !info.isPlaying {
                displayPosition = info.position
                lastKnownPosition = info.position
                lastSyncDate = Date()
            } else {
                let drift = abs(info.position - displayPosition)
                if drift > 2.0 {
                    displayPosition = info.position
                    lastKnownPosition = info.position
                    lastSyncDate = Date()
                } else if !isHoveringProgress {
                    lastKnownPosition = info.position
                    lastSyncDate = Date()
                }
            }

            accentColor = AppSettings.shared.themeFromArtwork
                ? ColorExtraction.accentColor(from: info.artwork)
                : Color(red: 0.4, green: 0.6, blue: 1.0)
            startInterpolationIfNeeded()
        } else {
            nowPlaying = nil
            lastTrackKey = ""
            stopInterpolation()
            displayPosition = 0
            lastKnownPosition = 0
            lastKnownDuration = 0
            lastKnownPlaying = false
        }
    }

    func togglePlayPause() {
        MediaController.shared.togglePlayPause()
    }

    func next() {
        MediaController.shared.next()
    }

    func previous() {
        MediaController.shared.previous()
    }

    func seek(to position: TimeInterval) {
        let duration = max(lastKnownDuration, 1)
        let clamped = min(max(position, 0), duration)
        displayPosition = clamped
        lastKnownPosition = clamped
        lastSyncDate = Date()
        MediaController.shared.seek(to: clamped)
    }

    func presentSystemNotification(_ notification: SystemNotification) {
        notificationDismissTask?.cancel()
        activeSystemNotification = notification
        isNotificationPreviewExpanded = false

        notificationDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            dismissSystemNotification()
        }
    }

    func dismissSystemNotification() {
        notificationDismissTask?.cancel()
        notificationDismissTask = nil
        isNotificationPreviewExpanded = false
        activeSystemNotification = nil
    }

    func setNotificationPreviewExpanded(_ expanded: Bool) {
        isNotificationPreviewExpanded = expanded
    }

    private func startInterpolationIfNeeded() {
        guard interpolationTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickInterpolation()
            }
        }
        interpolationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopInterpolation() {
        interpolationTimer?.invalidate()
        interpolationTimer = nil
    }

    private func tickInterpolation() {
        guard lastKnownPlaying, lastKnownDuration > 0, !isHoveringProgress else { return }
        let elapsed = Date().timeIntervalSince(lastSyncDate)
        displayPosition = min(lastKnownPosition + elapsed, lastKnownDuration)
    }
}

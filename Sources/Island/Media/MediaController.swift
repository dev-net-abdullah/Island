import Foundation

@MainActor
final class MediaController {
    static let shared = MediaController()

    private let sources: [MediaSource] = [AppleMusicSource(), SpotifySource()]
    private var pollTimer: Timer?
    private var activeSource: MediaSource?
    private var lastPlayingSourceName: String?

    var onUpdate: ((NowPlaying?) -> Void)?

    private init() {}

    func start() {
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        pollTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        refresh()
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func refresh() {
        let results = sources.compactMap { source -> (MediaSource, NowPlaying)? in
            guard let info = source.fetchNowPlaying() else { return nil }
            return (source, info)
        }

        let playing = results.filter { $0.1.isPlaying }
        let selected: (MediaSource, NowPlaying)?

        if let lastName = lastPlayingSourceName,
           let match = playing.first(where: { $0.1.sourceName == lastName }) {
            selected = match
        } else if let firstPlaying = playing.first {
            selected = firstPlaying
            lastPlayingSourceName = firstPlaying.1.sourceName
        } else if let lastName = lastPlayingSourceName,
                  let match = results.first(where: { $0.1.sourceName == lastName }) {
            selected = match
        } else {
            selected = results.first
        }

        if let selected, selected.1.isPlaying {
            lastPlayingSourceName = selected.1.sourceName
        }

        activeSource = selected?.0
        onUpdate?(selected?.1)
    }

    func togglePlayPause() {
        activeSource?.togglePlayPause()
        refresh()
    }

    func next() {
        activeSource?.next()
        refresh()
    }

    func previous() {
        activeSource?.previous()
        refresh()
    }

    func seek(to position: TimeInterval) {
        activeSource?.seek(to: position)
        refresh()
    }
}

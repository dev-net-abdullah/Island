import AppKit

final class SpotifySource: MediaSource {
    let name = "Spotify"

    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == "com.spotify.client"
        }
    }

    func fetchNowPlaying() -> NowPlaying? {
        guard isRunning else { return nil }

        // Single AppleScript call keeps title/position/duration in sync.
        // Spotify: duration is milliseconds, player position is seconds.
        let raw = AppleScriptRunner.run(
            """
            tell application "Spotify"
                if player state is stopped then return ""
                set trackName to name of current track
                set trackArtist to artist of current track
                set trackAlbum to album of current track
                set trackDuration to duration of current track
                set trackPosition to player position
                set trackState to player state as string
                set trackArt to artwork url of current track
                return trackName & "|||" & trackArtist & "|||" & trackAlbum & "|||" & trackDuration & "|||" & trackPosition & "|||" & trackState & "|||" & trackArt
            end tell
            """
        ) ?? ""

        guard !raw.isEmpty else { return nil }

        let parts = raw.components(separatedBy: "|||")
        guard parts.count >= 7 else { return nil }

        let title = parts[0]
        guard !title.isEmpty else { return nil }

        let artist = parts[1]
        let album = parts[2]
        let durationMs = Double(parts[3]) ?? 0
        let positionSeconds = Double(parts[4]) ?? 0
        let isPlaying = parts[5] == "playing"
        let artworkURL = parts.count > 6 ? parts[6] : nil

        let artwork = artworkURL.flatMap { URL(string: $0) }.flatMap { ArtworkCache.shared.image(for: $0) }

        return NowPlaying(
            title: title,
            artist: artist,
            album: album,
            duration: durationMs / 1000.0,
            position: positionSeconds,
            isPlaying: isPlaying,
            artwork: artwork,
            sourceName: name
        )
    }

    func play() {
        AppleScriptRunner.run("tell application \"Spotify\" to play")
    }

    func pause() {
        AppleScriptRunner.run("tell application \"Spotify\" to pause")
    }

    func togglePlayPause() {
        AppleScriptRunner.run("tell application \"Spotify\" to playpause")
    }

    func next() {
        AppleScriptRunner.run("tell application \"Spotify\" to next track")
    }

    func previous() {
        AppleScriptRunner.run("tell application \"Spotify\" to previous track")
    }

    func seek(to position: TimeInterval) {
        AppleScriptRunner.run(
            """
            tell application "Spotify"
                set player position to \(position)
            end tell
            """
        )
    }
}

final class ArtworkCache {
    static let shared = ArtworkCache()

    private var cache: [URL: NSImage] = [:]
    private var inFlight: Set<URL> = []
    private let lock = NSLock()

    func image(for url: URL) -> NSImage? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[url] { return cached }
        guard !inFlight.contains(url) else { return nil }
        inFlight.insert(url)
        fetch(url)
        return nil
    }

    private func fetch(_ url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self, let data, let image = NSImage(data: data) else {
                self?.removeInFlight(url)
                return
            }
            self.lock.lock()
            self.cache[url] = image
            self.inFlight.remove(url)
            self.lock.unlock()
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .artworkCacheUpdated, object: url)
            }
        }.resume()
    }

    private func removeInFlight(_ url: URL) {
        lock.lock()
        inFlight.remove(url)
        lock.unlock()
    }
}

extension Notification.Name {
    static let artworkCacheUpdated = Notification.Name("artworkCacheUpdated")
}

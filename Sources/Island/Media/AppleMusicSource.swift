import AppKit

final class AppleMusicSource: MediaSource {
    let name = "Apple Music"

    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == "com.apple.Music"
        }
    }

    func fetchNowPlaying() -> NowPlaying? {
        guard isRunning else { return nil }

        let title = AppleScriptRunner.run(
            """
            tell application "Music"
                if player state is stopped then return ""
                return name of current track
            end tell
            """
        ) ?? ""

        guard !title.isEmpty else { return nil }

        let artist = AppleScriptRunner.run(
            """
            tell application "Music"
                return artist of current track
            end tell
            """
        ) ?? ""

        let album = AppleScriptRunner.run(
            """
            tell application "Music"
                return album of current track
            end tell
            """
        ) ?? ""

        let duration = AppleScriptRunner.runNumber(
            """
            tell application "Music"
                return duration of current track
            end tell
            """
        ) ?? 0

        let position = AppleScriptRunner.runNumber(
            """
            tell application "Music"
                return player position
            end tell
            """
        ) ?? 0

        let isPlaying = AppleScriptRunner.run(
            """
            tell application "Music"
                return player state as string
            end tell
            """
        ) == "playing"

        let artwork = fetchArtwork()

        return NowPlaying(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: position,
            isPlaying: isPlaying,
            artwork: artwork,
            sourceName: name
        )
    }

    func play() {
        AppleScriptRunner.run("tell application \"Music\" to play")
    }

    func pause() {
        AppleScriptRunner.run("tell application \"Music\" to pause")
    }

    func togglePlayPause() {
        AppleScriptRunner.run("tell application \"Music\" to playpause")
    }

    func next() {
        AppleScriptRunner.run("tell application \"Music\" to next track")
    }

    func previous() {
        AppleScriptRunner.run("tell application \"Music\" to previous track")
    }

    func seek(to position: TimeInterval) {
        let clamped = max(0, position)
        AppleScriptRunner.run(
            """
            tell application "Music"
                set player position to \(clamped)
            end tell
            """
        )
    }

    private func fetchArtwork() -> NSImage? {
        var error: NSDictionary?
        let script = NSAppleScript(source: """
            tell application "Music"
                try
                    return raw data of artwork 1 of current track
                on error
                    return ""
                end try
            end tell
            """)
        guard let descriptor = script?.executeAndReturnError(&error), error == nil else {
            return nil
        }

        if descriptor.descriptorType == typeNull {
            return nil
        }

        let data = descriptor.data
        if !data.isEmpty, let image = NSImage(data: data) {
            return image
        }

        return nil
    }
}

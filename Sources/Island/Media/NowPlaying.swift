import AppKit

struct NowPlaying: Equatable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var position: TimeInterval
    var isPlaying: Bool
    var artwork: NSImage?
    var sourceName: String

    static let empty = NowPlaying(
        title: "",
        artist: "",
        album: "",
        duration: 0,
        position: 0,
        isPlaying: false,
        artwork: nil,
        sourceName: ""
    )

    var hasContent: Bool {
        !title.isEmpty
    }
}

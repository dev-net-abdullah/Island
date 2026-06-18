import Foundation

protocol MediaSource: AnyObject {
    var name: String { get }
    var isRunning: Bool { get }
    func fetchNowPlaying() -> NowPlaying?
    func play()
    func pause()
    func togglePlayPause()
    func next()
    func previous()
    func seek(to position: TimeInterval)
}

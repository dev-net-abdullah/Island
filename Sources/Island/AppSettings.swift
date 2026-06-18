import Combine
import Foundation

enum PillSize: String, CaseIterable, Identifiable {
    case compact
    case `default`
    case large

    var id: String { rawValue }

    var label: String {
        switch self {
        case .compact: return "Compact"
        case .default: return "Default"
        case .large: return "Large"
        }
    }

    var scale: CGFloat {
        switch self {
        case .compact: return 0.85
        case .default: return 1.0
        case .large: return 1.15
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var themeFromArtwork: Bool {
        didSet { UserDefaults.standard.set(themeFromArtwork, forKey: Keys.themeFromArtwork) }
    }

    @Published var blurredArtworkBackground: Bool {
        didSet { UserDefaults.standard.set(blurredArtworkBackground, forKey: Keys.blurredArtworkBackground) }
    }

    @Published var pillSize: PillSize {
        didSet { UserDefaults.standard.set(pillSize.rawValue, forKey: Keys.pillSize) }
    }

    @Published var alwaysVisible: Bool {
        didSet { UserDefaults.standard.set(alwaysVisible, forKey: Keys.alwaysVisible) }
    }

    @Published var systemNotificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(systemNotificationsEnabled, forKey: Keys.systemNotificationsEnabled)
            if systemNotificationsEnabled {
                SystemNotificationMonitor.shared.resetCursor()
            }
        }
    }

    @Published var audioWaveEnabled: Bool {
        didSet { UserDefaults.standard.set(audioWaveEnabled, forKey: Keys.audioWaveEnabled) }
    }

    private enum Keys {
        static let themeFromArtwork = "themeFromArtwork"
        static let blurredArtworkBackground = "blurredArtworkBackground"
        static let pillSize = "pillSize"
        static let alwaysVisible = "alwaysVisible"
        static let systemNotificationsEnabled = "systemNotificationsEnabled"
        static let audioWaveEnabled = "audioWaveEnabled"
    }

    private init() {
        let defaults = UserDefaults.standard
        themeFromArtwork = defaults.object(forKey: Keys.themeFromArtwork) as? Bool ?? true
        blurredArtworkBackground = defaults.object(forKey: Keys.blurredArtworkBackground) as? Bool ?? true
        alwaysVisible = defaults.object(forKey: Keys.alwaysVisible) as? Bool ?? false
        systemNotificationsEnabled = defaults.object(forKey: Keys.systemNotificationsEnabled) as? Bool ?? false
        audioWaveEnabled = defaults.object(forKey: Keys.audioWaveEnabled) as? Bool ?? true
        let sizeRaw = defaults.string(forKey: Keys.pillSize) ?? PillSize.default.rawValue
        pillSize = PillSize(rawValue: sizeRaw) ?? .default
    }
}

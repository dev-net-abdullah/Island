import AppKit
import Foundation

struct SystemNotification: Equatable, Identifiable {
    let id: Int64
    let bundleID: String
    let title: String
    let subtitle: String?
    let body: String?
    let deliveredAt: Date

    var appName: String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return bundleID.split(separator: ".").last.map(String.init) ?? bundleID
    }

    var appIcon: NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    var primaryLine: String {
        if !title.isEmpty { return title }
        if let subtitle, !subtitle.isEmpty { return subtitle }
        return body ?? appName
    }

    var secondaryLine: String? {
        if !title.isEmpty {
            if let subtitle, !subtitle.isEmpty { return subtitle }
            if let body, !body.isEmpty { return body }
            return appName
        }
        if let body, !body.isEmpty { return body }
        return appName
    }
}

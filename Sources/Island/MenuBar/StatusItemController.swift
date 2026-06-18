import AppKit
import Combine
import ServiceManagement

@MainActor
final class StatusItemController {
    private let statusItem: NSStatusItem
    private let islandController: IslandController
    private let settings = AppSettings.shared

    init(islandController: IslandController) {
        self.islandController = islandController
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            if let icon = IslandAssets.menuBarIcon {
                button.image = icon
            } else {
                button.image = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Island")
                button.image?.isTemplate = true
            }
            button.image?.accessibilityDescription = "Island"
        }

        rebuildMenu()
        observeSettings()
    }

    private func observeSettings() {
        settings.objectWillChange.sink { [weak self] _ in
            self?.rebuildMenu()
        }.store(in: &cancellables)
    }

    private var cancellables = Set<AnyCancellable>()

    private func rebuildMenu() {
        let menu = NSMenu()

        let themeItem = NSMenuItem(
            title: "Theme from Artwork",
            action: #selector(toggleThemeFromArtwork),
            keyEquivalent: ""
        )
        themeItem.target = self
        themeItem.state = settings.themeFromArtwork ? .on : .off
        menu.addItem(themeItem)

        let blurItem = NSMenuItem(
            title: "Blurred Artwork Background",
            action: #selector(toggleBlurredBackground),
            keyEquivalent: ""
        )
        blurItem.target = self
        blurItem.state = settings.blurredArtworkBackground ? .on : .off
        menu.addItem(blurItem)

        let alwaysVisibleItem = NSMenuItem(
            title: "Always Show Island",
            action: #selector(toggleAlwaysVisible),
            keyEquivalent: ""
        )
        alwaysVisibleItem.target = self
        alwaysVisibleItem.state = settings.alwaysVisible ? .on : .off
        menu.addItem(alwaysVisibleItem)

        let waveItem = NSMenuItem(
            title: "Audio Waves",
            action: #selector(toggleAudioWaves),
            keyEquivalent: ""
        )
        waveItem.target = self
        waveItem.state = settings.audioWaveEnabled ? .on : .off
        menu.addItem(waveItem)

        let notifyItem = NSMenuItem(
            title: notificationMenuTitle,
            action: #selector(toggleSystemNotifications),
            keyEquivalent: ""
        )
        notifyItem.target = self
        notifyItem.state = settings.systemNotificationsEnabled ? .on : .off
        if settings.systemNotificationsEnabled, SystemNotificationMonitor.shared.accessDenied {
            notifyItem.toolTip = "Grant Island Full Disk Access in System Settings, then quit and reopen."
        }
        menu.addItem(notifyItem)

        menu.addItem(.separator())

        let sizeMenu = NSMenu()
        for size in PillSize.allCases {
            let item = NSMenuItem(title: size.label, action: #selector(selectPillSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = size.rawValue
            item.state = settings.pillSize == size ? .on : .off
            sizeMenu.addItem(item)
        }
        let sizeItem = NSMenuItem(title: "Pill Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = isLaunchAtLoginEnabled() ? .on : .off
        menu.addItem(loginItem)

        let automationItem = NSMenuItem(
            title: "Open Automation Settings…",
            action: #selector(openAutomationSettings),
            keyEquivalent: ""
        )
        automationItem.target = self
        menu.addItem(automationItem)

        let fullDiskItem = NSMenuItem(
            title: "Open Full Disk Access Settings…",
            action: #selector(openFullDiskAccessSettings),
            keyEquivalent: ""
        )
        fullDiskItem.target = self
        menu.addItem(fullDiskItem)

        let testNotifItem = NSMenuItem(
            title: "Preview Test Notification",
            action: #selector(showTestNotification),
            keyEquivalent: ""
        )
        testNotifItem.target = self
        menu.addItem(testNotifItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Island", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func toggleThemeFromArtwork() {
        settings.themeFromArtwork.toggle()
        rebuildMenu()
    }

    @objc private func toggleBlurredBackground() {
        settings.blurredArtworkBackground.toggle()
        rebuildMenu()
    }

    @objc private func toggleAlwaysVisible() {
        settings.alwaysVisible.toggle()
        rebuildMenu()
    }

    @objc private func toggleAudioWaves() {
        settings.audioWaveEnabled.toggle()
        rebuildMenu()
    }

    private var notificationMenuTitle: String {
        guard settings.systemNotificationsEnabled else { return "System Notifications" }
        switch SystemNotificationMonitor.shared.statusSummary {
        case "Needs Full Disk Access":
            return "System Notifications (Needs FDA)"
        case "Active":
            return "System Notifications"
        default:
            return "System Notifications"
        }
    }

    @objc private func toggleSystemNotifications() {
        settings.systemNotificationsEnabled.toggle()
        rebuildMenu()

        if settings.systemNotificationsEnabled {
            SystemNotificationMonitor.shared.resetCursor()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.rebuildMenu()
                if SystemNotificationMonitor.shared.accessDenied {
                    self.openFullDiskAccessSettings()
                }
            }
        }
    }

    @objc private func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func showTestNotification() {
        islandController.showTestNotification()
    }

    @objc private func selectPillSize(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let size = PillSize(rawValue: raw) else { return }
        settings.pillSize = size
        rebuildMenu()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if isLaunchAtLoginEnabled() {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Launch at login error: \(error.localizedDescription)")
        }
        rebuildMenu()
    }

    @objc private func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        islandController.destroy()
        NSApp.terminate(nil)
    }

    private func isLaunchAtLoginEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled
    }
}

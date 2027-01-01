import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            let symbolName = "externaldrive"
            if let icon = NSImage(systemSymbolName: symbolName, accessibilityDescription: NSLocalizedString("app_name", comment: "App name")) {
                icon.isTemplate = true
                button.image = icon
            } else {
                button.title = "SSD"
            }
            button.toolTip = NSLocalizedString("menu_tooltip", comment: "Menu bar tooltip")
        }

        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let drives = DriveMonitor.fetchExternalDrives()

        if drives.isEmpty {
            let emptyItem = NSMenuItem(
                title: NSLocalizedString("no_external_drives", comment: "Shown when no external drives are connected"),
                action: nil,
                keyEquivalent: ""
            )
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for drive in drives {
                let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
                item.isEnabled = false
                item.attributedTitle = formattedTitle(for: drive)
                menu.addItem(item)
            }
        }

        menu.addItem(NSMenuItem.separator())

        let launchAtLoginItem = NSMenuItem(
            title: NSLocalizedString("launch_at_login", comment: "Toggle launch at login"),
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginItem.target = self
        launchAtLoginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(launchAtLoginItem)

        let aboutItem = NSMenuItem(
            title: NSLocalizedString("about_app", comment: "About menu item"),
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(
            title: NSLocalizedString("quit_app", comment: "Quit menu item"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApp
        menu.addItem(quitItem)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = NSLocalizedString("launch_at_login_error", comment: "Error toggling launch at login")
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.2"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "3"
        let options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: NSLocalizedString("app_name", comment: "App name"),
            .applicationVersion: version,
            .version: build,
            .credits: NSAttributedString(
                string: "© 2026 Luis Mercado",
                attributes: [
                    .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            )
        ]
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    private func formattedTitle(for drive: ExternalDrive) -> NSAttributedString {
        let title = NSMutableAttributedString(
            string: drive.displayName,
            attributes: [
                .font: NSFont.menuFont(ofSize: 0),
                .foregroundColor: NSColor.labelColor
            ]
        )

        let connectionLabel = NSLocalizedString("connection_separator", comment: "Separator between drive name and connection type")
        let suffix = NSAttributedString(
            string: "\(connectionLabel)\(drive.connectionType)",
            attributes: [
                .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )

        title.append(suffix)
        return title
    }
}

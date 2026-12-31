import AppKit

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

        let quitItem = NSMenuItem(
            title: NSLocalizedString("quit_app", comment: "Quit menu item"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApp
        menu.addItem(quitItem)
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

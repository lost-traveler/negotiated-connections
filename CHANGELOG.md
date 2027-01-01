# Changelog

All notable changes to **Negotiated Connections** are documented in this file.

## [0.1.2] - 2026-12-31

### Added
- **Launch at Login toggle:** Added a localized **Launch at Login** / **Abrir al iniciar sesión** option in the menu using macOS's native `SMAppService.mainApp` API (no helper bundle or LaunchAgent plist required).

## [0.1.1] - 2026-12-31

### Fixed
- **SD card detection on built-in readers:** Cards inserted into Apple Silicon's built-in SDXC slot now appear in the menu with `Secure Digital` as their connection type (macOS reports the slot as `Physical Interconnect Location = Internal`).
- **Removable volume mapping:** Removed the `volumeIsInternal` filter during mounted volume lookup so volumes on built-in SDXC cards resolve to their volume names.
- **Empty card reader filtering:** Added whole-media inspection (`IOMedia` `Whole` + `Size > 0`) to avoid listing empty built-in or USB card reader slots.

## [0.1.0] - 2026-12-31

### Added
- Initial macOS menu bar utility (`LSUIElement = true`) using native `IOKit` and `DiskArbitration` APIs with on-demand updates (`menuNeedsUpdate(_:)`).
- Adaptive monochrome `externaldrive` SF Symbol menu bar icon (white in Dark Mode, black in Light Mode).
- External drive connection detection with `Thunderbolt` / `USB4` differentiation for external `PCI-Express` enclosures.
- Physical device grouping and virtual disk image filtering (`.dmg`, `Disk Image`, `Virtual Interface`).
- English and Spanish localization following the macOS system language.
- Minimal **About…** / **Acerca de…** standard macOS panel and **Quit** / **Salir** menu items.
- Minimal `AppIcon.icns` generated reproducibly via `Scripts/generate_icon.swift` and previewed in `README.md`.

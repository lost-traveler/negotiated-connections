<p align="center">
  <img src="assets/icon.png" width="128" height="128" alt="Negotiated Connections icon">
</p>

<h1 align="center">Negotiated Connections</h1>

<p align="center">
  A minimal, zero-dependency macOS menu bar utility that lists connected external drives and their negotiated physical connection type (<code>PCI-Express</code>, <code>Thunderbolt</code>, <code>USB4</code>, <code>USB</code>, <code>Secure Digital</code>, <code>SATA</code>, etc.). Nothing else.
</p>

## Features

- **Menu bar only:** Runs as an `LSUIElement` app with no Dock icon and no main window.
- **Adaptive monochrome icon:** Uses the `externaldrive` SF Symbol marked as a template image so macOS renders it white in Dark Mode and black in Light Mode.
- **Zero idle polling:** Queries `IOKit` and `DiskArbitration` only when you click the menu bar icon (`menuNeedsUpdate(_:)`).
- **Physical device grouping:** Deduplicates physical external drives even when they host multiple APFS volumes, and excludes internal drives and virtual disk images (`.dmg`).
- **Thunderbolt / USB4 detection:** Distinguishes `Thunderbolt` and `USB4` enclosures when macOS reports `Physical Interconnect` as external `PCI-Express`.
- **System-language localization:** Automatically adapts to English and Spanish based on the macOS system language.

## Requirements

- macOS 13.0 or later
- Swift Command Line Tools (`xcode-select --install`)

## Build

```bash
chmod +x build.sh
./build.sh
```

This generates `build/Negotiated Connections.app` with an ad-hoc signature.

To regenerate `Resources/AppIcon.icns` from the `externaldrive` SF Symbol:

```bash
swift Scripts/generate_icon.swift Resources/AppIcon.icns
```

## Install

Move `build/Negotiated Connections.app` to `/Applications` and open it. Add it to **System Settings > General > Login Items** if you want it to start automatically.

## License

MIT — see [LICENSE](LICENSE).

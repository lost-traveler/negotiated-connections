import AppKit

let outputURL = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/AppIcon.icns")
let fileManager = FileManager.default
try? fileManager.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIconPNG(size: Int) -> Data? {
    let canvasSize = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }
    rep.size = NSSize(width: canvasSize, height: canvasSize)

    NSGraphicsContext.saveGraphicsState()
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.setShouldAntialias(true)
    cg.interpolationQuality = .high

    // macOS standard icon inset (~10% padding around rounded square)
    let inset = canvasSize * (100.0 / 1024.0)
    let rect = CGRect(
        x: inset,
        y: inset,
        width: canvasSize - inset * 2.0,
        height: canvasSize - inset * 2.0
    )
    let cornerRadius = rect.width * 0.2237
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle soft drop shadow for larger sizes
    if size >= 64 {
        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -canvasSize * 0.015),
            blur: canvasSize * 0.03,
            color: NSColor(calibratedWhite: 0.0, alpha: 0.28).cgColor
        )
        cg.addPath(path)
        cg.setFillColor(NSColor(calibratedWhite: 0.12, alpha: 1.0).cgColor)
        cg.fillPath()
        cg.restoreGState()
    }

    // Minimalist charcoal/graphite vertical gradient background
    cg.saveGState()
    cg.addPath(path)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gradientColors = [
        NSColor(calibratedRed: 0.18, green: 0.18, blue: 0.20, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.09, green: 0.09, blue: 0.10, alpha: 1.0).cgColor
    ] as CFArray
    let locations: [CGFloat] = [0.0, 1.0]
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: locations) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: []
        )
    }

    // Hairline inner highlight border
    let strokeWidth = max(1.0, canvasSize * (2.0 / 1024.0))
    let borderRect = rect.insetBy(dx: strokeWidth / 2.0, dy: strokeWidth / 2.0)
    let borderPath = CGPath(
        roundedRect: borderRect,
        cornerWidth: cornerRadius - strokeWidth / 2.0,
        cornerHeight: cornerRadius - strokeWidth / 2.0,
        transform: nil
    )
    cg.addPath(borderPath)
    cg.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.14).cgColor)
    cg.setLineWidth(strokeWidth)
    cg.strokePath()
    cg.restoreGState()

    // Draw the exact SF Symbol used in the menu bar ("externaldrive")
    let symbolPointSize = rect.width * 0.44
    let config = NSImage.SymbolConfiguration(pointSize: symbolPointSize, weight: .light)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))

    if let symbol = NSImage(systemSymbolName: "externaldrive", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let symSize = symbol.size
        let maxDim = rect.width * 0.62
        let scale = min(maxDim / symSize.width, maxDim / symSize.height)
        let drawSize = NSSize(width: symSize.width * scale, height: symSize.height * scale)
        let drawRect = NSRect(
            x: rect.midX - drawSize.width / 2.0,
            y: rect.midY - drawSize.height / 2.0,
            width: drawSize.width,
            height: drawSize.height
        )
        symbol.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 0.96)
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var bigEndian = value.bigEndian
    withUnsafeBytes(of: &bigEndian) { data.append(contentsOf: $0) }
}

// Standard modern PNG-based Apple ICNS chunk types
let chunkSpecs: [(String, Int)] = [
    ("icp4", 16),   // 16x16
    ("ic11", 32),   // 16x16@2x
    ("icp5", 32),   // 32x32
    ("ic12", 64),   // 32x32@2x
    ("ic07", 128),  // 128x128
    ("ic13", 256),  // 128x128@2x
    ("ic08", 256),  // 256x256
    ("ic14", 512),  // 256x256@2x
    ("ic09", 512),  // 512x512
    ("ic10", 1024)  // 512x512@2x
]

var body = Data()
for (osType, size) in chunkSpecs {
    guard let pngData = renderIconPNG(size: size) else {
        fatalError("Failed to render \(size)x\(size) icon")
    }
    body.append(contentsOf: osType.utf8)
    appendUInt32BE(&body, UInt32(pngData.count + 8))
    body.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
appendUInt32BE(&icnsData, UInt32(body.count + 8))
icnsData.append(body)

try icnsData.write(to: outputURL)
print("Generated ICNS: \(outputURL.path) (\(icnsData.count) bytes)")

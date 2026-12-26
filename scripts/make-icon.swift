// Draws Resources/AppIcon.icns. Run from the project folder: swift scripts/make-icon.swift
import AppKit

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func fill(_ path: CGPath, from top: NSColor, to bottom: NSColor) {
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.addPath(path)
    context.clip()
    NSGradient(starting: top, ending: bottom)!.draw(in: path.boundingBoxOfPath, angle: -90)
    context.restoreGState()
}

/// The outlines of "ế" from bottom to top: letter, circumflex, acute. Centred on the canvas.
func letterParts(height: CGFloat) -> [CGPath] {
    let base = NSFont.systemFont(ofSize: 600, weight: .heavy)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 600) } ?? base
    var character: UniChar = 0x1EBF, glyph: CGGlyph = 0
    CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
    let path = CTFontCreatePathForGlyph(font, glyph, nil)!
    let bounds = path.boundingBoxOfPath
    let scale = height / bounds.height
    var transform = CGAffineTransform(translationX: 512, y: 512)
        .scaledBy(x: scale, y: scale)
        .translatedBy(x: -bounds.midX, y: -bounds.midY)
    return path.copy(using: &transform)!.componentsSeparated()
        .sorted { $0.boundingBoxOfPath.midY < $1.boundingBoxOfPath.midY }
}

/// Draws on a 1024-point canvas, following the macOS icon grid (824-point tile).
func draw() {
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 186, cornerHeight: 186, transform: nil)
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    // Shadows ignore the canvas scale, so apply it here.
    let scale = context.ctm.a
    context.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 22 * scale, color: NSColor.black.withAlphaComponent(0.28).cgColor)
    context.addPath(tile)
    context.setFillColor(color(0x12141B).cgColor)
    context.fillPath()
    context.restoreGState()
    fill(tile, from: color(0x2B2F3A), to: color(0x12141B))

    let parts = letterParts(height: 560)
    for part in parts.dropLast() { fill(part, from: .white, to: .white) }
    fill(parts.last!, from: color(0xFF7A59), to: color(0xFF4338))
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
        draw()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try image.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()
try FileManager.default.removeItem(at: iconset)
exit(tool.terminationStatus)

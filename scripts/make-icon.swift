// Génère l'icône de l'app : swift scripts/make-icon.swift <dossier AppIcon.appiconset>
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments[1])

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024

    // Corps de l'icône (grille macOS : 824 px centrés sur 1024), avec ombre.
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let path = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 20 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    NSColor.black.setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Fond : encre presque noire, légère lumière en haut.
    NSGradient(colors: [
        NSColor(red: 0.16, green: 0.17, blue: 0.20, alpha: 1),
        NSColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1),
    ])!.draw(in: path, angle: -90)

    // Lettre « C », sobre et centrée.
    let font = NSFont.systemFont(ofSize: 520 * s, weight: .bold)
    let text = NSAttributedString(string: "C", attributes: [
        .font: font,
        .foregroundColor: NSColor(white: 0.97, alpha: 1),
    ])
    let textSize = text.size()
    text.draw(at: NSPoint(x: (1024 * s - textSize.width) / 2, y: 330 * s + font.descender))

    // Un seul trait d'accent sous la lettre : la correction.
    NSColor(red: 1.0, green: 0.42, blue: 0.29, alpha: 1).setFill()
    let barW: CGFloat = 300 * s
    NSBezierPath(roundedRect: NSRect(x: 512 * s - barW / 2, y: 250 * s, width: barW, height: 30 * s),
                 xRadius: 15 * s, yRadius: 15 * s).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

var images: [[String: String]] = []
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let name = "icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"
        let data = drawIcon(size: CGFloat(px)).representation(using: .png, properties: [:])!
        try! data.write(to: outDir.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(base)x\(base)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: outDir.appendingPathComponent("Contents.json"))
print("OK")

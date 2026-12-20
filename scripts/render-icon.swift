// Renders the app icon from brand/icon.svg.
// Usage (repository root): swift scripts/render-icon.swift
//
// Outputs:
// - brand/AppIcon-1024.png: full opaque square (App Store, Icon Composer source).
// - AppIcon.appiconset: every macOS size, with the artwork inside the standard
//   macOS icon grid (824 px rounded square centered on a 1024 canvas, soft shadow).
import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let svgPath = root.appendingPathComponent("brand/icon.svg").path
let iconSet = root.appendingPathComponent("OndeAnotar/Resources/Assets.xcassets/AppIcon.appiconset")

guard let artwork = NSImage(contentsOfFile: svgPath) else { fatalError("Could not read \(svgPath)") }

func makeContext(_ size: Int, opaque: Bool) -> CGContext {
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    return CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                     space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue)!
}

func write(_ context: CGContext, to url: URL) {
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("✓ \(url.lastPathComponent)")
}

/// Full square, no transparency.
func renderSquare(size: Int, to url: URL) {
    let context = makeContext(size, opaque: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    artwork.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    write(context, to: url)
}

/// macOS grid: rounded square of 824/1024 with a 185/1024 corner radius and a soft shadow.
func renderMacIcon(size: Int, to url: URL) {
    let scale = CGFloat(size) / 1024
    let context = makeContext(size, opaque: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    let frame = NSRect(x: 100 * scale, y: 100 * scale, width: 824 * scale, height: 824 * scale)
    let shape = NSBezierPath(roundedRect: frame, xRadius: 185 * scale, yRadius: 185 * scale)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(srgbRed: 0.04, green: 0.09, blue: 0.25, alpha: 0.35)
    shadow.shadowBlurRadius = 28 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -12 * scale)
    shadow.set()
    NSColor(srgbRed: 0x3A / 255, green: 0x55 / 255, blue: 0xA0 / 255, alpha: 1).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    shape.addClip()
    artwork.draw(in: frame)
    NSGraphicsContext.restoreGraphicsState()
    write(context, to: url)
}

renderSquare(size: 1024, to: root.appendingPathComponent("brand/AppIcon-1024.png"))

let sizes: [(points: Int, scale: Int)] = [
    (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2),
]
var images: [[String: String]] = []
for (points, scale) in sizes {
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    renderMacIcon(size: points * scale, to: iconSet.appendingPathComponent(name))
    images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try! json.write(to: iconSet.appendingPathComponent("Contents.json"))
print("✓ Contents.json")

// Draws the app icon. Usage: swift make-icon.swift <output.iconset>
import AppKit
let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale, s = CGFloat(px) / 1024
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect: NSRect(x: x*s, y: y*s, width: w*s, height: h*s), xRadius: r*s, yRadius: r*s)
        }
        NSGradient(starting: NSColor(red: 0.20, green: 0.58, blue: 1, alpha: 1),
                   ending: NSColor(red: 0.05, green: 0.30, blue: 0.80, alpha: 1))!
            .draw(in: box(100, 100, 824, 824, 185), angle: -90)
        NSColor.white.setFill(); box(292, 220, 440, 550, 50).fill()
        NSColor(red: 0.08, green: 0.22, blue: 0.50, alpha: 1).setFill(); box(402, 710, 220, 110, 35).fill()
        NSColor(red: 0.62, green: 0.74, blue: 0.92, alpha: 1).setFill()
        for (y, w) in [(590, 300), (480, 300), (370, 190)] as [(CGFloat, CGFloat)] { box(362, y, w, 44, 22).fill() }
        let name = "icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
    }
}

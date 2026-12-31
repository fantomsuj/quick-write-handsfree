// Draws the app icon: a voice waveform that ends in a text cursor. Used by make-icon.sh.
import AppKit
import SwiftUI

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()   // drawn on a 1024 grid

    let plate = NSBezierPath(cgPath: Path(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                                          cornerRadius: 186, style: .continuous).cgPath)
    func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { .init(srgbRed: r, green: g, blue: b, alpha: a) }

    NSGraphicsContext.saveGraphicsState()
    let drop = NSShadow()   // shadows ignore the transform, so scale them by hand
    drop.shadowColor = rgb(0, 0, 0, 0.30)
    drop.shadowOffset = NSSize(width: 0, height: -12 * CGFloat(px) / 1024)
    drop.shadowBlurRadius = 28 * CGFloat(px) / 1024
    drop.set()
    rgb(0.16, 0.20, 0.80).set(); plate.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    plate.addClip()
    NSGradient(starting: rgb(0.36, 0.47, 1.00), ending: rgb(0.13, 0.14, 0.66))!.draw(in: plate, angle: -90)
    NSGradient(starting: rgb(0.65, 0.80, 1, 0.45), ending: rgb(0.65, 0.80, 1, 0))!
        .draw(fromCenter: NSPoint(x: 380, y: 940), radius: 0, toCenter: NSPoint(x: 380, y: 940), radius: 620, options: [])
    rgb(1, 1, 1, 0.28).set(); plate.lineWidth = 8; plate.stroke()   // lit edge, half of it clipped away
    NSGraphicsContext.restoreGraphicsState()

    // The voice, then the cursor it turns into
    for (i, h) in [CGFloat(150), 330, 450, 230].enumerated() {
        let bar = NSBezierPath(roundedRect: NSRect(x: 212 + CGFloat(i) * 106, y: 512 - h / 2, width: 64, height: h), xRadius: 32, yRadius: 32)
        NSGradient(starting: rgb(1, 1, 1), ending: rgb(0.84, 0.89, 1))!.draw(in: bar, angle: -90)
    }
    rgb(1, 0.80, 0.27).set()
    cursor(centerX: 734, bottom: 282, height: 460, width: 112, stroke: 44).stroke()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try draw(s).write(to: out.appendingPathComponent("icon_\(s)x\(s).png"))
    try draw(s * 2).write(to: out.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}

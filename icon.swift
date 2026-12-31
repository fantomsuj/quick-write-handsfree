// Draws the app icon: a microphone with a small closed lock. Usage: icon <out.iconset>
import AppKit

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()   // drawn on a 1024 grid

    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(srgbRed: 0.18, green: 0.47, blue: 0.50, alpha: 1),
               ending: NSColor(srgbRed: 0.07, green: 0.22, blue: 0.29, alpha: 1))!.draw(in: plate, angle: -90)

    let cream = NSColor(srgbRed: 0.98, green: 0.96, blue: 0.91, alpha: 1)
    cream.set()
    NSBezierPath(roundedRect: NSRect(x: 392, y: 440, width: 200, height: 370), xRadius: 100, yRadius: 100).fill()
    let stand = NSBezierPath()
    stand.lineWidth = 50; stand.lineCapStyle = .round
    stand.move(to: NSPoint(x: 312, y: 560))
    stand.line(to: NSPoint(x: 312, y: 540))
    stand.appendArc(withCenter: NSPoint(x: 492, y: 540), radius: 180, startAngle: 180, endAngle: 360)
    stand.line(to: NSPoint(x: 672, y: 560))
    stand.move(to: NSPoint(x: 492, y: 360)); stand.line(to: NSPoint(x: 492, y: 240))
    stand.move(to: NSPoint(x: 382, y: 240)); stand.line(to: NSPoint(x: 602, y: 240))
    stand.stroke()

    // Lock badge, with a plate-coloured rim so it separates from the microphone
    let body = NSRect(x: 610, y: 210, width: 220, height: 170)
    NSColor(srgbRed: 0.09, green: 0.27, blue: 0.34, alpha: 1).set()
    NSBezierPath(roundedRect: NSRect(x: 578, y: 178, width: 284, height: 340), xRadius: 90, yRadius: 90).fill()
    let amber = NSColor(srgbRed: 0.98, green: 0.72, blue: 0.30, alpha: 1)
    amber.set()
    NSBezierPath(roundedRect: body, xRadius: 38, yRadius: 38).fill()
    let shackle = NSBezierPath(); shackle.lineWidth = 38
    shackle.move(to: NSPoint(x: 658, y: 370)); shackle.line(to: NSPoint(x: 658, y: 408))
    shackle.appendArc(withCenter: NSPoint(x: 720, y: 408), radius: 62, startAngle: 180, endAngle: 0, clockwise: true)
    shackle.line(to: NSPoint(x: 782, y: 370))
    shackle.stroke()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try draw(s).write(to: out.appendingPathComponent("icon_\(s)x\(s).png"))
    try draw(s * 2).write(to: out.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}

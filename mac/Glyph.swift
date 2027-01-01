import AppKit

/// The menu bar picture: a voice waveform that ends in a text cursor.
enum Glyph {
    case attention, ready, notListening, listening

    var image: NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.set()
            func bar(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
                NSBezierPath(roundedRect: NSRect(x: x, y: y, width: 2, height: h), xRadius: 1, yRadius: 1).fill()
            }
            switch self {
            case .attention: bar(7.5, 7, 9); bar(7.5, 2, 2)   // an exclamation mark
            case .ready: for i in 0..<4 { bar(1.5 + CGFloat(i) * 3.5, 8, 2) }
            case .notListening: bar(5, 4, 10); bar(9.5, 4, 10)   // a pause sign
            case .listening:
                for (i, h) in [CGFloat(5), 11, 15, 8].enumerated() { bar(1.5 + CGFloat(i) * 3.5, 9 - h / 2, h) }
            }
            cursor(centerX: 18.25, bottom: 2, height: 14, width: 4.5, stroke: 1.5).stroke()
            return true
        }
        image.isTemplate = true
        return image
    }
}

extension Glyph {
    /// The waveform is only for when Claude's microphone is on.
    init(_ status: Status) {
        switch status {
        case .needsPermission, .notSetUp, .stopped: self = .attention
        case .claudeClosed, .ready: self = .ready
        case .starting, .restarting, .finishing: self = .notListening
        case .listening: self = .listening
        }
    }
}

/// An I-beam text cursor.
func cursor(centerX x: CGFloat, bottom y: CGFloat, height h: CGFloat, width w: CGFloat, stroke: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    p.lineWidth = stroke; p.lineCapStyle = .round
    p.move(to: NSPoint(x: x, y: y)); p.line(to: NSPoint(x: x, y: y + h))
    for end in [y, y + h] {
        p.move(to: NSPoint(x: x - w / 2, y: end)); p.line(to: NSPoint(x: x + w / 2, y: end))
    }
    return p
}

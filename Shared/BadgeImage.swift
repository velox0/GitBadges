import AppKit
import CoreText

extension Badge {
    fileprivate var tint: NSColor {
        let rgb: Int
        switch self {
        case .modified: rgb = 0xFFDA47
        case .added: rgb = 0x56E694
        case .untracked: rgb = 0x73BCFF
        case .renamed: rgb = 0xCAA5FF
        case .copied: rgb = 0x51E0DA
        case .deleted: rgb = 0xFF777A
        case .typeChanged: rgb = 0xFFAD65
        case .conflict: rgb = 0xFF617B
        case .ignored: rgb = 0xADB3BC
        }
        return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                       green: CGFloat((rgb >> 8) & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }

    var image: NSImage { FileBadge(working: self).image }
}

extension FileBadge {
    var image: NSImage {
        NSImage(size: NSSize(width: 128, height: 128), flipped: false) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            NSColor(srgbRed: 0.075, green: 0.09, blue: 0.12, alpha: 1).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 20, yRadius: 20).fill()
            let paired = self.staged != nil && self.working != nil
            if let staged = self.staged {
                self.draw(staged, in: context, center: paired ? 33 : 64, paired: paired)
                context.setFillColor(Badge.added.tint.cgColor)
                context.fill(CGRect(x: paired ? 8 : 20, y: 6, width: paired ? 51 : 88, height: 13))
            }
            if let working = self.working {
                self.draw(working, in: context, center: paired ? 95 : 64, paired: paired)
            }
            return true
        }
    }

    // Use glyph bounds to keep both letters legible in the 10-point list slot.
    private func draw(_ badge: Badge, in context: CGContext, center: CGFloat, paired: Bool) {
        let font = NSFont.systemFont(ofSize: 100, weight: .heavy) as CTFont
        var letter = badge.rawValue.utf16.first!
        var glyph = CGGlyph()
        guard CTFontGetGlyphsForCharacters(font, &letter, &glyph, 1),
              let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return }
        let box = path.boundingBoxOfPath
        let scale = min(103 / box.width, (staged == nil ? 96 : 86) / box.height)
        context.saveGState()
        context.translateBy(x: center, y: staged == nil ? 64 : 71)
        context.scaleBy(x: paired ? 51 / box.width : scale, y: scale)
        context.translateBy(x: -box.midX, y: -box.midY)
        context.addPath(path)
        context.setFillColor(badge.tint.cgColor)
        context.fillPath()
        context.restoreGState()
    }
}

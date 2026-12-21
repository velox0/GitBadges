import AppKit
import CoreText

struct BadgeAppearance: Equatable {
    let dark: Bool
    let accent: NSColor?

    static var current: BadgeAppearance {
        // The icon preference is optional. Older systems fall back to the
        // effective AppKit appearance and the usual Git palette.
        let style = UserDefaults.standard.string(forKey: "AppleIconAppearanceTheme") ?? ""
        let systemDark = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let dark = style.hasSuffix("Dark") || (!style.hasSuffix("Light") && systemDark)
        let accent = style.hasPrefix("Tinted") ? NSColor.controlAccentColor.usingColorSpace(.sRGB) : nil
        return BadgeAppearance(dark: dark, accent: accent)
    }

    var tint: NSColor? {
        accent?.blended(withFraction: dark ? 0.32 : 0.38, of: dark ? .white : .black) ?? accent
    }

    func ink(_ badge: Badge) -> NSColor {
        tint ?? badge.color(dark: dark)
    }
}

extension Badge {
    fileprivate func color(dark: Bool) -> NSColor {
        let rgb: Int
        switch self {
        case .modified: rgb = dark ? 0xFFDA3E : 0x946000
        case .added: rgb = dark ? 0x55F39F : 0x00743A
        case .untracked: rgb = dark ? 0x69C1FF : 0x005FBF
        case .renamed: rgb = dark ? 0xCFACFF : 0x7135AC
        case .copied: rgb = dark ? 0x51E0DA : 0x006864
        case .deleted: rgb = dark ? 0xFF777A : 0xBA262F
        case .typeChanged: rgb = dark ? 0xFFAD65 : 0xA34800
        case .conflict: rgb = dark ? 0xFF617B : 0xC0133F
        case .ignored: rgb = dark ? 0xADB3BC : 0x535E70
        }
        return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                       green: CGFloat((rgb >> 8) & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}

extension FinderBadge {
    func image(for appearance: BadgeAppearance) -> NSImage {
        switch self {
        case .status(let badge):
            return badge.image(for: appearance)
        case .repository:
            return NSImage(size: NSSize(width: 128, height: 128), flipped: false) { bounds in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                let orange = NSColor(srgbRed: 0.94, green: 0.31, blue: 0.20, alpha: 1)
                let ink = appearance.dark && appearance.accent != nil ? NSColor.black : .white

                context.saveGState()
                context.translateBy(x: bounds.midX, y: bounds.midY)
                context.rotate(by: .pi / 4)
                let diamond = NSBezierPath(roundedRect: NSRect(x: -46, y: -46, width: 92, height: 92),
                                           xRadius: 10, yRadius: 10)
                (appearance.tint ?? orange).setFill()
                diamond.fill()
                ink.setStroke()
                diamond.lineWidth = 4
                diamond.stroke()
                context.restoreGState()

                let fork = NSPoint(x: 52, y: 84)
                let tip = NSPoint(x: 89, y: 47)
                let base = NSPoint(x: 52, y: 35)
                let branch = NSBezierPath()
                branch.move(to: NSPoint(x: 36, y: 100))
                branch.line(to: tip)
                branch.move(to: fork)
                branch.line(to: base)
                branch.lineWidth = 11
                ink.setStroke()
                branch.stroke()
                ink.setFill()
                for point in [fork, tip, base] {
                    NSBezierPath(ovalIn: NSRect(x: point.x - 12, y: point.y - 12, width: 24, height: 24)).fill()
                }
                return true
            }
        }
    }
}

extension FileBadge {
    func image(for appearance: BadgeAppearance) -> NSImage {
        NSImage(size: NSSize(width: 128, height: 128), flipped: false) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext,
                  let first = self.staged ?? self.working else { return false }
            let last = self.working ?? first
            let face = appearance.dark
                ? NSColor(srgbRed: 0.052, green: 0.065, blue: 0.10, alpha: 1)
                : NSColor.white
            func shade(_ badge: Badge, _ fraction: CGFloat) -> NSColor {
                face.blended(withFraction: fraction, of: appearance.ink(badge)) ?? face
            }

            // The rim follows both status colors, with a softer tint inside.
            let tile = NSBezierPath(roundedRect: bounds, xRadius: 35, yRadius: 35)
            NSGradient(starting: shade(first, 0.68), ending: shade(last, 0.46))?.draw(in: tile, angle: -28)
            let inset = NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 5), xRadius: 30, yRadius: 30)
            NSGradient(starting: shade(first, 0.17), ending: shade(last, 0.035))?.draw(in: inset, angle: -75)

            let letters = [self.staged, self.working].compactMap { $0 }
            let font = NSFont.systemFont(ofSize: 100, weight: .heavy)
            let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? font
            let glyphs = letters.compactMap { $0.glyph(in: rounded) }
            guard glyphs.count == letters.count else { return false }

            // Fit the entire run with one scale, preserving each glyph's proportions.
            let gap: CGFloat = letters.count == 2 ? 6 : 0
            let width = glyphs.reduce(CGFloat.zero) { $0 + $1.boundingBoxOfPath.width }
            let height = glyphs.map { $0.boundingBoxOfPath.height }.max()!
            let scale = min((100 - gap) / width, (self.staged == nil ? 84 : 72) / height)
            var x = (bounds.width - width * scale - gap) / 2
            for (index, path) in glyphs.enumerated() {
                let box = path.boundingBoxOfPath
                context.saveGState()
                context.translateBy(x: x, y: self.staged == nil ? 64 : 71)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -box.minX, y: -box.midY)
                context.addPath(path)
                context.setFillColor(appearance.ink(letters[index]).cgColor)
                context.fillPath()
                context.restoreGState()
                if index == 0, self.staged != nil {
                    let line = NSRect(x: x, y: letters.count == 2 ? 26 : 15,
                                      width: box.width * scale, height: 11)
                    appearance.ink(.added).setFill()
                    NSBezierPath(roundedRect: line, xRadius: 5.5, yRadius: 5.5).fill()
                }
                x += box.width * scale + gap
            }
            return true
        }
    }
}

private extension Badge {
    func glyph(in font: CTFont) -> CGPath? {
        var letter = rawValue.utf16.first!
        var glyph = CGGlyph()
        guard CTFontGetGlyphsForCharacters(font, &letter, &glyph, 1) else { return nil }
        return CTFontCreatePathForGlyph(font, glyph, nil)
    }
}

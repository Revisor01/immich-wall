import CoreGraphics
import Foundation

/// Setzt mehrere Bilder lückenlos auf eine Fläche und beschneidet sie dabei so wenig wie möglich.
public enum Raster {
    public static let hoechstens = 9

    /// Plätze in der Reihenfolge der Bilder, Ursprung unten links; das erste liegt oben links.
    public static func zellen(_ verhaeltnisse: [Double], in s: CGSize, fuge: CGFloat = 0) -> [CGRect] {
        guard !verhaeltnisse.isEmpty, s.width > 0, s.height > 0 else { return [] }
        let v = verhaeltnisse.map { $0.isFinite && $0 > 0 ? min(max($0, 0.4), 3) : 1 }
        let zeilen = beste(v, breite: s.width, hoehe: s.height), spalten = beste(v.map { 1 / $0 }, breite: s.height, hoehe: s.width)
        if zeilen.guete <= spalten.guete {
            return legen(zeilen.gruppen, v, breite: s.width, hoehe: s.height, fuge: fuge).map { CGRect(x: $0.minX, y: s.height - $0.maxY, width: $0.width, height: $0.height) }
        }
        return legen(spalten.gruppen, v.map { 1 / $0 }, breite: s.height, hoehe: s.width, fuge: fuge).map { CGRect(x: $0.minY, y: s.height - $0.maxX, width: $0.height, height: $0.width) }
    }

    /// Alle Zeilenumbrüche durchprobieren: bei höchstens neun Bildern sind das 256.
    private static func beste(_ v: [Double], breite: Double, hoehe: Double) -> (gruppen: [Range<Int>], guete: Double) {
        var beste: (gruppen: [Range<Int>], guete: Double) = ([0..<v.count], .infinity)
        for muster in 0..<(1 << min(v.count - 1, 12)) {
            var gruppen: [Range<Int>] = [], start = 0
            for i in 1..<max(1, v.count) where muster & (1 << (i - 1)) != 0 { gruppen.append(start..<i); start = i }
            gruppen.append(start..<v.count)
            let hoehen = gruppen.map { breite / v[$0].reduce(0, +) }
            let guete = abs(log(hoehen.reduce(0, +) / hoehe)) + 0.3 * log(hoehen.max()! / hoehen.min()!)
            if guete < beste.guete { beste = (gruppen, guete) }
        }
        return beste
    }

    /// Ursprung oben links.
    private static func legen(_ gruppen: [Range<Int>], _ v: [Double], breite: Double, hoehe: Double, fuge: Double) -> [CGRect] {
        let hoehen = gruppen.map { breite / v[$0].reduce(0, +) }, f = (hoehe - fuge * Double(gruppen.count - 1)) / hoehen.reduce(0, +)
        var y = 0.0, plaetze: [CGRect] = []
        for (g, h) in zip(gruppen, hoehen) {
            let summe = v[g].reduce(0, +), frei = breite - fuge * Double(g.count - 1)
            var x = 0.0
            for i in g {
                let b = frei * v[i] / summe
                plaetze.append(CGRect(x: x, y: y, width: b, height: h * f))
                x += b + fuge
            }
            y += h * f + fuge
        }
        return plaetze
    }

    /// Wie bei `Rahmen`: `schirm` ist die ganze Fläche, `ausschnitt` der Teil für einen Bildschirm.
    public static func bauen(_ quellen: [URL], schirm: CGSize, ausschnitt: CGRect? = nil, fugen: Bool, ziel: URL) throws {
        guard let b = bild(quellen, schirm: schirm, ausschnitt: ausschnitt, fugen: fugen) else { throw Fehler("Das Raster ließ sich nicht bauen.") }
        try Rahmen.sichern(b, ziel)
    }

    public static func bild(_ quellen: [URL], schirm: CGSize, ausschnitt: CGRect? = nil, fugen: Bool) -> CGImage? {
        let teil = ausschnitt ?? CGRect(origin: .zero, size: schirm)
        guard let c = CGContext(data: nil, width: Int(teil.width), height: Int(teil.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = .high
        c.setFillColor(gray: 0.06, alpha: 1)
        c.fill(CGRect(origin: .zero, size: teil.size))
        c.translateBy(x: -teil.minX, y: -teil.minY)
        let masse = quellen.map { Pruefung.masse($0) ?? (1, 1) }
        let plaetze = zellen(masse.map { Double($0.0) / Double($0.1) }, in: schirm, fuge: fugen ? max(2, (schirm.height * 0.006).rounded()) : 0)
        for (i, genau) in plaetze.enumerated() {
            // Auf ganze Punkte, sonst schimmert zwischen den Bildern eine Haarlinie.
            let p = CGRect(x: genau.minX.rounded(), y: genau.minY.rounded(), width: genau.maxX.rounded() - genau.minX.rounded(), height: genau.maxY.rounded() - genau.minY.rounded())
            guard p.intersects(teil) else { continue }
            autoreleasepool {
                guard let d = try? Data(contentsOf: quellen[i]), let b = Pruefung.bild(d, kante: Rahmen.kante(masse[i], fuellt: p.size)) else { return }
                var r = Rahmen.mittig(b, in: p.size, fuellen: true)
                // Köpfe sitzen meist oben: beim Beschneiden bleibt oben mehr stehen.
                r.origin.y = (p.height - r.height) * 0.68
                c.saveGState()
                c.clip(to: p)
                c.draw(b, in: r.offsetBy(dx: p.minX, dy: p.minY))
                c.restoreGState()
            }
        }
        return c.makeImage()
    }
}

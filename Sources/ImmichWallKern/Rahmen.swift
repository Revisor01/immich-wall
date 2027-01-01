import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Zeigt Hochformate ganz, vor einer weichgezeichneten Fassung ihrer selbst, und schneidet Bilder für mehrere Bildschirme zu.
public enum Rahmen {
    /// Erst ab 5:4 füllt ein Bild den Querschirm, ohne dass Wichtiges wegfällt.
    public static func noetig(bild: (Int, Int), schirm: CGSize) -> Bool {
        guard bild.1 > 0, schirm.height > 0 else { return false }
        return Double(bild.0) / Double(bild.1) < 1.2 && schirm.width / schirm.height >= 1.2
    }

    /// Beginn aller Dateinamen zu diesem Bild; der Pfad steckt darin, weil Kameras Namen mehrfach vergeben.
    public static func vorsatz(_ datei: URL) -> String { "\(datei.deletingPathExtension().lastPathComponent)-\(String(pruefzahl(datei.standardizedFileURL.path), radix: 36))@" }

    /// Umfasst alle Bildschirme; Lücken durch versetzte Aufstellung gehören dazu.
    public static func gesamt(_ schirme: [CGRect]) -> CGRect { schirme.dropFirst().reduce(schirme.first ?? .zero) { $0.union($1) } }

    /// Lage eines Bildschirms in der Gesamtfläche, in dessen eigenen Bildpunkten.
    public static func ausschnitt(_ schirm: CGRect, in gesamt: CGRect, skala: CGFloat) -> CGRect {
        CGRect(x: (schirm.minX - gesamt.minX) * skala, y: (schirm.minY - gesamt.minY) * skala, width: schirm.width * skala, height: schirm.height * skala)
    }

    /// Längste Kante, mit der ein Bild die Fläche ohne Vergrößern füllt.
    public static func kante(_ bild: (Int, Int), fuellt s: CGSize) -> Int {
        guard bild.0 > 0, bild.1 > 0 else { return Int(max(s.width, s.height)) }
        let f = max(s.width / Double(bild.0), s.height / Double(bild.1))
        return Int((Double(max(bild.0, bild.1)) * f).rounded(.up))
    }

    /// `schirm` ist die ganze Fläche; mit `ausschnitt` entsteht nur der Teil für einen Bildschirm.
    public static func bauen(_ quelle: URL, schirm: CGSize, ausschnitt: CGRect? = nil, ziel: URL) throws {
        guard let fertig = bild(quelle, schirm: schirm, ausschnitt: ausschnitt) else { throw Fehler("Das Bild ließ sich nicht einpassen.") }
        try sichern(fertig, ziel)
    }

    public static func bild(_ quelle: URL, schirm: CGSize, ausschnitt: CGRect? = nil) -> CGImage? {
        let teil = ausschnitt ?? CGRect(origin: .zero, size: schirm), h = schirm.height
        let masse = Pruefung.masse(quelle) ?? (0, 0), einpassen = noetig(bild: masse, schirm: schirm)
        guard let daten = try? Data(contentsOf: quelle), let scharf = Pruefung.bild(daten, kante: einpassen ? Int(h) : kante(masse, fuellt: schirm)), let klein = Pruefung.bild(daten, kante: 640),
              let c = CGContext(data: nil, width: Int(teil.width), height: Int(teil.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        c.interpolationQuality = .high
        c.translateBy(x: -teil.minX, y: -teil.minY)
        if einpassen {
            let weich = weichgezeichnet(klein) ?? klein
            c.draw(weich, in: mittig(weich, in: schirm, fuellen: true))
            c.setFillColor(gray: 0, alpha: 0.25)
            c.fill(CGRect(origin: .zero, size: schirm))
            c.setShadow(offset: .zero, blur: h * 0.03, color: CGColor(gray: 0, alpha: 0.6))
        }
        c.draw(scharf, in: mittig(scharf, in: schirm, fuellen: !einpassen))
        return c.makeImage()
    }

    /// Für kleine Bilder gedacht: Auf große Flächen gezogen, sieht man den Unterschied nicht.
    public static func weichgezeichnet(_ klein: CGImage) -> CGImage? {
        let ci = CIImage(cgImage: klein)
        return CIContext().createCGImage(ci.clampedToExtent().applyingGaussianBlur(sigma: 22), from: ci.extent)
    }

    static func sichern(_ fertig: CGImage, _ ziel: URL) throws {
        try FileManager.default.createDirectory(at: ziel.deletingLastPathComponent(), withIntermediateDirectories: true)
        let neben = ziel.appendingPathExtension("neu")
        guard let z = CGImageDestinationCreateWithURL(neben as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw Fehler("Das Bild ließ sich nicht einpassen.") }
        CGImageDestinationAddImage(z, fertig, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(z) else { throw Fehler("Das Bild ließ sich nicht speichern.") }
        try? FileManager.default.removeItem(at: ziel)
        try FileManager.default.moveItem(at: neben, to: ziel)
    }

    static func mittig(_ i: CGImage, in s: CGSize, fuellen: Bool) -> CGRect {
        let fx = s.width / Double(i.width), fy = s.height / Double(i.height), f = fuellen ? max(fx, fy) : min(fx, fy)
        let w = Double(i.width) * f, h = Double(i.height) * f
        return CGRect(x: (s.width - w) / 2, y: (s.height - h) / 2, width: w, height: h)
    }
}

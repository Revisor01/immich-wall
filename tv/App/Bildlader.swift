import ImmichWallKern
import UIKit

/// Lädt und verkleinert Bilder abseits des Hauptthreads; der Speicher ist knapp bemessen, Apple TV HD hat nur 2 GB.
final class Bildlader: Sendable {
    static let eins = Bildlader()

    enum Form: Hashable, Sendable {
        /// Füllt die Fläche, Ecken gerundet.
        case kachel(CGSize, Int)
        case kreis(Int)
        /// Ganz, längste Kante in Bildpunkten.
        case ganz(Int)
    }

    private let netz: URLSession
    private let ablage: URLCache
    // NSCache ist laut Apple aus mehreren Threads benutzbar, nur nicht so gekennzeichnet.
    nonisolated(unsafe) private let speicher = NSCache<NSString, UIImage>()

    private init() {
        let k = URLSessionConfiguration.ephemeral
        ablage = URLCache(memoryCapacity: 0, diskCapacity: 200 << 20, directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Vorschau"))
        k.urlCache = ablage
        k.requestCachePolicy = .returnCacheDataElseLoad
        k.httpMaximumConnectionsPerHost = 6
        k.timeoutIntervalForRequest = 30
        netz = URLSession(configuration: k)
        speicher.totalCostLimit = ProcessInfo.processInfo.physicalMemory > 2_500_000_000 ? 160 << 20 : 70 << 20
    }

    private static func name(_ pfad: String, _ f: Form) -> NSString { "\(pfad)|\(f)" as NSString }

    func vorhanden(_ pfad: String, _ f: Form) -> UIImage? { speicher.object(forKey: Self.name(pfad, f)) }

    func bild(_ pfad: String, _ f: Form, _ q: Quellen) async throws -> UIImage {
        if let b = vorhanden(pfad, f) { return b }
        let d = try await q.daten(pfad, netz: netz)
        try Task.checkCancellation()
        guard let b = Self.formen(d, f) else { throw Fehler("Das geladene Bild ist beschädigt.") }
        speicher.setObject(b, forKey: Self.name(pfad, f), cost: Int(b.size.width * b.scale * b.size.height * b.scale) * 4)
        return b
    }

    func leeren() { speicher.removeAllObjects(); ablage.removeAllCachedResponses() }

    private static func formen(_ d: Data, _ f: Form) -> UIImage? {
        let flaeche: CGSize, radius: CGFloat
        switch f {
        case .ganz(let kante): return Pruefung.bild(d, kante: kante).map { UIImage(cgImage: $0) }
        case .kachel(let g, let r): flaeche = g; radius = CGFloat(r)
        case .kreis(let n): flaeche = CGSize(width: n, height: n); radius = CGFloat(n) / 2
        }
        guard let roh = Pruefung.bild(d, kante: Int(max(flaeche.width, flaeche.height) * 1.8)) else { return nil }
        return malen(flaeche, radius: radius) { c in
            let s = max(flaeche.width / CGFloat(roh.width), flaeche.height / CGFloat(roh.height)), g = CGSize(width: CGFloat(roh.width) * s, height: CGFloat(roh.height) * s)
            // Köpfe sitzen meist oben: beim Beschneiden bleibt oben mehr stehen.
            c.draw(roh, in: CGRect(x: (flaeche.width - g.width) / 2, y: (flaeche.height - g.height) * 0.65, width: g.width, height: g.height))
        }
    }

    /// Immer in Farbe: UIKit liest Bilder im Fokus als ARGB und stürzt bei Graustufen ab, die UIGraphicsImageRenderer von selbst wählt.
    static func malen(_ g: CGSize, radius: CGFloat, _ tun: (CGContext) -> Void) -> UIImage? {
        guard let c = CGContext(data: nil, width: Int(g.width), height: Int(g.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.interpolationQuality = .high
        c.addPath(CGPath(roundedRect: CGRect(origin: .zero, size: g), cornerWidth: min(radius, g.width / 2), cornerHeight: min(radius, g.height / 2), transform: nil))
        c.clip()
        tun(c)
        return c.makeImage().map { UIImage(cgImage: $0) }
    }
}

extension Foto {
    var klein: String { "assets/\(id)/thumbnail?size=thumbnail" }
    var gross: String { "assets/\(id)/thumbnail?size=preview" }
}

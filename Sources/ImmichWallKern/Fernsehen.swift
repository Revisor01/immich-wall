import CoreGraphics
import Foundation

/// Was auf dem Startbildschirm von Apple TV über der App liegt.
public enum Regal: String, Codable, CaseIterable, Sendable {
    case rueckblick, zufall, aus
    public var name: String {
        switch self {
        case .rueckblick: String(localized: "Heute vor … Jahren")
        case .zufall: String(localized: "Zufällige Fotos")
        case .aus: String(localized: "Nichts")
        }
    }
}

public enum Schaerfe: String, Codable, CaseIterable, Sendable {
    case automatisch, vorschau, voll
    public var name: String {
        switch self {
        case .automatisch: String(localized: "Automatisch")
        case .vorschau: String(localized: "Sparsam")
        case .voll: String(localized: "Volle Auflösung")
        }
    }

    /// Fassung von Immich; ältere Geräte ohne 4K kämen mit dem Original ins Stocken.
    public func groesse(vierK: Bool) -> String { self == .voll || (self == .automatisch && vierK) ? "fullsize" : "preview" }
}

/// Einstellungen der App für Apple TV; die Bildauswahl ist dieselbe wie am Mac.
public struct Fernsehen: Codable, Equatable, Sendable {
    public static let takte = [10, 20, 30, 60, 120, 300, 900, 3600]
    public static let ruhezeiten = [0, 30, 60, 90, 120, 300, 600]

    public var wand = Self.grund()
    /// Zeit je Bild.
    public var sekunden = 20
    public var uhr = false
    /// Nach so vielen Sekunden ohne Eingabe startet das Wandbild; 0 heißt nie.
    public var ruhezeit = 60
    public var beimOeffnen = false
    public var regal = Regal.rueckblick
    public var schaerfe = Schaerfe.automatisch

    public init() {}

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func l<T: Decodable>(_ k: CodingKeys, _ z: inout T) { if let v = try? c.decode(T.self, forKey: k) { z = v } }
        l(.wand, &wand); l(.sekunden, &sekunden); l(.uhr, &uhr); l(.ruhezeit, &ruhezeit); l(.beimOeffnen, &beimOeffnen); l(.regal, &regal); l(.schaerfe, &schaerfe)
        sekunden = max(5, sekunden)
    }

    static func grund() -> Einstellungen {
        var e = Einstellungen.neu(immich: true)
        e.format = .beide
        e.bewegung = .sanft
        e.mindestbreite = 1200
        // Vom Sofa aus liest sich die Beschriftung sonst zu klein.
        e.beschriftung.groesse = 1.3
        return e
    }
}

/// Wann nach Eingaben Ruhe herrscht.
public enum Ruhe {
    public static func faellig(letzte: Date, jetzt: Date, nach sekunden: Int, gesperrt: Bool) -> Bool {
        sekunden > 0 && !gesperrt && jetzt.timeIntervalSince(letzte) >= Double(sekunden)
    }
}

/// Verschiebt stehende Schrift mit jedem Bild ein wenig, damit sich nichts einbrennt.
public enum Wandern {
    static let schritte: [(Double, Double)] = [(0, 0), (1, 0.4), (0.5, 1), (-0.5, 0.8), (-1, 0.1), (-0.7, -0.8), (0.2, -1), (0.9, -0.5)]
    public static func versatz(_ n: Int, weite: Double = 12) -> CGSize {
        let (x, y) = schritte[((n % schritte.count) + schritte.count) % schritte.count]
        return CGSize(width: x * weite, height: y * weite)
    }
}

/// Adressen, mit denen andere Programme die App öffnen.
public enum Sprungziel: Equatable, Sendable {
    case wandbild, foto(String)

    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == "immichwall" else { return nil }
        let teil = url.pathComponents.filter { $0 != "/" }
        switch url.host()?.lowercased() {
        case "wandbild", "wall": self = .wandbild
        case "foto": guard teil.count == 1, UUID(uuidString: teil[0]) != nil else { return nil }; self = .foto(teil[0])
        default: return nil
        }
    }

    public var url: URL {
        switch self {
        case .wandbild: URL(string: "immichwall://wandbild")!
        case .foto(let id): URL(string: "immichwall://foto/\(id)")!
        }
    }
}

extension Beschriftung.Ecke {
    /// Platz der Uhr: immer oben, auf der Seite ohne Beschriftung.
    public var uhr: Beschriftung.Ecke { rechts ? .obenLinks : .obenRechts }
}

extension Quellen {
    /// Querformatige Fotos für den Startbildschirm; ohne Jahrestag füllt der Zufall auf.
    public func regal(_ art: Regal, anzahl: Int, jetzt: Date = Date()) async throws -> [Bild] {
        guard art != .aus else { return [] }
        var e = Fernsehen.grund()
        e.format = .quer
        e.motivwahl = art == .rueckblick ? .rueckblick : .zufall
        var a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(jetzt), systemDunkel: true, bildschirmbreite: 1920, meiden: [], gemerktOrdner: ablage)
        a.jetzt = jetzt
        a.groesse = "preview"
        a.ohneVision = true
        do { return try await neue(a, anzahl: anzahl) } catch is CancellationError { throw CancellationError() } catch {
            guard art == .rueckblick else { throw error }
            a.einstellungen.motivwahl = .zufall
            return try await neue(a, anzahl: anzahl)
        }
    }
}

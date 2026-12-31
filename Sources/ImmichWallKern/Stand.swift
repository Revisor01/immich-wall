import Foundation

/// Gemerktes Bild samt seiner Herkunft.
public struct Gemerkt: Codable, Equatable, Sendable {
    public var bild: Bild
    /// Nur dann nimmt die App den Favoriten beim Entmerken wieder zurück.
    public var favoritGesetzt = false
    public init(bild: Bild) { self.bild = bild }
}

/// Was die App sich über einen Neustart hinweg merkt.
public struct Stand: Codable, Equatable, Sendable {
    public var verlauf: [Bild] = []
    public var stelle = 0
    public var gesperrt: Set<String> = []
    public var gezeigt: [String] = []
    public var letzterWechsel: Date?
    public var pause = false
    /// Dateiname im Merkordner zu Original; optional, damit ältere Stände lesbar bleiben.
    public var gemerkt: [String: Gemerkt]?

    public init() {}

    /// Ein unlesbarer Eintrag darf nicht Verlauf und Sperrliste mitreißen.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func lies<T: Decodable>(_ k: CodingKeys, _ ziel: inout T) { if let v = try? c.decode(T.self, forKey: k) { ziel = v } }
        var bilder: [Nachsichtig<Bild>] = [], merken: [String: Nachsichtig<Gemerkt>] = [:]
        lies(.verlauf, &bilder); lies(.gemerkt, &merken)
        verlauf = bilder.compactMap(\.wert)
        if c.contains(.gemerkt) { gemerkt = merken.compactMapValues(\.wert) }
        lies(.stelle, &stelle); lies(.gesperrt, &gesperrt); lies(.gezeigt, &gezeigt); lies(.pause, &pause)
        letzterWechsel = try? c.decode(Date.self, forKey: .letzterWechsel)
    }

    /// Name im Merkordner, unter dem dieses Bild liegt oder in einer alten Fassung abgelegt wurde; nil, wenn ihn ein anderes Bild trägt.
    public func merkname(_ b: Bild) -> String? {
        let name = b.datei.lastPathComponent
        if b.herkunft == .gemerkt { return name }
        if let n = gemerkt?.first(where: { $0.value.bild.id == b.id })?.key { return n }
        return gemerkt?[name] == nil ? name : nil
    }

    /// „IMG_1.jpg“, bei belegtem Namen „IMG_1 2.jpg“ und so fort.
    public static func freierName(_ name: String, belegt: (String) -> Bool) -> String {
        guard belegt(name) else { return name }
        let u = URL(fileURLWithPath: name), vorn = u.deletingPathExtension().lastPathComponent, hinten = u.pathExtension.isEmpty ? "" : ".\(u.pathExtension)"
        var n = 2
        while belegt("\(vorn) \(n)\(hinten)") { n += 1 }
        return "\(vorn) \(n)\(hinten)"
    }

    private struct Nachsichtig<T: Decodable>: Decodable {
        let wert: T?
        init(from decoder: Decoder) throws { wert = try? T(from: decoder) }
    }
}

/// Beständige Prüfzahl für Dateinamen und Zufall; `hashValue` wechselt mit jedem Start.
public func pruefzahl(_ s: String) -> UInt64 {
    var h = s.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }
    // Ohne Durchmischen hinge der Rest bei kleinen Teilern fast nur an der Dateiendung.
    h = (h ^ (h >> 33)) &* 0xFF51_AFD7_ED55_8CCD
    h = (h ^ (h >> 33)) &* 0xC4CE_B9FE_1A85_EC53
    return h ^ (h >> 33)
}

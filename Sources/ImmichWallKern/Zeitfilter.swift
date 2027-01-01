import Foundation

public enum Jahreszeit: String, Codable, CaseIterable, Sendable {
    case alle, fruehling, sommer, herbst, winter
    public var name: String {
        switch self {
        case .alle: String(localized: "Ganzes Jahr")
        case .fruehling: String(localized: "Frühling")
        case .sommer: String(localized: "Sommer")
        case .herbst: String(localized: "Herbst")
        case .winter: String(localized: "Winter")
        }
    }

    /// Nach dem Aufnahmetag in Ortszeit, „2024-07-14T…“; ohne Datum passt ein Foto nur zum ganzen Jahr.
    public func passt(_ aufnahme: String?) -> Bool {
        if self == .alle { return true }
        guard let aufnahme, let m = Int(aufnahme.dropFirst(5).prefix(2)) else { return false }
        switch self {
        case .alle: return true
        case .fruehling: return (3...5).contains(m)
        case .sommer: return (6...8).contains(m)
        case .herbst: return (9...11).contains(m)
        case .winter: return m == 12 || m == 1 || m == 2
        }
    }
}

/// Aufnahmezeit als Grenzen für die Suche in Immich.
public struct Fenster: Equatable, Sendable {
    public var ab: Date?
    public var bis: Date?

    /// Ganze Jahre, in beliebiger Reihenfolge angegeben; nil heißt offen.
    public static func jahre(_ a: Int?, _ b: Int?, kalender: Calendar = .current) -> Fenster {
        var von = a, bis = b
        if let x = a, let y = b, x > y { von = y; bis = x }
        func anfang(_ j: Int) -> Date? { kalender.date(from: DateComponents(year: j, month: 1, day: 1)) }
        return Fenster(ab: von.flatMap(anfang), bis: bis.flatMap { anfang($0 + 1) })
    }

    /// Derselbe Kalendertag in einem anderen Jahr, auf Wunsch mit einigen Tagen drumherum; nil am 29. Februar ohne Schaltjahr.
    public static func jahrestag(_ heute: Date, jahr: Int, umkreis: Int = 0, kalender: Calendar = .current) -> Fenster? {
        let t = kalender.dateComponents([.month, .day], from: heute)
        guard let tag = kalender.date(from: DateComponents(year: jahr, month: t.month, day: t.day)), kalender.component(.day, from: tag) == t.day,
              let ab = kalender.date(byAdding: .day, value: -umkreis, to: tag), let bis = kalender.date(byAdding: .day, value: umkreis + 1, to: tag) else { return nil }
        return Fenster(ab: ab, bis: bis)
    }

    var frage: [String: Any] {
        let f = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        var d: [String: Any] = [:]
        if let ab { d["takenAfter"] = ab.formatted(f) }
        // Immich zählt die Grenze mit; die Ausgabe schneidet auf Millisekunden ab.
        if let bis { d["takenBefore"] = bis.addingTimeInterval(-0.0005).formatted(f) }
        return d
    }
}

/// Morgens hell, abends dunkel; feste Stunden, damit der Wechsel vorhersehbar bleibt.
public enum Tageslicht {
    static let hell = 7, dunkel = 19
    public static func abends(_ d: Date, kalender: Calendar = .current) -> Bool { !(hell..<dunkel).contains(kalender.component(.hour, from: d)) }
    public static func naechsterWechsel(nach d: Date, kalender: Calendar = .current) -> Date? {
        [hell, dunkel].compactMap { kalender.nextDate(after: d, matching: DateComponents(hour: $0, minute: 0), matchingPolicy: .nextTime) }.min()
    }
}

/// Gesicherte Bildauswahl mit Namen, für Fokus und Kurzbefehle.
public struct Profil: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    var werte: Einstellungen

    public init(id: String = UUID().uuidString, name: String, aus e: Einstellungen) {
        self.id = id; self.name = name
        werte = Self.auswahl(aus: e, in: Einstellungen())
    }

    /// Ändert nur, welche Bilder kommen; Takt, Anordnung, Kürzel und Beschriftung bleiben.
    public func angewandt(auf e: Einstellungen) -> Einstellungen { Self.auswahl(aus: werte, in: e) }

    private static func auswahl(aus a: Einstellungen, in b: Einstellungen) -> Einstellungen {
        var n = b
        n.motivwahl = a.motivwahl; n.eigeneWoerter = a.eigeneWoerter; n.zeitMotive = a.zeitMotive; n.feiertage = a.feiertage
        n.unsplash = a.unsplash; n.unsplashNurErsatz = a.unsplashNurErsatz; n.sammlungen = a.sammlungen
        n.immich = a.immich; n.ordnerAn = a.ordnerAn; n.gemerkte = a.gemerkte
        n.alben = a.alben; n.personen = a.personen; n.personenZusammen = a.personenZusammen; n.menschen = a.menschen
        n.nurFavoriten = a.nurFavoriten; n.jahrVon = a.jahrVon; n.jahrBis = a.jahrBis; n.jahreszeit = a.jahreszeit; n.ort = a.ort; n.helligkeit = a.helligkeit
        return n
    }
}

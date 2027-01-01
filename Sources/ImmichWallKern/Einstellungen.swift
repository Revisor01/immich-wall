import Foundation

public enum Motivwahl: String, Codable, CaseIterable, Sendable {
    case kirchenjahr, eigene, beides, sammlungen, personen, alben, rueckblick, zufall
    public var name: String {
        switch self {
        case .kirchenjahr: String(localized: "Kirchenjahr")
        case .eigene: String(localized: "Eigene Schlagwörter")
        case .beides: String(localized: "Beides im Wechsel")
        #if UNSPLASH
        case .sammlungen: String(localized: "Sammlungen bei Unsplash")
        #else
        case .sammlungen: ""
        #endif
        case .personen: String(localized: "Personen")
        case .alben: String(localized: "Alben")
        case .rueckblick: String(localized: "Heute vor … Jahren")
        case .zufall: String(localized: "Zufall aus der ganzen Mediathek")
        }
    }

    public static var waehlbar: [Motivwahl] { allCases.filter { Fassung.mitUnsplash || $0 != .sammlungen } }

    public var istMotiv: Bool { nutztKirchenjahr || self == .eigene }
    public var nutztKirchenjahr: Bool { self == .kirchenjahr || self == .beides }
}

public enum Takt: String, Codable, CaseIterable, Sendable {
    case stunde, dreiStunden, sechsStunden, taeglich, eigener, vonHand
    public var name: String {
        switch self {
        case .stunde: String(localized: "Jede Stunde")
        case .dreiStunden: String(localized: "Alle 3 Stunden")
        case .sechsStunden: String(localized: "Alle 6 Stunden")
        case .taeglich: String(localized: "Jeden Morgen")
        case .eigener: String(localized: "Eigener Abstand")
        case .vonHand: String(localized: "Nur von Hand")
        }
    }

    /// Nächster Wechsel; „Jeden Morgen“ meint 5 Uhr, vor dem Arbeitstag.
    public func naechster(nach letzter: Date, eigener: TimeInterval = 3600, kalender: Calendar = .current) -> Date? {
        switch self {
        case .stunde: letzter.addingTimeInterval(3600)
        case .dreiStunden: letzter.addingTimeInterval(3 * 3600)
        case .sechsStunden: letzter.addingTimeInterval(6 * 3600)
        case .taeglich: kalender.nextDate(after: letzter, matching: DateComponents(hour: 5, minute: 0), matchingPolicy: .nextTime)
        case .eigener: letzter.addingTimeInterval(eigener)
        case .vonHand: nil
        }
    }
}

public enum Einheit: String, Codable, CaseIterable, Sendable {
    case minuten, stunden, tage
    public var name: String {
        switch self {
        case .minuten: String(localized: "Minuten")
        case .stunden: String(localized: "Stunden")
        case .tage: String(localized: "Tage")
        }
    }
    var sekunden: Int {
        switch self {
        case .minuten: 60
        case .stunden: 3600
        case .tage: 86400
        }
    }
}

public enum Countdown {
    /// „3 T“, „2:14 h“, „42 min“; Sekunden erst in der letzten Minute, denn jede Änderung kostet Strom.
    public static func text(bis ziel: Date, jetzt: Date, sprache: String = Sprache.kuerzel) -> String {
        let s = max(0, Int(ziel.timeIntervalSince(jetzt).rounded(.up))), m = (s + 59) / 60
        if s >= 48 * 3600 { return "\(s / 86400) \(sprache == "en" ? "d" : "T")" }
        if m >= 60 { return String(format: "%d:%02d h", m / 60, m % 60) }
        return s >= 60 ? "\(m) min" : String(format: "0:%02d", s)
    }

    /// Sekunden, bis sich der Text frühestens ändert; nil, wenn die Zeit um ist.
    public static func wartezeit(bis ziel: Date, jetzt: Date) -> TimeInterval? {
        let rest = ziel.timeIntervalSince(jetzt)
        guard rest > 0 else { return nil }
        let s = rest.rounded(.up)
        return rest - (s > 60 ? ((s / 60).rounded(.up) - 1) * 60 : s - 1)
    }
}

public enum Helligkeit: String, Codable, CaseIterable, Sendable {
    case alle, dunkel, hell, wieSystem, tageszeit
    public var name: String {
        switch self {
        case .alle: String(localized: "Alle Bilder")
        case .dunkel: String(localized: "Nur dunkle")
        case .hell: String(localized: "Nur helle")
        case .wieSystem: String(localized: "Passend zum Hell-/Dunkelmodus")
        case .tageszeit: String(localized: "Tagsüber hell, abends dunkel")
        }
    }

    /// Mittlere Helligkeit 0 bis 1.
    public func passt(_ wert: Double, systemDunkel: Bool, abends: Bool = false) -> Bool {
        switch self {
        case .alle: true
        case .dunkel: wert < 0.38
        case .hell: wert > 0.5
        case .wieSystem: systemDunkel ? wert < 0.38 : wert > 0.5
        case .tageszeit: abends ? wert < 0.38 : wert > 0.5
        }
    }
}

public enum Bildformat: String, Codable, CaseIterable, Sendable {
    case quer, hoch, beide
    public var name: String {
        switch self {
        case .quer: String(localized: "Querformat")
        case .hoch: String(localized: "Hochformat")
        case .beide: String(localized: "Beides")
        }
    }

    /// Extreme Streifen wie Panoramen passen nie.
    public func passt(_ breite: Int, _ hoehe: Int) -> Bool {
        guard breite > 0, hoehe > 0 else { return false }
        let v = Double(breite) / Double(hoehe)
        switch self {
        case .quer: return (1.25...2.4).contains(v)
        case .hoch: return (1.25...2.4).contains(1 / v)
        case .beide: return (1 / 2.4...2.4).contains(v)
        }
    }
}

/// Ob auf eigenen Fotos Menschen zu sehen sein dürfen, wenn nicht nach Personen gewählt wird.
public enum Menschen: String, Codable, CaseIterable, Sendable {
    case ohne, egal
    public var name: String {
        switch self {
        case .ohne: String(localized: "Ohne Menschen")
        case .egal: String(localized: "Mit und ohne Menschen")
        }
    }
}

/// Verteilung, wenn mehr als ein Bildschirm angeschlossen ist.
public enum Verteilung: String, Codable, CaseIterable, Sendable {
    case gleich, verschieden, gestreckt
    public var name: String {
        switch self {
        case .gleich: String(localized: "Überall das gleiche Bild")
        case .verschieden: String(localized: "Auf jedem ein anderes")
        case .gestreckt: String(localized: "Ein Bild über alle gestreckt")
        }
    }
}

public enum Bewegung: String, Codable, CaseIterable, Sendable {
    case aus, sanft, deutlich
    public var name: String {
        switch self {
        case .aus: String(localized: "Aus")
        case .sanft: String(localized: "Sanft")
        case .deutlich: String(localized: "Deutlich")
        }
    }

    /// Wie weit das Bild höchstens heranfährt.
    public var zoom: Double {
        switch self {
        case .aus: 0
        case .sanft: 0.08
        case .deutlich: 0.2
        }
    }
}

/// Beschriftung auf dem Schreibtisch.
public struct Beschriftung: Codable, Equatable, Sendable {
    public enum Stil: String, Codable, CaseIterable, Sendable {
        case plakat, magazin, handschrift, schreibmaschine, fein, eigen
        public var name: String {
            switch self {
            case .plakat: String(localized: "Plakat")
            case .magazin: String(localized: "Magazin")
            case .handschrift: String(localized: "Handschrift")
            case .schreibmaschine: String(localized: "Schreibmaschine")
            case .fein: String(localized: "Fein")
            case .eigen: String(localized: "Eigenes Styling")
            }
        }
    }

    public enum Ecke: String, Codable, CaseIterable, Sendable {
        case untenLinks, untenRechts, obenLinks, obenRechts
        public var name: String {
            switch self {
            case .untenLinks: String(localized: "Unten links")
            case .untenRechts: String(localized: "Unten rechts")
            case .obenLinks: String(localized: "Oben links")
            case .obenRechts: String(localized: "Oben rechts")
            }
        }
        public var rechts: Bool { self == .untenRechts || self == .obenRechts }
        public var oben: Bool { self == .obenLinks || self == .obenRechts }
    }

    public var an = true
    public var stil: Stil = .plakat
    public var ecke: Ecke = .untenLinks
    /// 0.6 bis 1.6, 1 ist normal.
    public var groesse = 1.0
    public var album = true
    public var datum = true
    public var ort = true
    /// Name und Motiv bei Bildern von Unsplash.
    public var unsplash = false
    public var eigenes = Styling.vorlage(.plakat)

    public init() {}

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func l<T: Decodable>(_ k: CodingKeys, _ z: inout T) { if let v = try? c.decode(T.self, forKey: k) { z = v } }
        l(.an, &an); l(.stil, &stil); l(.ecke, &ecke); l(.groesse, &groesse); l(.album, &album); l(.datum, &datum)
        l(.ort, &ort); l(.unsplash, &unsplash); l(.eigenes, &eigenes)
    }

    public var styling: Styling { stil == .eigen ? eigenes : .vorlage(stil) }

    /// Die Angaben, die nach dieser Auswahl übrig bleiben; nil heißt: nichts zeigen.
    public func auswahl(_ b: Bild?) -> Angaben? {
        guard an, let b else { return nil }
        var a: Angaben
        switch b.ursprung ?? b.herkunft {
        case .unsplash:
            guard unsplash, Fassung.mitUnsplash else { return nil }
            a = Angaben(album: b.motiv ?? b.titel, tag: nil, ort: b.motiv == nil ? nil : String(localized: "Foto: \(b.titel)"))
        default:
            guard let vorhanden = b.angaben else { return nil }
            a = Angaben(album: album ? vorhanden.album : nil, tag: datum ? vorhanden.tag : nil, ort: ort ? vorhanden.ort : nil)
        }
        return a.album == nil && a.tag == nil && a.ort == nil ? nil : a
    }
}

public struct Kuerzel: Codable, Equatable, Sendable {
    public var taste: UInt32
    public var zusatz: UInt32
    public var anzeige: String
    public init(taste: UInt32, zusatz: UInt32, anzeige: String) {
        self.taste = taste; self.zusatz = zusatz; self.anzeige = anzeige
    }

    /// Tastennummern und Zusatztasten nach Carbon; N, M und P liegen auf QWERTZ und QWERTY gleich.
    public static let standard: [String: Kuerzel] = [
        "weiter": Kuerzel(taste: 45, zusatz: 0x0900, anzeige: "⌥⌘N"),
        "zurueck": Kuerzel(taste: 45, zusatz: 0x1900, anzeige: "⌃⌥⌘N"),
        "merken": Kuerzel(taste: 46, zusatz: 0x1900, anzeige: "⌃⌥⌘M"),
        "pause": Kuerzel(taste: 35, zusatz: 0x1900, anzeige: "⌃⌥⌘P"),
    ]
}

/// Gemerkte Sammlung bei Unsplash; abgeschaltet bleibt sie in der Liste.
public struct Sammlung: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var anzahl: Int?
    public var von: String?
    public var an = true
    public init(id: String, name: String, anzahl: Int? = nil, von: String? = nil) { self.id = id; self.name = name; self.anzahl = anzahl; self.von = von }

    /// Kennung aus einer Eingabe wie „1234“ oder unsplash.com/collections/1234/name; nil, wenn es keine ist.
    public static func kennung(_ text: String) -> String? {
        let teile = text.trimmingCharacters(in: .whitespaces).split(separator: "/").map(String.init)
        if let i = teile.firstIndex(of: "collections"), i + 1 < teile.count { return teile[i + 1].split(separator: "?").first.map(String.init) }
        return teile.count == 1 && teile[0].count >= 4 && teile[0].allSatisfy(\.isNumber) ? teile[0] : nil
    }
}

/// Gewähltes Album oder gewählte Person.
public struct AlbumWahl: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public init(id: String, name: String) { self.id = id; self.name = name }
}

public struct Einstellungen: Codable, Equatable, Sendable {
    public var motivwahl: Motivwahl = .kirchenjahr
    public var eigeneWoerter: [String] = ["Nordsee", "Nebel", "Leuchtturm an der Küste"].map(Sprache.wort)
    public var zeitMotive: [String: [String]] = [:]
    public var feiertage = true

    public var unsplash = true
    public var unsplashNurErsatz = true
    public var sammlungen: [Sammlung] = []
    public var immich = true
    public var alben: [AlbumWahl] = []
    public var menschen: Menschen = .ohne
    public var personen: [AlbumWahl] = []
    /// Alle Gewählten auf einem Foto statt mindestens einer.
    public var personenZusammen = false
    /// Nur was in Immich ein Herz hat.
    public var nurFavoriten = false
    public var jahrVon: Int?
    public var jahrBis: Int?
    public var jahreszeit: Jahreszeit = .alle
    /// Nur Fotos aus diesem Ort, so wie Immich ihn nennt.
    public var ort: String?
    public var profile: [Profil] = []
    public var format: Bildformat = .quer
    public var gemerkte = false
    public var ordnerAn = false
    public var ordner = ""
    /// Erlaubnis für den Ordner über Neustarts hinweg; ohne sie sperrt macOS ihn für Programme aus dem App Store.
    public var ordnerZugriff: Data?

    public var takt: Takt = .dreiStunden
    public var abstand = 30
    public var abstandEinheit: Einheit = .minuten
    /// Zeit bis zum nächsten Bild neben dem Symbol in der Menüleiste.
    public var countdown = false
    /// Bilder je Bildschirm; ab zwei entsteht ein Raster.
    public var raster = 1
    public var rasterFugen = true
    public var helligkeit: Helligkeit = .alle
    public var mindestbreite = 3840
    public var alleSchreibtische = true
    public var verteilung: Verteilung = .gleich
    public var bewegung: Bewegung = .aus
    public var bewegungImAkku = false
    public var uebergang: Uebergang = .ueberblenden
    public var beschriftung = Beschriftung()
    public var kuerzel = Kuerzel.standard
    /// Fehlt in älteren Ständen; danach heißt leer, dass jemand die Kürzel entfernt hat.
    var kuerzelVorbelegt = true

    public init() {}

    /// Erster Start: mit Immich quer durch die Mediathek, sonst nach Schlagwörtern bei Unsplash.
    public static func neu(immich: Bool) -> Einstellungen {
        var e = Einstellungen()
        e.motivwahl = immich || !Fassung.mitUnsplash ? .zufall : .eigene
        e.menschen = .egal
        return e
    }

    /// Fehlende Felder behalten ihren Standard, damit neue Fassungen alte Einstellungen lesen.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func lies<T: Decodable>(_ k: CodingKeys, _ ziel: inout T) { if let v = try? c.decode(T.self, forKey: k) { ziel = v } }
        lies(.motivwahl, &motivwahl); lies(.eigeneWoerter, &eigeneWoerter); lies(.zeitMotive, &zeitMotive); lies(.feiertage, &feiertage)
        lies(.unsplash, &unsplash); lies(.unsplashNurErsatz, &unsplashNurErsatz); lies(.immich, &immich); lies(.alben, &alben)
        lies(.gemerkte, &gemerkte)
        lies(.ordnerAn, &ordnerAn); lies(.ordner, &ordner); lies(.ordnerZugriff, &ordnerZugriff); lies(.takt, &takt); lies(.helligkeit, &helligkeit)
        lies(.mindestbreite, &mindestbreite); lies(.alleSchreibtische, &alleSchreibtische); lies(.beschriftung, &beschriftung)
        lies(.verteilung, &verteilung); lies(.bewegung, &bewegung); lies(.bewegungImAkku, &bewegungImAkku); lies(.uebergang, &uebergang)
        lies(.abstand, &abstand); lies(.abstandEinheit, &abstandEinheit); lies(.countdown, &countdown)
        lies(.raster, &raster); lies(.rasterFugen, &rasterFugen); lies(.sammlungen, &sammlungen)
        // Sammlungen standen zuerst als Text in einem Feld.
        if let text = try? c.decode(String.self, forKey: .sammlungen) { sammlungen = Self.woerter(aus: text).map { let k = Sammlung.kennung($0) ?? $0; return Sammlung(id: k, name: k) } }
        lies(.nurFavoriten, &nurFavoriten); lies(.jahreszeit, &jahreszeit); lies(.profile, &profile)
        jahrVon = try? c.decode(Int.self, forKey: .jahrVon); jahrBis = try? c.decode(Int.self, forKey: .jahrBis)
        ort = try? c.decode(String.self, forKey: .ort)
        lies(.personen, &personen); lies(.personenZusammen, &personenZusammen); lies(.format, &format)
        var gespeichert: [String: Kuerzel] = [:]
        lies(.kuerzel, &gespeichert)
        if !gespeichert.isEmpty || c.contains(.kuerzelVorbelegt) { kuerzel = gespeichert }
        // Vor der Personenauswahl gab es nur den Schalter „ohne Menschen“.
        let alt = try? decoder.container(keyedBy: Frueher.self)
        if let frueher = try? alt?.decode(Bool.self, forKey: .ohneMenschen) { menschen = frueher ? .ohne : .egal }
        lies(.menschen, &menschen)
        // Vor der Auswahl gab es nur „Weich überblenden“ an oder aus.
        if !c.contains(.uebergang), (try? alt?.decode(Bool.self, forKey: .ueberblenden)) == false { uebergang = .ohne }
        // Alben und Personen waren zuerst Filter neben dem Motiv.
        if (try? alt?.decode(Bool.self, forKey: .albumNachMotiv)) == false, !alben.isEmpty { motivwahl = .alben }
        if (try? c.decode(String.self, forKey: .menschen)) == "bestimmte", !personen.isEmpty { motivwahl = .personen }
        if !Motivwahl.waehlbar.contains(motivwahl) { motivwahl = .zufall }
    }

    private enum Frueher: String, CodingKey { case ohneMenschen, albumNachMotiv, ueberblenden }

    /// Mindestens eine Minute, auch wenn das Feld leer oder null ist.
    public var eigenerAbstand: TimeInterval { TimeInterval(min(max(1, abstand), 999) * abstandEinheit.sekunden) }

    public func naechster(nach letzter: Date) -> Date? {
        guard let n = takt.naechster(nach: letzter, eigener: eigenerAbstand) else { return nil }
        // Sonst hinge abends noch stundenlang das helle Bild.
        return helligkeit == .tageszeit ? min(n, Tageslicht.naechsterWechsel(nach: letzter) ?? n) : n
    }

    public var bilderJeSchirm: Int { min(max(1, raster), Raster.hoechstens) }

    public var nachPersonen: Bool { motivwahl == .personen }

    /// Jeder Name einmal, in der Reihenfolge der Auswahl.
    public var personenNamen: [String] { personen.reduce(into: []) { if !$0.contains($1.name) { $0.append($1.name) } } }

    public func motive(fuer zeit: Zeit) -> [String] {
        let eigene = zeitMotive[zeit.rawValue] ?? []
        return eigene.isEmpty ? zeit.motive : eigene
    }

    /// Motive, aus denen heute gewählt wird.
    public func motive(heute: Heute) -> [String] {
        let kirche = feiertage && !heute.festmotive.isEmpty ? heute.festmotive : motive(fuer: heute.zeit)
        switch motivwahl {
        case .kirchenjahr: return kirche
        case .eigene: return eigeneWoerter.isEmpty ? kirche : eigeneWoerter
        case .beides: return kirche + eigeneWoerter
        case .sammlungen, .personen, .alben, .rueckblick, .zufall: return []
        }
    }

    public static func woerter(aus text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

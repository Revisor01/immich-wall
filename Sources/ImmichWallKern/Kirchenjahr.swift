import Foundation

/// Zeiten des Kirchenjahres, evangelisch nach der Perikopenordnung 2018.
public enum Zeit: String, Codable, CaseIterable, Sendable {
    case advent, weihnachten, epiphanias, vorpassion, passion, ostern, pfingsten, trinitatis, ende

    public var name: String {
        switch self {
        case .advent: Sprache.wort("Adventszeit")
        case .weihnachten: Sprache.wort("Weihnachtszeit")
        case .epiphanias: Sprache.wort("Epiphaniaszeit")
        case .vorpassion: Sprache.wort("Vorpassionszeit")
        case .passion: Sprache.wort("Passionszeit")
        case .ostern: Sprache.wort("Osterzeit")
        case .pfingsten: Sprache.wort("Pfingstzeit")
        case .trinitatis: Sprache.wort("Trinitatiszeit")
        case .ende: Sprache.wort("Ende des Kirchenjahres")
        }
    }

    public var farbe: Farbe {
        switch self {
        case .advent, .passion: .violett
        case .weihnachten, .epiphanias, .ostern: .weiss
        case .pfingsten: .rot
        case .vorpassion, .trinitatis, .ende: .gruen
        }
    }

    public var motive: [String] {
        switch self {
        case .advent: ["Kerzen im Dunkeln", "Winterwald", "Dämmerung"].map(Sprache.wort)
        case .weihnachten: ["Sternenhimmel", "Verschneite Kirche", "Winterwald"].map(Sprache.wort)
        case .epiphanias: ["Sternenhimmel", "Morgenlicht im Nebel", "Winterlandschaft"].map(Sprache.wort)
        case .vorpassion: ["Winterlandschaft", "Schneeglöckchen", "Morgenlicht im Nebel"].map(Sprache.wort)
        case .passion: ["Kahler Baum im Nebel", "Wüste", "Steinkreuz"].map(Sprache.wort)
        case .ostern: ["Frühlingsblüte", "Sonnenaufgang am Meer", "Morgenlicht im Nebel"].map(Sprache.wort)
        case .pfingsten: ["Feuer", "Wind im Gras", "Vogelflug"].map(Sprache.wort)
        case .trinitatis: ["Kornfeld", "Sommerwiese", "Leuchtturm an der Küste"].map(Sprache.wort)
        case .ende: ["Herbstwald", "Kahler Baum im Nebel", "Dämmerung"].map(Sprache.wort)
        }
    }
}

public enum Farbe: String, Sendable { case violett, weiss, gruen, rot, schwarz }

/// Was heute gilt: ein Feiertag oder die laufende Zeit.
public struct Heute: Equatable, Sendable {
    public let titel: String
    public let zeit: Zeit
    public let farbe: Farbe
    /// Nur an Feiertagen mit eigenen Motiven gefüllt.
    public let festmotive: [String]
}

public enum Kirchenjahr {
    static let kalender: Calendar = {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = .current
        return k
    }()

    static func datum(_ jahr: Int, _ monat: Int, _ tag: Int) -> Date {
        kalender.date(from: DateComponents(year: jahr, month: monat, day: tag))!
    }

    static func plus(_ d: Date, _ tage: Int) -> Date { kalender.date(byAdding: .day, value: tage, to: d)! }

    /// 0 = Sonntag.
    static func wochentag(_ d: Date) -> Int { kalender.component(.weekday, from: d) - 1 }

    public static func ersterAdvent(_ jahr: Int) -> Date {
        let heiligabend = datum(jahr, 12, 24)
        return plus(heiligabend, -wochentag(heiligabend) - 21)
    }

    /// Gaußsche Osterformel, gregorianisch.
    public static func ostersonntag(_ jahr: Int) -> Date {
        let a = jahr % 19, b = jahr / 100, c = jahr % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return datum(jahr, n / 31, n % 31 + 1)
    }

    /// Sonntag am oder vor dem 2. Februar, spätestens eine Woche vor Estomihi.
    static func letzterNachEpiphanias(_ jahr: Int) -> Date {
        let lichtmess = datum(jahr, 2, 2)
        let vor = plus(lichtmess, -wochentag(lichtmess))
        let estomihi = plus(ostersonntag(jahr), -49)
        return vor < estomihi ? vor : plus(estomihi, -7)
    }

    static func erntedank(_ jahr: Int) -> Date {
        let o = datum(jahr, 10, 1)
        return plus(o, (7 - wochentag(o)) % 7)
    }

    public static func zeit(_ wann: Date) -> Zeit {
        let tag = kalender.startOfDay(for: wann)
        let jahr = kalender.component(.year, from: tag)
        let advent = ersterAdvent(jahr), ostern = ostersonntag(jahr)
        if tag >= advent { return tag < datum(jahr, 12, 24) ? .advent : .weihnachten }
        if tag <= datum(jahr, 1, 6) { return .weihnachten }
        if tag <= plus(letzterNachEpiphanias(jahr), 6) { return .epiphanias }
        if tag < plus(ostern, -46) { return .vorpassion }
        if tag < ostern { return .passion }
        if tag < plus(ostern, 49) { return .ostern }
        if tag < plus(ostern, 56) { return .pfingsten }
        if tag < plus(advent, -21) { return .trinitatis }
        return .ende
    }

    public static func heute(_ wann: Date = Date()) -> Heute {
        let tag = kalender.startOfDay(for: wann)
        let jahr = kalender.component(.year, from: tag)
        let z = zeit(tag)
        let ostern = ostersonntag(jahr), advent = ersterAdvent(jahr)
        let feste: [(Date, String, Farbe, [String])] = [
            (datum(jahr, 1, 1), "Neujahr", .weiss, ["Feuerwerk", "Morgenlicht im Nebel"]),
            (datum(jahr, 1, 6), "Epiphanias", .weiss, ["Sternenhimmel", "Wüste"]),
            (plus(ostern, -46), "Aschermittwoch", .violett, ["Wüste", "Kahler Baum im Nebel"]),
            (plus(ostern, -7), "Palmsonntag", .violett, ["Olivenbaum", "Palmen"]),
            (plus(ostern, -3), "Gründonnerstag", .weiss, ["Brot", "Weintrauben"]),
            (plus(ostern, -2), "Karfreitag", .schwarz, ["Steinkreuz", "Dunkle Wolken"]),
            (plus(ostern, -1), "Karsamstag", .schwarz, ["Kahler Baum im Nebel", "Dunkle Wolken"]),
            (ostern, "Ostersonntag", .weiss, ["Sonnenaufgang am Meer"]),
            (plus(ostern, 1), "Ostermontag", .weiss, ["Sonnenaufgang am Meer", "Frühlingsblüte"]),
            (plus(ostern, 39), "Christi Himmelfahrt", .weiss, ["Wolkenhimmel"]),
            (plus(ostern, 49), "Pfingstsonntag", .rot, ["Feuer", "Vogelflug"]),
            (plus(ostern, 50), "Pfingstmontag", .rot, ["Vogelflug", "Wind im Gras"]),
            (plus(ostern, 56), "Trinitatis", .weiss, []),
            (erntedank(jahr), "Erntedank", .gruen, ["Kornfeld", "Äpfel"]),
            (datum(jahr, 10, 31), "Reformationstag", .rot, ["Alte Kirchentür", "Kerzen im Dunkeln"]),
            (plus(advent, -14), "Volkstrauertag", .gruen, ["Kerzen im Dunkeln"]),
            (plus(advent, -11), "Buß- und Bettag", .violett, ["Kahler Baum im Nebel"]),
            (plus(advent, -7), "Ewigkeitssonntag", .weiss, ["Kerzen im Dunkeln", "Dämmerung"]),
            (advent, "1. Advent", .violett, []),
            (plus(advent, 7), "2. Advent", .violett, []),
            (plus(advent, 14), "3. Advent", .violett, []),
            (plus(advent, 21), "4. Advent", .violett, []),
            (datum(jahr, 12, 25), "1. Weihnachtstag", .weiss, []),
            (datum(jahr, 12, 26), "2. Weihnachtstag", .weiss, []),
            (datum(jahr, 12, 31), "Altjahrsabend", .weiss, ["Feuerwerk", "Sternenhimmel"]),
        ]
        // Heiligabend verdrängt den 4. Advent.
        if tag == datum(jahr, 12, 24) { return Heute(titel: Sprache.wort("Heiligabend"), zeit: z, farbe: .weiss, festmotive: ["Kerzen im Dunkeln", "Sternenhimmel"].map(Sprache.wort)) }
        if let f = feste.first(where: { $0.0 == tag }) { return Heute(titel: Sprache.wort(f.1), zeit: z, farbe: f.2, festmotive: f.3.map(Sprache.wort)) }
        return Heute(titel: z.name, zeit: z, farbe: z.farbe, festmotive: [])
    }

    /// Unsplash findet auf Englisch deutlich mehr; eigene Wörter gehen unverändert hinaus.
    static let englisch: [String: String] = [
        "Kerzen im Dunkeln": "candles dark", "Winterwald": "winter forest snow", "Dämmerung": "dusk landscape",
        "Sternenhimmel": "starry sky", "Verschneite Kirche": "snow church", "Morgenlicht im Nebel": "misty sunrise",
        "Winterlandschaft": "winter landscape", "Schneeglöckchen": "snowdrops flower", "Kahler Baum im Nebel": "bare tree fog",
        "Wüste": "desert landscape", "Steinkreuz": "stone cross landscape", "Frühlingsblüte": "spring blossom",
        "Sonnenaufgang am Meer": "sunrise sea", "Feuer": "campfire flames dark", "Wind im Gras": "grass wind field",
        "Vogelflug": "birds flying sky", "Kornfeld": "wheat field", "Sommerwiese": "green meadow summer",
        "Leuchtturm an der Küste": "lighthouse coast", "Herbstwald": "autumn forest", "Feuerwerk": "fireworks night",
        "Olivenbaum": "olive tree", "Palmen": "palm leaves", "Brot": "bread rustic", "Weintrauben": "grapes vine",
        "Dunkle Wolken": "dark storm clouds", "Wolkenhimmel": "sky clouds", "Äpfel": "apples harvest",
        "Alte Kirchentür": "old church door",
    ]

    public static func suchwort(_ motiv: String) -> String { englisch[motiv] ?? motiv }
}

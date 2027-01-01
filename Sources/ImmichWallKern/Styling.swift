import Foundation

/// Vollständige Gestaltung der Beschriftung. Größen in Tausendstel der Bildschirmhöhe.
public struct Styling: Codable, Equatable, Sendable {
    static let englisch = ["datum": "date", "tag": "day", "monat": "month", "jahr": "year", "ort": "place"]
    /// Platzhalter in der Sprache der App, etwa {ort} oder {place}.
    public static func platzhalter(_ name: String) -> String { "{\(Sprache.kuerzel == "en" ? englisch[name] ?? name : name)}" }

    public var grosserTag = false
    public var tagGroesse = 190.0

    /// Platzhalter: {album} {datum} {tag} {monat} {jahr} {ort}
    public var oben = ""
    public var titel = "{album}"
    public var unten = "\(platzhalter("datum"))  ·  \(platzhalter("ort"))"

    public var titelSchrift = "AvenirNextCondensed-Heavy"
    public var titelGroesse = 62.0
    public var titelSperrung = 0.0
    public var titelVersalien = false
    public var textSchrift = "AvenirNextCondensed-DemiBold"
    public var textGroesse = 25.0
    public var textSperrung = 0.0
    public var textVersalien = false
    public var abstand = 10.0
    public var linie = false

    public var farbeAutomatisch = true
    public var farbe = "#FFFBF2"
    public var schatten = 0.45
    public var deckkraft = 1.0
    public var drehung = 0.0
    public var rand = 44.0

    public var kasten = false
    public var kastenFarbe = "#1B1D2A"
    public var kastenDeckkraft = 0.6
    public var kastenRundung = 14.0

    public init() {}

    /// Fehlende Felder behalten ihren Standard.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func l<T: Decodable>(_ k: CodingKeys, _ z: inout T) { if let v = try? c.decode(T.self, forKey: k) { z = v } }
        l(.grosserTag, &grosserTag); l(.tagGroesse, &tagGroesse); l(.oben, &oben); l(.titel, &titel); l(.unten, &unten)
        l(.titelSchrift, &titelSchrift); l(.titelGroesse, &titelGroesse); l(.titelSperrung, &titelSperrung); l(.titelVersalien, &titelVersalien)
        l(.textSchrift, &textSchrift); l(.textGroesse, &textGroesse); l(.textSperrung, &textSperrung); l(.textVersalien, &textVersalien)
        l(.abstand, &abstand); l(.linie, &linie); l(.farbeAutomatisch, &farbeAutomatisch); l(.farbe, &farbe); l(.schatten, &schatten)
        l(.deckkraft, &deckkraft); l(.drehung, &drehung); l(.rand, &rand)
        l(.kasten, &kasten); l(.kastenFarbe, &kastenFarbe); l(.kastenDeckkraft, &kastenDeckkraft); l(.kastenRundung, &kastenRundung)
    }

    public static func vorlage(_ stil: Beschriftung.Stil) -> Styling {
        var s = Styling()
        switch stil {
        case .plakat, .eigen:
            s.grosserTag = true
            s.oben = "\(platzhalter("monat")) \(platzhalter("jahr"))"; s.unten = platzhalter("ort")
            s.titelVersalien = true; s.textVersalien = true
            s.titelSperrung = -0.4; s.textSperrung = 2.4; s.abstand = 2
        case .magazin:
            s.titelSchrift = "BodoniSvtyTwoITCTT-BookIta"; s.titelGroesse = 104; s.titelSperrung = -2
            s.textSchrift = "AvenirNext-DemiBold"; s.textGroesse = 16; s.textSperrung = 3.2; s.textVersalien = true
        case .handschrift:
            s.titelSchrift = "SignPainter-HouseScript"; s.titelGroesse = 122
            s.textSchrift = "SignPainter-HouseScript"; s.textGroesse = 42; s.abstand = 0
        case .schreibmaschine:
            s.titelSchrift = "AmericanTypewriter-Semibold"; s.titelSperrung = -1
            s.textSchrift = "AmericanTypewriter"; s.textGroesse = 24; s.abstand = 12; s.linie = true
        case .fein:
            s.titelSchrift = "Avenir-Light"; s.titelGroesse = 50; s.titelSperrung = 9; s.titelVersalien = true
            s.textSchrift = "Avenir-Medium"; s.textGroesse = 20; s.textSperrung = 1.6
        }
        #if os(tvOS)
        s.ersatzschriften()
        #endif
        return s
    }

    /// Apple TV bringt nicht alle Schriften des Mac mit; die nächsten Verwandten.
    mutating func ersatzschriften() {
        let ersatz = ["AvenirNextCondensed-Heavy": "HelveticaNeue-CondensedBlack", "AvenirNextCondensed-DemiBold": "HelveticaNeue-CondensedBold", "BodoniSvtyTwoITCTT-BookIta": "Baskerville-Italic", "SignPainter-HouseScript": "SavoyeLetPlain"]
        // Savoye läuft viel kleiner als SignPainter.
        if titelSchrift == "SignPainter-HouseScript" { titelGroesse *= 1.25; textGroesse *= 1.4 }
        titelSchrift = ersatz[titelSchrift] ?? titelSchrift
        textSchrift = ersatz[textSchrift] ?? textSchrift
    }

    public struct Zeilen: Equatable, Sendable {
        public var zahl: String?
        public var oben: String?
        public var titel: String
        public var unten: String?
    }

    /// Setzt die Angaben ein. Fehlt der Titel, rückt das erste Stück einer anderen Zeile nach.
    public func zeilen(_ a: Angaben) -> Zeilen {
        let d = (a.tag ?? "").split(separator: " ").map(String.init)
        let datum = d.count == 3
        let zahl = datum ? d[0].replacingOccurrences(of: ".", with: "") : ""
        var werte = ["{album}": a.album ?? "", "{datum}": a.tag ?? "", "{tag}": zahl, "{monat}": datum ? d[1] : "", "{jahr}": datum ? d[2] : "", "{ort}": a.ort ?? ""]
        // Beide Sprachen gelten immer, damit ein Styling den Wechsel der Sprache übersteht.
        for (de, en) in Self.englisch { werte["{\(en)}"] = werte["{\(de)}"] }
        func stuecke(_ muster: String) -> [String] {
            muster.components(separatedBy: "·").compactMap { teil in
                let gefragt = werte.keys.filter { teil.contains($0) }
                // Ein Stück, dessen Platzhalter alle leer sind, fällt samt Trennpunkt weg.
                if !gefragt.isEmpty, gefragt.allSatisfy({ werte[$0]!.isEmpty }) { return nil }
                let text = gefragt.reduce(teil) { $0.replacingOccurrences(of: $1, with: werte[$1]!) }.trimmingCharacters(in: .whitespaces)
                return text.isEmpty ? nil : text
            }
        }
        var o = stuecke(oben), t = stuecke(titel), u = stuecke(unten)
        if t.isEmpty { if !u.isEmpty { t = [u.removeFirst()] } else if !o.isEmpty { t = [o.removeFirst()] } }
        func text(_ s: [String]) -> String? { s.isEmpty ? nil : s.joined(separator: "  ·  ") }
        return Zeilen(zahl: grosserTag && datum ? zahl : nil, oben: text(o), titel: text(t) ?? "", unten: text(u))
    }

    /// „#RRGGBB“ als Anteile von 0 bis 1.
    public static func rgb(_ hex: String) -> (Double, Double, Double)? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return (Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255)
    }
}

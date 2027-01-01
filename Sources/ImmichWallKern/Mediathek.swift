import Foundation

/// Foto oder Video in einer Übersicht.
public struct Foto: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var istVideo = false
    public var favorit = false
    /// Breite durch Höhe.
    public var verhaeltnis = 1.5
    /// In Sekunden.
    public var dauer: Double?
    /// Aufnahmezeit in Ortszeit, „2024-07-14T…“.
    public var zeit: String?
    public var ort: String?

    public init(id: String) { self.id = id }

    /// „0:09“, „1:02:03“.
    public static func dauertext(_ s: Double) -> String {
        let n = Int(s.rounded())
        return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60)
    }
}

/// Ein Monat der Zeitachse; die Anzahl steht fest, bevor die Fotos geladen sind.
public struct Monat: Equatable, Identifiable, Sendable {
    public let id: String
    public var anzahl: Int
    public init(id: String, anzahl: Int) { self.id = id; self.anzahl = anzahl }
    public var jahr: Int { Int(id.prefix(4)) ?? 0 }
    public var nummer: Int { Int(id.dropFirst(5).prefix(2)) ?? 0 }
    /// „Juli 2024“.
    public var name: String { Quellen.monat(id) ?? id }
    public var kurz: String { String(name.split(separator: " ").first ?? "") }
}

public struct Ort: Equatable, Identifiable, Sendable {
    public let name: String
    public let land: String?
    /// Ein Foto von dort.
    public let bild: String
    public var id: String { "\(land ?? "")/\(name)" }

    private static let kuerzel: [String: String] = {
        let en = Locale(identifier: "en")
        return Dictionary(Locale.Region.isoRegions.compactMap { r in en.localizedString(forRegionCode: r.identifier).map { ($0, r.identifier) } }) { a, _ in a }
    }()

    /// Immich nennt Länder auf Englisch; unbekannte bleiben, wie sie sind.
    public static func landname(_ land: String, sprache: String = Sprache.kuerzel) -> String {
        kuerzel[land].flatMap { Locale(identifier: sprache).localizedString(forRegionCode: $0) } ?? land
    }
}

public struct Suchfrage: Equatable, Sendable {
    public enum Art: String, CaseIterable, Sendable {
        case alles, fotos, videos
        public var name: String {
            switch self {
            case .alles: String(localized: "Fotos und Videos")
            case .fotos: String(localized: "Nur Fotos")
            case .videos: String(localized: "Nur Videos")
            }
        }
    }

    public var text = ""
    public var jahr: Int?
    public var favoriten = false
    public var art = Art.alles
    public init() {}

    public var leer: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }

    var felder: [String: Any] {
        var d: [String: Any] = Fenster.jahre(jahr, jahr).frage
        if favoriten { d["isFavorite"] = true }
        if art != .alles { d["type"] = art == .fotos ? "IMAGE" : "VIDEO" }
        return d
    }
}

/// Woraus eine Übersicht besteht.
public enum Bestand: Equatable, Sendable {
    case alle, favoriten
    case album(String), person(String), ort(String, land: String?)
    case suche(Suchfrage), aehnlich(String), einzelne([Foto])

    /// Diese kennt Immich nach Monaten, die übrigen nur seitenweise.
    public var hatMonate: Bool {
        switch self {
        case .alle, .favoriten, .album, .person: true
        case .ort, .suche, .aehnlich, .einzelne: false
        }
    }

    var filter: String {
        switch self {
        case .favoriten: "&isFavorite=true"
        case .album(let id): "&albumId=\(id)"
        case .person(let id): "&personId=\(id)"
        default: ""
        }
    }
}

/// Angaben zu einem Foto für die Anzeige im Vollbild.
public struct Fotodetails: Equatable, Sendable {
    public var favorit = false
    public var datei: String?
    public var zeit: String?
    public var ort: String?
    public var beschreibung: String?
    public var kamera: String?
    public var aufnahme: String?
    public var masse: String?
    public var personen: [String] = []
    public var alben: [Album] = []
}

public struct Seite: Equatable, Sendable {
    public var fotos: [Foto]
    public var naechste: Int?
}

extension Quellen {
    // MARK: Anfragen für Bilder und Videos

    public func anfrage(_ pfad: String) -> URLRequest? {
        guard let basis = zugang.immichURL, let s = zugang.immichSchluessel,
              let url = URL(string: basis.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/" + pfad) else { return nil }
        var r = URLRequest(url: url)
        r.setValue(s, forHTTPHeaderField: "x-api-key")
        return r
    }

    /// Lädt über die eigene Sitzung des Aufrufers, aber mit demselben Schutz vor Umleitungen.
    public func daten(_ pfad: String, netz: URLSession) async throws -> Data {
        guard let r = anfrage(pfad) else { throw Fehler("Für Immich fehlt der Zugang, du kannst ihn in den Einstellungen eintragen.") }
        let (d, a) = try await netz.data(for: r, delegate: Umleitung())
        let status = (a as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Fehler("\("Immich") antwortet mit Fehler \(status).", status: status) }
        return d
    }

    // MARK: Übersichten

    public func monate(_ b: Bestand) async throws -> [Monat] {
        struct Stapel: Decodable { let timeBucket: String; let count: Int }
        return try JSONDecoder().decode([Stapel].self, from: await immich("timeline/buckets?visibility=timeline\(b.filter)"))
            .filter { $0.count > 0 }.map { Monat(id: String($0.timeBucket.prefix(10)), anzahl: $0.count) }
    }

    public func fotos(_ b: Bestand, monat: String) async throws -> [Foto] {
        try Self.stapel(await immich("timeline/bucket?timeBucket=\(monat)&visibility=timeline\(b.filter)"))
    }

    /// Immich liefert einen Monat spaltenweise.
    static func stapel(_ d: Data) throws -> [Foto] {
        struct Spalten: Decodable {
            let id: [String]
            let isFavorite: [Bool]?
            let isImage: [Bool]?
            let ratio: [Double?]?
            let duration: [Dauer?]?
            let city: [String?]?
            let fileCreatedAt: [String]?
            let localOffsetHours: [Double]?
        }
        let s = try JSONDecoder().decode(Spalten.self, from: d)
        func wert<T>(_ f: [T]?, _ i: Int) -> T? { f.flatMap { $0.indices.contains(i) ? $0[i] : nil } }
        return s.id.indices.map { i in
            var f = Foto(id: s.id[i])
            f.istVideo = !(wert(s.isImage, i) ?? true)
            f.favorit = wert(s.isFavorite, i) ?? false
            if let v = wert(s.ratio, i) ?? nil, v > 0 { f.verhaeltnis = v }
            f.dauer = f.istVideo ? (wert(s.duration, i) ?? nil)?.sekunden : nil
            f.ort = wert(s.city, i) ?? nil
            f.zeit = wert(s.fileCreatedAt, i).flatMap { ortszeit($0, stunden: wert(s.localOffsetHours, i) ?? 0) }
            return f
        }
    }

    /// Ältere Server nennen „0:00:09.500“, neuere Millisekunden.
    struct Dauer: Decodable {
        let sekunden: Double?
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let ms = try? c.decode(Double.self) { sekunden = ms / 1000; return }
            sekunden = (try? c.decode(String.self)).map { $0.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) } }
        }
    }

    static func ortszeit(_ utc: String, stunden: Double) -> String? {
        let text = utc.hasSuffix("Z") ? String(utc.dropLast()) : utc
        guard let d = try? Date(String(text.prefix(19)) + "Z", strategy: .iso8601) else { return nil }
        return String(d.addingTimeInterval(stunden * 3600).formatted(.iso8601).dropLast())
    }

    private struct Treffer: Decodable {
        let id: String
        let type: String
        let isFavorite: Bool?
        let width: Double?
        let height: Double?
        let duration: Dauer?
        let localDateTime: String?
        let exifInfo: ImmichBild.Exif?

        var foto: Foto {
            var f = Foto(id: id)
            f.istVideo = type == "VIDEO"
            f.favorit = isFavorite ?? false
            if let width, let height, width > 0, height > 0 { f.verhaeltnis = width / height }
            f.dauer = f.istVideo ? duration?.sekunden : nil
            f.zeit = localDateTime.map { String($0.prefix(19)) }
            f.ort = exifInfo?.city
            return f
        }
    }

    static func seite(_ d: Data) throws -> Seite {
        struct Antwort: Decodable { struct Assets: Decodable { let items: [Treffer]; let nextPage: String? }; let assets: Assets }
        let a = try JSONDecoder().decode(Antwort.self, from: d).assets
        return Seite(fotos: a.items.map(\.foto), naechste: a.nextPage.flatMap(Int.init))
    }

    /// Seitenweise Treffer für Bestände ohne Monate; die erste Seite ist 1.
    public func seite(_ b: Bestand, _ nummer: Int, groesse: Int = 100) async throws -> Seite {
        var frage: [String: Any] = ["page": nummer, "size": groesse, "withExif": true], pfad = "search/metadata"
        switch b {
        case .ort(let name, let land):
            frage["city"] = name
            if let land { frage["country"] = land }
        case .suche(let s):
            frage.merge(s.felder) { $1 }
            if !s.leer { frage["query"] = s.text.trimmingCharacters(in: .whitespaces); pfad = "search/smart" }
        case .aehnlich(let id):
            frage["queryAssetId"] = id; pfad = "search/smart"
        case .einzelne(let f): return Seite(fotos: f, naechste: nil)
        case .alle, .favoriten, .album, .person: return Seite(fotos: [], naechste: nil)
        }
        return try Self.seite(await immich(pfad, frage))
    }

    public func orte() async throws -> [Ort] {
        try Self.orte(await immich("search/cities"))
    }

    static func orte(_ d: Data) throws -> [Ort] {
        try JSONDecoder().decode([ImmichBild].self, from: d).compactMap { b in
            b.exifInfo?.city.map { Ort(name: $0, land: b.exifInfo?.country, bild: b.id) }
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func details(_ id: String) async throws -> Fotodetails {
        async let foto = immich("assets/\(id)")
        // Ohne Recht auf Alben bleibt die Zeile leer, der Rest steht trotzdem da.
        let alben = try? JSONDecoder().decode([Album].self, from: await immich("albums?assetId=\(id)"))
        var d = try Self.details(await foto)
        d.alben = (alben ?? []).sorted { $0.assetCount < $1.assetCount }
        return d
    }

    static func details(_ d: Data) throws -> Fotodetails {
        struct Antwort: Decodable {
            struct Exif: Decodable {
                let make, model, city, country, description, exposureTime: String?
                let fNumber, focalLength, iso, fileSizeInByte: Double?
            }
            struct Mensch: Decodable { let name: String }
            let isFavorite: Bool
            let originalFileName, localDateTime: String?
            let width, height: Int?
            let exifInfo: Exif?
            let people: [Mensch]?
        }
        let a = try JSONDecoder().decode(Antwort.self, from: d), x = a.exifInfo
        func zahl(_ w: Double) -> String { w.formatted(.number.precision(.fractionLength(0...1))) }
        func verbunden(_ t: [String?], _ trenner: String) -> String? { let s = t.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: trenner); return s.isEmpty ? nil : s }
        var f = Fotodetails()
        f.favorit = a.isFavorite
        f.datei = a.originalFileName
        f.zeit = a.localDateTime.map { String($0.prefix(19)) }
        f.ort = verbunden([x?.city, x?.country.map { Ort.landname($0) }], ", ")
        f.beschreibung = verbunden([x?.description], "")
        // Viele Kameras wiederholen den Hersteller im Modell.
        let marke = x?.make.flatMap { m in x?.model?.lowercased().hasPrefix(m.lowercased()) == true ? nil : m }
        f.kamera = verbunden([marke, x?.model], " ")
        f.aufnahme = verbunden([x?.focalLength.map { "\(zahl($0)) mm" }, x?.fNumber.map { "ƒ/\(zahl($0))" }, x?.exposureTime.map { "\($0) s" }, x?.iso.map { "ISO \(Int($0))" }], "  ·  ")
        f.masse = verbunden([a.width.flatMap { w in a.height.map { "\(w) × \($0)" } }, x?.fileSizeInByte.map { Int64($0).formatted(.byteCount(style: .file)) }], "  ·  ")
        f.personen = (a.people ?? []).map(\.name).filter { !$0.isEmpty }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        return f
    }

    // MARK: Anmelden

    /// Was die App in Immich darf, mehr fordert sie nicht an.
    public static let rechte = ["asset.read", "asset.view", "asset.download", "asset.update", "album.read", "person.read", "face.read"]

    /// Meldet sich einmal an, legt einen eigenen API-Schlüssel an und wieder ab; das Passwort bleibt nirgends liegen.
    public static func anmelden(_ adresse: URL, mail: String, passwort: String, geraet: String, netz: URLSession? = nil) async throws -> Zugang {
        struct Marke: Decodable { let accessToken: String }
        struct Neu: Decodable { let secret: String }
        let q = Quellen(zugang: Zugang(), ablage: FileManager.default.temporaryDirectory, netz: netz)
        let basis = adresse.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/"
        func frage(_ pfad: String, _ koerper: [String: Any], _ kopf: [String: String] = [:]) async throws -> Data {
            try await q.hole(URL(string: basis + pfad)!, kopf.merging(["Content-Type": "application/json"]) { $1 }, koerper: koerper, dienst: "Immich")
        }
        let antwort: Data
        do { antwort = try await frage("auth/login", ["email": mail.trimmingCharacters(in: .whitespacesAndNewlines), "password": passwort]) } catch let f as Fehler where f.status == 401 {
            throw Fehler("E-Mail-Adresse oder Passwort stimmen nicht.", status: 401)
        }
        guard let marke = try? JSONDecoder().decode(Marke.self, from: antwort).accessToken else { throw Fehler("Unter dieser Adresse antwortet kein Immich.") }
        let kopf = ["Authorization": "Bearer \(marke)"]
        let neu = try? JSONDecoder().decode(Neu.self, from: await frage("api-keys", ["name": geraet, "permissions": rechte], kopf))
        _ = try? await frage("auth/logout", [:], kopf)
        guard let neu else { throw Fehler("Immich hat keinen API-Schlüssel angelegt. Erstelle ihn dort in den Kontoeinstellungen und trage ihn hier ein.") }
        return Zugang(immichURL: adresse, immichSchluessel: neu.secret)
    }
}

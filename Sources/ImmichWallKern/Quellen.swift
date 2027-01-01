import Foundation

/// Die private Fassung entsteht mit `-DUNSPLASH`, siehe scripts/bauen.sh.
public enum Fassung {
    #if UNSPLASH
    public static let mitUnsplash = true
    #else
    public static let mitUnsplash = false
    #endif
}

public enum Herkunft: String, Codable, Sendable { case unsplash, immich, ordner, gemerkt }

/// Ein Bild, das schon auf der Platte liegt.
public struct Bild: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var herkunft: Herkunft
    public var datei: URL
    public var titel: String
    public var zeile: String
    public var link: URL?
    /// Seite der Fotografin oder des Fotografen; Unsplash verlangt den Verweis.
    public var profil: URL?
    public var motiv: String?
    public var angaben: Angaben?
    /// Nur bei gemerkten Bildern: woher sie ursprünglich kamen.
    public var ursprung: Herkunft?
    public var ursprungId: String?
    /// Bilder für den zweiten und weitere Bildschirme, damit der Verlauf sie zusammen zurückholt.
    public var weitere: [Bild]?
    /// Im Raster die übrigen Bilder neben diesem.
    public var teile: [Bild]?

    /// Alle Bilder dieses Bildschirms.
    public var alle: [Bild] { [self] + (teile ?? []) }
    /// Dazu die der weiteren Bildschirme.
    public var ueberall: [Bild] { alle + (weitere ?? []).flatMap(\.alle) }

    /// Ändert das Bild mit dieser Kennung, wo immer es in diesem Eintrag steckt.
    public mutating func aendern(_ id: String, _ tun: (inout Bild) -> Void) {
        if self.id == id { tun(&self) }
        for i in (teile ?? []).indices { teile![i].aendern(id, tun) }
        for i in (weitere ?? []).indices { weitere![i].aendern(id, tun) }
    }

    /// Setzt ein anderes Bild an dieselbe Stelle, Raster und Bildschirme bleiben.
    public mutating func ersetzen(_ id: String, durch neu: Bild) {
        if self.id == id { var n = neu; n.teile = teile; n.weitere = weitere; self = n; return }
        for i in (teile ?? []).indices { teile![i].ersetzen(id, durch: neu) }
        for i in (weitere ?? []).indices { weitere![i].ersetzen(id, durch: neu) }
    }

    public var allein: Bild { var b = self; b.teile = nil; b.weitere = nil; return b }

    /// Fassung für die Beschriftung: im Raster gemeinsame Angaben und alle Urheber.
    public var fuersSchild: Bild {
        guard let teile, !teile.isEmpty else { return self }
        var b = allein
        b.angaben = gemeinsameAngaben
        b.titel = alle.reduce(into: [String]()) { if !$0.contains($1.titel) { $0.append($1.titel) } }.joined(separator: ", ")
        // Gemischte Herkunft hat keine gemeinsame Zeile.
        if Set(alle.map { $0.ursprung ?? $0.herkunft }).count > 1 { b.ursprung = nil; b.herkunft = .ordner; b.angaben = nil }
        return b
    }

    /// Im Raster nur, was für alle Bilder gilt.
    public var gemeinsameAngaben: Angaben? {
        guard let teile, !teile.isEmpty else { return angaben }
        func gleich(_ w: (Angaben) -> String?) -> String? { let a = alle.map { $0.angaben.flatMap(w) }; return a.allSatisfy { $0 == a[0] } ? a[0] : nil }
        return Angaben(album: gleich(\.album), tag: gleich(\.tag), ort: gleich(\.ort))
    }

    /// Kennung in Immich, auch wenn das Bild aus den gemerkten kommt.
    public var immichId: String? { herkunft == .immich ? id : ursprung == .immich ? ursprungId : nil }

    /// Das gemerkte Gegenstück mit Titel, Link und Beschriftung des Originals.
    public func alsGemerkt(_ datei: URL) -> Bild {
        var b = self
        b.ursprung = ursprung ?? herkunft; b.ursprungId = ursprungId ?? id
        b.weitere = nil; b.teile = nil
        b.herkunft = .gemerkt; b.id = datei.path; b.datei = datei
        return b
    }
}

/// Album, Aufnahmetag („16. Dezember 2022“) und Ort eines Fotos.
public struct Angaben: Codable, Equatable, Sendable {
    public var album: String?
    public var tag: String?
    public var ort: String?
    public init(album: String?, tag: String?, ort: String?) { self.album = album; self.tag = tag; self.ort = ort }
}

public struct Fehler: LocalizedError, Equatable {
    public let text: String
    /// Die Quelle antwortet, hat aber nichts Passendes: ein neuer Versuch mit anderem Los lohnt sich.
    let leer: Bool
    /// Antwort des Dienstes, wenn er eine gegeben hat.
    public let status: Int?
    public var errorDescription: String? { text }
    public init(_ text: String.LocalizationValue, leer: Bool = false, status: Int? = nil) { self.text = String(localized: text); self.leer = leer; self.status = status }
}

public struct Album: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let albumName: String
    public let assetCount: Int
    public var albumThumbnailAssetId: String?
    /// Aufnahmetag des neuesten Fotos.
    public var endDate: String?
}

public struct Person: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
}

struct ImmichBild: Decodable, Sendable {
    struct Exif: Decodable, Sendable { let city: String?; let country: String? }
    let id: String
    let width: Int?
    let height: Int?
    let originalFileName: String?
    let localDateTime: String?
    let exifInfo: Exif?
}

public struct Auswahl: Sendable {
    public var einstellungen: Einstellungen
    public var heute: Heute
    public var systemDunkel: Bool
    public var jetzt = Date()
    var abends: Bool { Tageslicht.abends(jetzt) }
    public var bildschirmbreite: Int
    /// Gesperrte und zuletzt gezeigte Bilder.
    public var meiden: Set<String>
    /// Davon die gesperrten: sie kommen auch dann nicht wieder, wenn sonst nichts mehr übrig ist.
    public var gesperrt: Set<String>
    public var gemerktOrdner: URL
    /// Über mehrere Bildschirme taugt nur Breites, dafür auch Panoramen.
    public var gestreckt = false
    /// Bilder im Raster dürfen kleiner sein und brauchen kein Panorama.
    public var raster = 1
    /// Fassung von Immich, die geladen wird; die Vorschau schont schwache Geräte.
    public var groesse = "fullsize"
    /// Ohne Bilderkennung auf dem Gerät: Bildschirmfotos gehen dann nach Name und Format, Menschen nach den Gesichtern in Immich.
    public var ohneVision = false
    private var breit: Bool { gestreckt && raster == 1 }
    var mindestens: Int { raster > 1 ? min(einstellungen.mindestbreite, 1600) : einstellungen.mindestbreite }
    var quer: Bool { breit || einstellungen.format == .quer }
    func passt(_ b: Int, _ h: Int) -> Bool { breit ? h > 0 && (1.25...8).contains(Double(b) / Double(h)) : einstellungen.format.passt(b, h) }
    /// Dateiname zu Original, damit gemerkte Bilder ihre Angaben behalten.
    public var gemerkt: [String: Bild]
    public init(einstellungen: Einstellungen, heute: Heute, systemDunkel: Bool, bildschirmbreite: Int, meiden: Set<String>, gesperrt: Set<String> = [], gemerktOrdner: URL, gemerkt: [String: Bild] = [:]) {
        self.einstellungen = einstellungen; self.heute = heute; self.systemDunkel = systemDunkel
        self.bildschirmbreite = bildschirmbreite; self.meiden = meiden; self.gesperrt = gesperrt; self.gemerktOrdner = gemerktOrdner; self.gemerkt = gemerkt
    }
}

public final class Quellen: Sendable {
    let zugang: Zugang
    let ablage: URL
    let netz: URLSession

    public init(zugang: Zugang, ablage: URL, netz: URLSession? = nil) {
        self.zugang = zugang
        self.ablage = ablage
        let k = URLSessionConfiguration.ephemeral
        k.timeoutIntervalForRequest = 45
        k.timeoutIntervalForResource = 240
        k.httpAdditionalHeaders = ["User-Agent": "ImmichWall/1.0"]
        self.netz = netz ?? URLSession(configuration: k)
    }

    /// Personen, Alben und Zufall meinen die Mediathek in Immich, Sammlungen nur Unsplash; die anderen Quellen ruhen dann.
    public static func aktive(_ e: Einstellungen) -> [Herkunft] { gewaehlte(e).filter { Fassung.mitUnsplash || $0 != .unsplash } }

    private static func gewaehlte(_ e: Einstellungen) -> [Herkunft] {
        switch e.motivwahl {
        case .personen: return e.personen.isEmpty ? [] : [.immich]
        case .alben: return e.alben.isEmpty ? [] : [.immich]
        case .rueckblick, .zufall: return [.immich]
        case .sammlungen: return e.sammlungen.contains(where: \.an) ? [.unsplash] : []
        case .kirchenjahr, .eigene, .beides: break
        }
        return [(e.unsplash, Herkunft.unsplash), (e.immich, .immich), (e.ordnerAn && !e.ordner.isEmpty, .ordner), (e.gemerkte, .gemerkt)].filter(\.0).map(\.1)
    }

    /// Eigene Quellen gemischt, Unsplash danach; ohne die Einstellung mischt es gleichrangig mit.
    static func reihenfolge(_ e: Einstellungen) -> [Herkunft] {
        let alle = aktive(e).shuffled()
        return e.unsplashNurErsatz ? alle.filter { $0 != .unsplash } + alle.filter { $0 == .unsplash } : alle
    }

    /// Bis zu `anzahl` verschiedene Bilder; wirft nur, wenn sich gar keins findet.
    public func neue(_ auswahl: Auswahl, anzahl: Int = 1) async throws -> [Bild] {
        var a = auswahl, liste: [Bild] = []
        // Personen und Alben werden je Abfrage neu gelost, kleinere Häppchen mischen sie im Raster.
        let gemischt = [.personen, .alben, .rueckblick].contains(a.einstellungen.motivwahl), happen = gemischt ? max(1, (anzahl + 2) / 3) : anzahl
        var letzter: Error?
        for _ in 0..<(gemischt ? 6 : anzahl == 1 ? 1 : 3) where liste.count < anzahl {
            do {
                let mehr = try await holen(a, min(happen, anzahl - liste.count))
                liste += mehr
                a.gesperrt.formUnion(mehr.map(\.id)); a.meiden.formUnion(mehr.map(\.id))
            } catch is CancellationError { throw CancellationError() } catch {
                if liste.isEmpty, !gemischt || (error as? Fehler)?.leer != true { throw error }
                letzter = error
                if !gemischt { break }
            }
        }
        if liste.isEmpty, let letzter { throw letzter }
        return liste
    }

    static func leer(_ w: Motivwahl) -> Fehler {
        switch w {
        case .personen: Fehler("Es ist noch keine Person gewählt.")
        case .alben: Fehler("Es ist noch kein Album gewählt.")
        #if UNSPLASH
        case .sammlungen: Fehler("Es ist noch keine Sammlung gewählt.")
        #endif
        default: Fehler("Keine Quelle ist eingeschaltet.")
        }
    }

    /// Fragt die Quellen der Reihe nach, bis eine etwas Passendes hat.
    private func holen(_ a: Auswahl, _ anzahl: Int) async throws -> [Bild] {
        let quellen = Self.reihenfolge(a.einstellungen)
        guard !quellen.isEmpty else { throw Self.leer(a.einstellungen.motivwahl) }
        var letzter: Error = Fehler("Kein passendes Bild gefunden.")
        let motive = a.einstellungen.motivwahl.istMotiv ? a.einstellungen.motive(heute: a.heute) : [""]
        for q in quellen {
            for motiv in motive.shuffled().prefix(2) {
                do {
                    switch q {
                    case .unsplash:
                        #if UNSPLASH
                        return try await vonUnsplash(motiv, a, anzahl)
                        #else
                        continue
                        #endif
                    case .immich: return try await vonImmich(motiv, a, anzahl)
                    case .ordner: return try ausOrdner(URL(fileURLWithPath: a.einstellungen.ordner), .ordner, a, anzahl)
                    case .gemerkt: return try ausOrdner(a.gemerktOrdner, .gemerkt, a, anzahl)
                    }
                } catch is CancellationError { throw CancellationError() } catch { letzter = error }
                if q == .ordner || q == .gemerkt { break }
            }
        }
        throw letzter
    }

    // MARK: Immich

    /// Meldet sich mit diesen Daten bei Immich an, bevor sie gespeichert werden.
    public func immichPruefen() async throws {
        let d = try await immich("search/random", ["size": 1])
        // Anmeldeseiten vor dem Server antworten auch mit 200.
        guard (try? JSONDecoder().decode([ImmichBild].self, from: d)) != nil else { throw Fehler("Unter dieser Adresse antwortet kein Immich.") }
    }

    func immich(_ pfad: String, _ koerper: [String: Any]? = nil, methode: String = "POST") async throws -> Data {
        guard let basis = zugang.immichURL, let s = zugang.immichSchluessel else { throw Fehler("Für Immich fehlt der Zugang, du kannst ihn in den Einstellungen eintragen.") }
        let url = URL(string: basis.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/" + pfad)!
        return try await hole(url, ["x-api-key": s, "Content-Type": "application/json"], koerper: koerper, methode: methode, dienst: "Immich")
    }

    public func alben() async throws -> [Album] {
        try JSONDecoder().decode([Album].self, from: await immich("albums")).filter { $0.assetCount > 0 }
            .sorted { $0.albumName.localizedStandardCompare($1.albumName) == .orderedAscending }
    }

    /// Alle Personen mit Namen; Immich nennt sie vor den namenlosen.
    public func personen() async throws -> [Person] {
        struct Antwort: Decodable { let people: [Person]; let hasNextPage: Bool? }
        var alle: [Person] = []
        for seite in 1...20 {
            let a = try JSONDecoder().decode(Antwort.self, from: await immich("people?size=500&page=\(seite)"))
            let benannte = a.people.filter { !$0.name.isEmpty }
            alle += benannte
            if benannte.count < a.people.count || a.hasNextPage != true { break }
        }
        return alle.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func gesicht(_ id: String) async throws -> Data { try await immich("people/\(id)/thumbnail") }

    /// Setzt oder löscht den Favoriten; liefert false, wenn er schon so stand.
    @discardableResult
    public func favorit(_ id: String, _ an: Bool) async throws -> Bool {
        struct Stand: Decodable { let isFavorite: Bool }
        if try JSONDecoder().decode(Stand.self, from: await immich("assets/\(id)")).isFavorite == an { return false }
        _ = try await immich("assets/\(id)", ["isFavorite": an], methode: "PUT")
        return true
    }

    static func eignet(_ b: ImmichBild, mindestbreite: Int, passt: (Int, Int) -> Bool = Bildformat.quer.passt) -> Bool {
        guard let w = b.width, let h = b.height else { return false }
        // Eigene Fotos sind oft kleiner als 6K; 2560 reicht auf dem Schirm noch gut aus.
        return max(w, h) >= min(mindestbreite, 2560) && passt(w, h)
    }

    static func suche(_ e: Einstellungen) -> [String: Any] {
        var frage: [String: Any] = ["type": "IMAGE", "withExif": true, "size": e.motivwahl.istMotiv ? 120 : 250]
        if e.nurFavoriten { frage["isFavorite"] = true }
        if let ort = e.ort { frage["city"] = ort }
        frage.merge(Fenster.jahre(e.jahrVon, e.jahrBis).frage) { $1 }
        // Mehrere Alben oder Personen in einer Anfrage hieße „in allen zugleich“.
        if e.motivwahl == .alben, let album = e.alben.randomElement() { frage["albumIds"] = [album.id] }
        // Immich führt manche Person doppelt; unter einem Namen zählt dann eine von beiden.
        let personen = Dictionary(grouping: e.nachPersonen ? e.personen : [], by: \.name).sorted { $0.key < $1.key }.compactMap { $0.value.randomElement()?.id }
        if let eine = personen.randomElement() { frage["personIds"] = e.personenZusammen ? personen : [eine] }
        return frage
    }

    func vonImmich(_ motiv: String, _ a: Auswahl, _ anzahl: Int = 1) async throws -> [Bild] {
        let nachMotiv = a.einstellungen.motivwahl.istMotiv
        var frage = Self.suche(a.einstellungen)
        let treffer: [ImmichBild]
        if nachMotiv {
            struct Antwort: Decodable { struct Assets: Decodable { let items: [ImmichBild] }; let assets: Assets }
            frage["query"] = motiv
            treffer = try JSONDecoder().decode(Antwort.self, from: await immich("search/smart", frage)).assets.items
        } else if a.einstellungen.motivwahl == .rueckblick {
            treffer = try await rueckblick(a, frage)
        } else {
            treffer = try JSONDecoder().decode([ImmichBild].self, from: await immich("search/random", frage))
        }
        let passende = treffer.filter { Self.brauchbar($0, a) }
        let neue = passende.filter { !a.meiden.contains($0.id) }
        // Von einer Person oder in einem Album gibt es oft nur wenige Fotos, die dürfen sich wiederholen.
        let kandidaten = neue.isEmpty && !nachMotiv ? passende : neue
        // Die Motivsuche ist nach Nähe sortiert: vorne bleiben, dort aber mischen.
        var offen = (nachMotiv ? Array(kandidaten.prefix(40)) : kandidaten).shuffled().prefix(20 + 4 * (anzahl - 1)), fertig: [Bild] = []
        // Höchstens vier zugleich, damit weder Server noch Speicher ins Schwitzen kommen.
        while fertig.count < anzahl, !offen.isEmpty {
            let gruppe = offen.prefix(min(4, anzahl - fertig.count))
            offen = offen.dropFirst(gruppe.count)
            do { fertig += try await Self.zugleich(gruppe) { try await self.laden($0, motiv: nachMotiv ? motiv : Self.vorJahren($0, a), a) } } catch { if fertig.isEmpty || error is CancellationError { throw error }; break }
        }
        guard fertig.isEmpty else { return fertig }
        throw Fehler(nachMotiv ? "In Immich passt gerade kein Foto zu „\(motiv)“." : "In Immich passt gerade kein Foto zu deiner Auswahl.", leer: true)
    }

    static func brauchbar(_ b: ImmichBild, _ a: Auswahl) -> Bool {
        !a.gesperrt.contains(b.id) && !(a.ohneVision && bildschirmfoto(b.originalFileName)) && eignet(b, mindestbreite: a.mindestens, passt: a.passt) && (a.einstellungen.motivwahl == .rueckblick || a.einstellungen.jahreszeit.passt(b.localDateTime))
    }

    static func bildschirmfoto(_ name: String?) -> Bool {
        guard let n = name?.lowercased() else { return false }
        return n.hasSuffix(".png") || n.contains("screenshot") || n.contains("bildschirmfoto")
    }

    /// Jahre, in denen nach Jahrestagen gesucht wird; ohne Eingrenzung die letzten dreißig.
    static func rueckblickJahre(_ e: Einstellungen, heute: Int) -> [Int] {
        let grenzen = [e.jahrVon, e.jahrBis].compactMap { $0 }, offen = heute - 30
        let von = grenzen.count == 2 ? grenzen.min()! : e.jahrVon ?? offen, bis = min(heute - 1, grenzen.count == 2 ? grenzen.max()! : e.jahrBis ?? heute)
        return von <= bis ? Array(von...bis) : []
    }

    /// Fotos vom selben Tag früherer Jahre; gibt der Tag nichts her, zählen drei Tage davor und danach mit.
    private func rueckblick(_ a: Auswahl, _ frage: [String: Any]) async throws -> [ImmichBild] {
        let jahre = Self.rueckblickJahre(a.einstellungen, heute: Calendar.current.component(.year, from: a.jetzt))
        for umkreis in [0, 3] {
            var gefunden: [ImmichBild] = []
            for j in jahre.shuffled() {
                guard let f = Fenster.jahrestag(a.jetzt, jahr: j, umkreis: umkreis) else { continue }
                gefunden += try JSONDecoder().decode([ImmichBild].self, from: await immich("search/random", frage.merging(f.frage) { $1 })).filter { Self.brauchbar($0, a) }
                // Genug frische Auswahl, die übrigen Jahre kommen beim nächsten Mal dran.
                if gefunden.count(where: { !a.meiden.contains($0.id) }) >= 30 { break }
            }
            if !gefunden.isEmpty { return gefunden }
        }
        throw Fehler("Aus früheren Jahren gibt es um diesen Tag herum kein passendes Foto.")
    }

    static func vorJahren(_ b: ImmichBild, _ a: Auswahl) -> String? {
        guard a.einstellungen.motivwahl == .rueckblick, let j = b.localDateTime.flatMap({ Int($0.prefix(4)) }) else { return nil }
        let n = Calendar.current.component(.year, from: a.jetzt) - j
        return n == 1 ? String(localized: "Vor einem Jahr") : String(localized: "Vor \(n) Jahren")
    }

    /// Ein einzelnes defektes Foto zählt nicht; scheitern alle, liegt es am Dienst.
    static func zugleich<T: Sendable>(_ gruppe: some Collection<T>, _ tun: @escaping @Sendable (T) async throws -> Bild?) async throws -> [Bild] {
        let ergebnisse = await withTaskGroup(of: Result<Bild?, Error>.self) { g in
            for b in gruppe { g.addTask { do { return .success(try await tun(b)) } catch { return .failure(error) } } }
            return await g.reduce(into: []) { $0.append($1) }
        }
        try Task.checkCancellation()
        let gut = ergebnisse.compactMap { try? $0.get() }
        if gut.isEmpty, case .failure(let e)? = ergebnisse.first { throw e }
        return gut.compactMap { $0 }
    }

    /// Prüft ein Foto und lädt es in voller Größe; nil heißt: passt nicht.
    private func laden(_ b: ImmichBild, motiv: String?, _ a: Auswahl) async throws -> Bild? {
        let ohneMenschen = !a.einstellungen.nachPersonen && a.einstellungen.menschen == .ohne
        if ohneMenschen {
            // Das Feld „people“ in Suchtreffern ist immer leer, deshalb einzeln fragen.
            guard let gesichter = try JSONSerialization.jsonObject(with: await immich("faces?id=\(b.id)")) as? [Any], gesichter.isEmpty else { return nil }
        }
        guard let vorschau = Pruefung.bild(try await immich("assets/\(b.id)/thumbnail?size=preview")),
              a.einstellungen.helligkeit.passt(Pruefung.helligkeit(vorschau), systemDunkel: a.systemDunkel, abends: a.abends),
              a.ohneVision || Pruefung.guete(vorschau) ?? 1 > 0,
              a.ohneVision || !ohneMenschen || !Pruefung.zeigtMenschen(vorschau) else { return nil }
        let daten = try await immich("assets/\(b.id)/thumbnail?size=\(a.groesse)")
        let datei = try ablegen(daten, id: b.id, endung: Self.endung(daten))
        let ort = [b.exifInfo?.city, b.exifInfo?.country].compactMap { $0 }.joined(separator: ", ")
        let link = zugang.immichURL?.appendingPathComponent("photos/\(b.id)")
        let angaben = try? await angaben(b.id)
        return Bild(id: b.id, herkunft: .immich, datei: datei, titel: ort.isEmpty ? (a.einstellungen.nachPersonen ? a.einstellungen.personenNamen.formatted(.list(type: a.einstellungen.personenZusammen ? .and : .or).locale(Locale(identifier: Sprache.kuerzel))) : a.einstellungen.motivwahl == .alben ? String(localized: "Aus deinem Album") : String(localized: "Dein Foto")) : ort,
                    zeile: ["Immich", Self.monat(b.localDateTime)].compactMap { $0 }.joined(separator: ", "), link: link, motiv: motiv, angaben: angaben)
    }

    /// Aufnahmetag, Ort und Album eines Fotos.
    public func angaben(_ id: String) async throws -> Angaben {
        async let foto = immich("assets/\(id)")
        async let liste = immich("albums?assetId=\(id)")
        let b = try JSONDecoder().decode(ImmichBild.self, from: await foto)
        return Angaben(album: Self.albumname(try JSONDecoder().decode([Album].self, from: await liste)),
                       tag: Self.tag(b.localDateTime), ort: b.exifInfo?.city ?? b.exifInfo?.country)
    }

    /// Bei mehreren Alben das kleinste: es beschreibt den Anlass am genauesten.
    static func albumname(_ alben: [Album]) -> String? {
        guard let name = alben.min(by: { $0.assetCount < $1.assetCount })?.albumName else { return nil }
        let ohne = name.hasPrefix("Sichten – ") ? String(name.dropFirst(10)) : name
        return ohne.isEmpty ? nil : ohne
    }

    public static func tag(_ iso: String?, sprache: String = Sprache.kuerzel) -> String? {
        guard let iso, let m = monat(iso), let t = Int(iso.dropFirst(8).prefix(2)), (1...31).contains(t) else { return nil }
        return sprache == "en" ? "\(t) \(m)" : "\(t). \(m)"
    }

    static func monat(_ iso: String?) -> String? {
        guard let iso, iso.count >= 7, let j = Int(iso.prefix(4)), let m = Int(iso.dropFirst(5).prefix(2)), (1...12).contains(m) else { return nil }
        let namen = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"].map(Sprache.wort)
        return "\(namen[m - 1]) \(j)"
    }

    static func endung(_ d: Data) -> String {
        if d.starts(with: [0xFF, 0xD8]) { return "jpg" }
        if d.starts(with: [0x89, 0x50]) { return "png" }
        if d.count > 12, d[4..<8].elementsEqual("ftyp".utf8) { return "heic" }
        if d.starts(with: Array("RIFF".utf8)) { return "webp" }
        return "jpg"
    }

    // MARK: Ordner

    func ausOrdner(_ ordner: URL, _ art: Herkunft, _ a: Auswahl, _ anzahl: Int = 1) throws -> [Bild] {
        let arten: Set = ["jpg", "jpeg", "png", "heic", "tif", "tiff", "webp"]
        let dateien = (FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])?.compactMap { $0 as? URL } ?? [])
            .filter { arten.contains($0.pathExtension.lowercased()) }
        guard !dateien.isEmpty else { throw Fehler(art == .gemerkt ? "Du hast noch kein Bild gemerkt." : "Im gewählten Ordner liegen keine Bilder.") }
        // Ein kleiner Ordner darf sich wiederholen.
        let erlaubt = dateien.filter { !a.gesperrt.contains($0.path) && !(art == .gemerkt && a.gemerkt[$0.lastPathComponent].map { a.gesperrt.contains($0.id) } ?? false) }, neue = erlaubt.filter { !a.meiden.contains($0.path) }
        var fertig: [Bild] = []
        for u in (neue.isEmpty ? erlaubt : neue).shuffled().prefix(40) where fertig.count < anzahl {
            guard let (b, h) = Pruefung.masse(u), a.quer ? b > h : a.einstellungen.format == .hoch ? h > b : true, let d = try? Data(contentsOf: u), let klein = Pruefung.bild(d, kante: 256),
                  a.einstellungen.helligkeit.passt(Pruefung.helligkeit(klein), systemDunkel: a.systemDunkel, abends: a.abends) else { continue }
            if art == .gemerkt, let original = a.gemerkt[u.lastPathComponent] { fertig.append(original.alsGemerkt(u)); continue }
            fertig.append(Bild(id: u.path, herkunft: art, datei: u, titel: u.deletingPathExtension().lastPathComponent, zeile: art == .gemerkt ? String(localized: "Gemerkt") : ordner.lastPathComponent, link: nil, motiv: nil))
        }
        guard fertig.isEmpty else { return fertig }
        throw Fehler("Im Ordner passt gerade kein Bild.")
    }

    // MARK: Netz und Ablage

    func ablegen(_ daten: Data, id: String, endung: String) throws -> URL {
        guard Pruefung.bild(daten, kante: 64) != nil else { throw Fehler("Das geladene Bild ist beschädigt.") }
        try FileManager.default.createDirectory(at: ablage, withIntermediateDirectories: true)
        let sauber = id.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        let ziel = ablage.appendingPathComponent("\(sauber).\(endung)")
        try daten.write(to: ziel, options: .atomic)
        return ziel
    }

    func hole(_ url: URL, _ kopf: [String: String] = [:], koerper: [String: Any]? = nil, methode: String = "POST", dienst: String) async throws -> Data {
        var r = URLRequest(url: url)
        kopf.forEach { r.setValue($1, forHTTPHeaderField: $0) }
        if let koerper { r.httpMethod = methode; r.httpBody = try JSONSerialization.data(withJSONObject: koerper) }
        let daten: Data, antwort: URLResponse
        do { (daten, antwort) = try await netz.data(for: r, delegate: Umleitung()) } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw Fehler(e.code == .notConnectedToInternet ? "Kein Internet." : "\(dienst) ist nicht erreichbar.")
        }
        let status = (antwort as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: return daten
        case 300..<400:
            let ziel = (antwort as? HTTPURLResponse)?.value(forHTTPHeaderField: "Location").flatMap { URL(string: $0, relativeTo: url)?.absoluteURL }
            throw Fehler("Die Adresse leitet weiter nach \([ziel?.scheme, ziel?.host()].compactMap { $0 }.joined(separator: "://")). Trage sie so in den Einstellungen ein.")
        case 401: throw Fehler("\(dienst) lehnt den Zugang ab.", status: status)
        case 403 where dienst != "Immich", 429: throw Fehler("\(dienst) erlaubt gerade keine weiteren Abfragen.")
        default: throw Fehler("\(dienst) antwortet mit Fehler \(status).", status: status)
        }
    }
}

/// URLSession gäbe den API-Schlüssel an jeden Server weiter, auf den umgeleitet wird, und machte aus POST ein GET.
final class Umleitung: NSObject, URLSessionTaskDelegate {
    static func erlaubt(_ alt: URLRequest?, _ neu: URLRequest) -> Bool {
        guard let alt, alt.value(forHTTPHeaderField: "x-api-key") != nil else { return true }
        return alt.url?.host()?.lowercased() == neu.url?.host()?.lowercased() && alt.httpMethod == neu.httpMethod && !(alt.url?.scheme == "https" && neu.url?.scheme != "https")
    }

    func urlSession(_: URLSession, task: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest neu: URLRequest) async -> URLRequest? {
        Self.erlaubt(task.originalRequest, neu) ? neu : nil
    }
}

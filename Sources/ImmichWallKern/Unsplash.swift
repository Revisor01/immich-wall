// Nur in der privaten Fassung: Unsplash erlaubt keine reinen Hintergrundbild-Programme.
#if UNSPLASH
import Foundation

public struct UnsplashNutzer: Decodable, Sendable {
    public struct Links: Decodable, Sendable { public let html: URL }
    public let name: String
    public let links: Links?
}

public struct UnsplashSammlung: Decodable, Identifiable, Sendable {
    public struct Titelbild: Decodable, Sendable { public let urls: UnsplashProbe.URLs }
    public let id: String
    public let title: String
    public let total_photos: Int
    public let user: UnsplashNutzer
    public let cover_photo: Titelbild?
    public var gemerkt: Sammlung { Sammlung(id: id, name: title, anzahl: total_photos, von: user.name) }
}

public struct UnsplashProbe: Decodable, Identifiable, Sendable {
    public struct URLs: Decodable, Sendable { public let small: URL }
    public struct Links: Decodable, Sendable { public let html: URL }
    public let id: String
    public let user: UnsplashNutzer
    public let urls: URLs
    public let links: Links
}

struct UnsplashBild: Decodable, Sendable {
    struct Nutzer: Decodable, Sendable { struct Links: Decodable, Sendable { let html: URL }; let name: String; let links: Links }
    struct URLs: Decodable, Sendable { let raw: URL; let small: URL }
    struct Links: Decodable, Sendable { let html: URL; let download_location: URL }
    let id: String
    let width: Int
    let height: Int
    let alt_description: String?
    let user: Nutzer
    let urls: URLs
    let links: Links
}

extension Quellen {
    public func unsplashPruefen() async throws { _ = try await unsplash("photos/random", [:]) }

    private struct Treffer<T: Decodable>: Decodable { let results: [T] }

    private func unsplash(_ pfad: String, _ fragen: [String: String]) async throws -> Data {
        guard let schluessel = zugang.unsplashSchluessel else { throw Fehler("Für Unsplash fehlt der Schlüssel, du kannst ihn in den Einstellungen eintragen.") }
        var u = URLComponents(string: "https://api.unsplash.com/" + pfad)!
        if !fragen.isEmpty { u.queryItems = fragen.sorted { $0.key < $1.key }.map { .init(name: $0.key, value: $0.value) } }
        return try await hole(u.url!, ["Authorization": "Client-ID \(schluessel)"], dienst: "Unsplash")
    }

    /// Sammlungen zu einem Suchwort; eine Kennung oder Adresse führt direkt zu ihrer Sammlung.
    public func sammlungenSuchen(_ text: String) async throws -> [UnsplashSammlung] {
        if let k = Sammlung.kennung(text) { return [try JSONDecoder().decode(UnsplashSammlung.self, from: await unsplash("collections/\(k)", [:]))] }
        return try JSONDecoder().decode(Treffer<UnsplashSammlung>.self, from: await unsplash("search/collections", ["query": text, "per_page": "24"])).results.filter { $0.total_photos > 0 }
    }

    /// Kostprobe zu einem Schlagwort.
    public func bilderSuchen(_ text: String) async throws -> [UnsplashProbe] {
        try JSONDecoder().decode(Treffer<UnsplashProbe>.self, from: await unsplash("search/photos", ["query": Kirchenjahr.suchwort(text), "per_page": "24", "orientation": "landscape", "content_filter": "high"])).results
    }

    /// Vorschaubilder liegen auf dem Bildserver und zählen nicht zum Abfragelimit.
    public func vorschau(_ url: URL) async throws -> Data { try await hole(url, dienst: "Unsplash") }

    static func frage(_ motiv: String, _ a: Auswahl) -> [String: String] {
        var f = ["content_filter": "high", "count": "30"]
        if a.einstellungen.motivwahl == .sammlungen { f["collections"] = a.einstellungen.sammlungen.filter(\.an).map(\.id).joined(separator: ",") } else { f["query"] = Kirchenjahr.suchwort(motiv) }
        if a.quer { f["orientation"] = "landscape" } else if a.einstellungen.format == .hoch { f["orientation"] = "portrait" }
        return f
    }

    func vonUnsplash(_ motiv: String, _ a: Auswahl, _ anzahl: Int = 1) async throws -> [Bild] {
        let liste = try JSONDecoder().decode([UnsplashBild].self, from: await unsplash("photos/random", Self.frage(motiv, a)))
        let passende = liste.filter { !a.gesperrt.contains($0.id) && a.passt($0.width, $0.height) && max($0.width, $0.height) >= a.mindestens }, neue = passende.filter { !a.meiden.contains($0.id) }
        // Kleine Sammlungen dürfen sich wiederholen.
        var offen = (neue.isEmpty && motiv.isEmpty ? passende : neue)[...], fertig: [Bild] = []
        while fertig.count < anzahl, !offen.isEmpty {
            let gruppe = offen.prefix(min(4, anzahl - fertig.count))
            offen = offen.dropFirst(gruppe.count)
            fertig += try await withThrowingTaskGroup(of: Bild?.self) { g in
                for b in gruppe { g.addTask { try await self.laden(b, motiv: motiv, a) } }
                return try await g.reduce(into: []) { if let b = $1 { $0.append(b) } }
            }
        }
        guard fertig.isEmpty else { return fertig }
        throw Fehler(motiv.isEmpty ? "In deinen Sammlungen ist gerade nichts Passendes." : "Unsplash hat zu „\(motiv)“ nichts Passendes.")
    }

    private func laden(_ b: UnsplashBild, motiv: String, _ a: Auswahl) async throws -> Bild? {
        guard let klein = Pruefung.bild(try await hole(b.urls.small, dienst: "Unsplash")),
              a.einstellungen.helligkeit.passt(Pruefung.helligkeit(klein), systemDunkel: a.systemDunkel) else { return nil }
        var gross = URLComponents(url: b.urls.raw, resolvingAgainstBaseURL: false)!
        gross.queryItems = (gross.queryItems ?? []) + [.init(name: b.width >= b.height ? "w" : "h", value: String(min(max(b.width, b.height), a.raster > 1 ? min(a.bildschirmbreite, 2560) : a.bildschirmbreite))), .init(name: "q", value: "88"), .init(name: "fm", value: "jpg"), .init(name: "fit", value: "max")]
        let datei = try ablegen(try await hole(gross.url!, dienst: "Unsplash"), id: b.id, endung: "jpg")
        // Unsplash verlangt die Meldung jeder Verwendung.
        _ = try? await hole(b.links.download_location, ["Authorization": "Client-ID \(zugang.unsplashSchluessel ?? "")"], dienst: "Unsplash")
        var fertig = Bild(id: b.id, herkunft: .unsplash, datei: datei, titel: b.user.name, zeile: "Unsplash", link: Self.mitHerkunft(b.links.html), motiv: motiv.isEmpty ? nil : motiv)
        fertig.profil = Self.mitHerkunft(b.user.links.html)
        return fertig
    }

    public static func mitHerkunft(_ url: URL) -> URL {
        url.appending(queryItems: [.init(name: "utm_source", value: "immich-wall"), .init(name: "utm_medium", value: "referral")])
    }
}

extension Kirchenjahr {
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
#endif

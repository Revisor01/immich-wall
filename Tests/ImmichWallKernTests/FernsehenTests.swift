import CoreGraphics
import Foundation
import Testing
@testable import ImmichWallKern

@Test func monatSpaltenweise() throws {
    let d = Data(#"{"id":["a","b","c"],"isFavorite":[false,true,false],"isImage":[true,false,false],"ratio":[0.75,1.7778,null],"duration":[null,9500,"0:01:02.500"],"city":["Büsum",null,null],"fileCreatedAt":["2024-07-14T23:30:00.000Z","2024-07-02T08:00:00.000Z","2024-07-01T08:00:00.000Z"],"localOffsetHours":[2,0,-3.5]}"#.utf8)
    let f = try Quellen.stapel(d)
    #expect(f.map(\.id) == ["a", "b", "c"])
    #expect(f.map(\.istVideo) == [false, true, true])
    #expect(f.map(\.favorit) == [false, true, false])
    #expect(f.map(\.dauer) == [nil, 9.5, 62.5])
    #expect(f.map(\.verhaeltnis) == [0.75, 1.7778, 1.5])
    #expect(f.map(\.ort) == ["Büsum", nil, nil])
    // Kurz vor Mitternacht in Weltzeit ist hier schon der nächste Tag.
    #expect(f.map(\.zeit) == ["2024-07-15T01:30:00", "2024-07-02T08:00:00", "2024-07-01T04:30:00"])
}

@Test func seitenweise() throws {
    let d = Data(#"{"assets":{"count":1,"nextPage":"3","items":[{"id":"x","type":"VIDEO","isFavorite":true,"width":1080,"height":1920,"duration":"0:00:09.000","localDateTime":"2020-01-02T03:04:05.000Z","exifInfo":{"city":"Heide","country":"Germany"}}]}}"#.utf8)
    let s = try Quellen.seite(d)
    #expect(s.naechste == 3)
    #expect(s.fotos.first?.istVideo == true && s.fotos.first?.favorit == true)
    #expect(s.fotos.first?.dauer == 9 && s.fotos.first?.ort == "Heide" && s.fotos.first?.zeit == "2020-01-02T03:04:05")
    #expect(s.fotos.first?.verhaeltnis == 0.5625)
    #expect(try Quellen.seite(Data(#"{"assets":{"items":[],"nextPage":null}}"#.utf8)) == Seite(fotos: [], naechste: nil))
}

@Test func dauerAlsText() {
    #expect(Foto.dauertext(9.4) == "0:09")
    #expect(Foto.dauertext(62.5) == "1:03")
    #expect(Foto.dauertext(3723) == "1:02:03")
}

@Test func monatsname() {
    let m = Monat(id: "2024-07-01", anzahl: 3)
    #expect(m.jahr == 2024 && m.nummer == 7 && m.name == "Juli 2024" && m.kurz == "Juli")
}

@Test func suchfelder() {
    var s = Suchfrage()
    #expect(s.leer && s.felder.isEmpty)
    s.jahr = 2020; s.favoriten = true; s.art = .videos
    #expect(s.felder["type"] as? String == "VIDEO")
    #expect(s.felder["isFavorite"] as? Bool == true)
    #expect(s.felder["takenAfter"] != nil && s.felder["takenBefore"] != nil)
}

@Test func fotodetails() throws {
    let d = try Quellen.details(Data(#"{"isFavorite":true,"originalFileName":"IMG_1.JPG","localDateTime":"2024-07-14T12:00:00.000Z","width":4000,"height":3000,"exifInfo":{"make":"Canon","model":"Canon EOS R6","city":"Büsum","country":"Germany","description":"","fNumber":2.8,"focalLength":35,"iso":100,"exposureTime":"1/250","fileSizeInByte":null},"people":[{"name":"Anna"},{"name":""},{"name":"Anna"}]}"#.utf8))
    #expect(d.favorit && d.kamera == "Canon EOS R6" && d.ort == "Büsum, \(Ort.landname("Germany"))" && d.beschreibung == nil)
    #expect(d.aufnahme?.hasPrefix("35 mm  ·  ƒ/2") == true && d.aufnahme?.hasSuffix("1/250 s  ·  ISO 100") == true)
    #expect(d.masse == "4000 × 3000" && d.personen == ["Anna"])
}

@Test func orteSortiert() throws {
    let o = try Quellen.orte(Data(#"[{"id":"2","exifInfo":{"city":"Wesselburen","country":"Germany"}},{"id":"1","exifInfo":{"city":"Büsum","country":"Germany"}},{"id":"3","exifInfo":{"city":null,"country":null}}]"#.utf8))
    #expect(o.map(\.name) == ["Büsum", "Wesselburen"] && o.map(\.bild) == ["1", "2"])
}

@Test func ruhezeit() {
    let t = Date(timeIntervalSince1970: 1000)
    #expect(!Ruhe.faellig(letzte: t, jetzt: t + 59, nach: 60, gesperrt: false))
    #expect(Ruhe.faellig(letzte: t, jetzt: t + 60, nach: 60, gesperrt: false))
    #expect(!Ruhe.faellig(letzte: t, jetzt: t + 60, nach: 60, gesperrt: true))
    #expect(!Ruhe.faellig(letzte: t, jetzt: t + 9999, nach: 0, gesperrt: false))
}

@Test func wandern() {
    #expect(Wandern.versatz(0) == .zero && Wandern.versatz(8) == .zero)
    #expect(Wandern.versatz(1).width == 12 && abs(Wandern.versatz(1).height - 4.8) < 0.001 && Wandern.versatz(-7) == Wandern.versatz(1))
    #expect((0..<8).allSatisfy { abs(Wandern.versatz($0).width) <= 12 && abs(Wandern.versatz($0).height) <= 12 })
}

@Test func sprungziele() {
    let id = "4bb5fa60-4c46-4d3c-9f43-0a1e4e7e6d11"
    #expect(Sprungziel(URL(string: "immichwall://wandbild")!) == .wandbild)
    #expect(Sprungziel(URL(string: "immichwall://foto/\(id)")!) == .foto(id))
    #expect(Sprungziel(Sprungziel.foto(id).url) == .foto(id))
    // Die Kennung landet in einer Adresse, deshalb nur echte.
    #expect(Sprungziel(URL(string: "immichwall://foto/..%2Fusers")!) == nil)
    #expect(Sprungziel(URL(string: "https://wandbild")!) == nil)
}

@Test func fernsehenLiestAltes() throws {
    let f = try JSONDecoder().decode(Fernsehen.self, from: Data(#"{"sekunden":1,"regal":"quatsch"}"#.utf8))
    #expect(f.sekunden == 5 && f.regal == .rueckblick && f.ruhezeit == 60)
    #expect(try JSONDecoder().decode(Fernsehen.self, from: JSONEncoder().encode(Fernsehen())) == Fernsehen())
    #expect(Schaerfe.automatisch.groesse(vierK: false) == "preview" && Schaerfe.automatisch.groesse(vierK: true) == "fullsize")
    #expect(Schaerfe.voll.groesse(vierK: false) == "fullsize" && Schaerfe.vorschau.groesse(vierK: true) == "preview")
}

@Test func uhrGegenueber() {
    #expect(Beschriftung.Ecke.untenLinks.uhr == .obenRechts && Beschriftung.Ecke.obenRechts.uhr == .obenLinks)
}

@Test func ortInDerSuche() {
    var e = Einstellungen()
    e.motivwahl = .zufall
    #expect(Quellen.suche(e)["city"] == nil)
    e.ort = "Büsum"
    #expect(Quellen.suche(e)["city"] as? String == "Büsum")
    #expect(Profil(name: "x", aus: e).angewandt(auf: Einstellungen()).ort == "Büsum")
}

@Test func bildschirmfotosFallenWeg() {
    #expect(Quellen.bildschirmfoto("Screenshot_2024.jpg") && Quellen.bildschirmfoto("IMG_1.PNG") && Quellen.bildschirmfoto("Bildschirmfoto 1.jpeg"))
    #expect(!Quellen.bildschirmfoto("IMG_1.HEIC") && !Quellen.bildschirmfoto(nil))
}

/// Antwortet wie Immich beim Anmelden und merkt sich die Anfragen.
private final class Anmeldeserver: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var wege: [String] = []
    nonisolated(unsafe) static var rechte: [String] = []
    override class func canInit(with _: URLRequest) -> Bool { true }
    override class func canonicalRequest(for r: URLRequest) -> URLRequest { r }
    override func stopLoading() {}
    override func startLoading() {
        var koerper = Data()
        if let s = request.httpBodyStream {
            s.open()
            var puffer = [UInt8](repeating: 0, count: 4096)
            while case let n = s.read(&puffer, maxLength: 4096), n > 0 { koerper.append(contentsOf: puffer[0..<n]) }
        }
        let k = (try? JSONSerialization.jsonObject(with: koerper)) as? [String: Any] ?? [:], weg = request.url!.path, marke = request.value(forHTTPHeaderField: "Authorization")
        Self.wege.append(weg)
        let (status, text): (Int, String) = switch weg {
        case "/api/auth/login" where k.values.contains { $0 as? String == "richtig" }: (201, #"{"accessToken":"m"}"#)
        case "/api/api-keys" where marke == "Bearer m": (201, #"{"secret":"neu","apiKey":{}}"#)
        case "/api/auth/logout" where marke == "Bearer m": (200, "{}")
        default: (401, "{}")
        }
        if weg == "/api/api-keys" { Self.rechte = k["permissions"] as? [String] ?? [] }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Test func anmeldenLegtEigenenSchluesselAn() async throws {
    let c = URLSessionConfiguration.ephemeral
    c.protocolClasses = [Anmeldeserver.self]
    let netz = URLSession(configuration: c), adresse = URL(string: "https://foto.example")!, wort = "richtig"
    let z = try await Quellen.anmelden(adresse, mail: " a@b.de ", passwort: wort, geraet: "TV", netz: netz)
    #expect(z == Zugang(immichURL: adresse, immichSchluessel: "neu"))
    #expect(Anmeldeserver.wege == ["/api/auth/login", "/api/api-keys", "/api/auth/logout"])
    #expect(Anmeldeserver.rechte == Quellen.rechte)
    await #expect(throws: Fehler("E-Mail-Adresse oder Passwort stimmen nicht.", status: 401)) {
        _ = try await Quellen.anmelden(adresse, mail: "a@b.de", passwort: String(wort.dropLast()), geraet: "TV", netz: netz)
    }
}

@Test func laenderAufDeutsch() {
    #expect(Ort.landname("Norway", sprache: "de") == "Norwegen" && Ort.landname("Norway", sprache: "en") == "Norway")
    #expect(Ort.landname("Atlantis", sprache: "de") == "Atlantis")
}

@Test func schriftenFuerAppleTV() {
    var s = Styling.vorlage(.plakat)
    s.ersatzschriften()
    #expect(s.titelSchrift == "HelveticaNeue-CondensedBlack" && s.textSchrift == "HelveticaNeue-CondensedBold" && s.titelGroesse == 62)
    var h = Styling.vorlage(.handschrift)
    h.ersatzschriften()
    #expect(h.titelSchrift == "SavoyeLetPlain" && h.titelGroesse == 152.5)
}

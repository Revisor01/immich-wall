import CoreGraphics
import Foundation
import Testing
@testable import ImmichWallKern

@Test func felderDeckenDieGanzeFlaeche() {
    for g in [CGSize(width: 1728, height: 1117), CGSize(width: 1080, height: 1920), CGSize(width: 241, height: 151)] {
        for felder in [Uebergang.lamellen(g), Uebergang.mosaik(g)] {
            #expect(abs(felder.reduce(0) { $0 + $1.flaeche.width * $1.flaeche.height } - g.width * g.height) < 0.001)
            #expect(felder.reduce(CGRect.null) { $0.union($1.flaeche) } == CGRect(origin: .zero, size: g))
            #expect(felder.allSatisfy { (0...1).contains($0.verzug) && $0.flaeche.width >= 1 && $0.flaeche.height >= 1 })
        }
    }
    #expect(Uebergang.lamellen(CGSize(width: 1400, height: 900)).map(\.verzug).last == 1)
    #expect(Uebergang.mosaik(CGSize(width: 1200, height: 800)).count == 96)
    #expect(Uebergang.mosaik(.zero).isEmpty)
}

@Test func zufallTrifftAlleUndBleibtJeBildGleich() {
    let laut = Set((0..<500).map { Uebergang.zufaellig.gewaehlt(saat: "bild\($0).jpg", bewegungReduzieren: false) })
    #expect(laut == Set(Uebergang.allCases).subtracting([.ohne, .zufaellig]))
    #expect(Uebergang.zufaellig.gewaehlt(saat: "a", bewegungReduzieren: false) == Uebergang.zufaellig.gewaehlt(saat: "a", bewegungReduzieren: false))
    let leise = Set((0..<500).map { Uebergang.zufaellig.gewaehlt(saat: "bild\($0).jpg", bewegungReduzieren: true) })
    #expect(leise == [.ueberblenden, .schwarz, .scharfstellen])
}

@Test func bewegungReduzierenErsetztNurBewegtes() {
    #expect(Uebergang.kreis.gewaehlt(saat: "", bewegungReduzieren: true) == .ueberblenden)
    #expect(Uebergang.kreis.gewaehlt(saat: "", bewegungReduzieren: false) == .kreis)
    #expect(Uebergang.schwarz.gewaehlt(saat: "", bewegungReduzieren: true) == .schwarz)
    #expect(Uebergang.ohne.gewaehlt(saat: "", bewegungReduzieren: true) == .ohne)
}

@Test func alterSchalterBleibtGueltig() throws {
    func l(_ s: String) throws -> Uebergang { try JSONDecoder().decode(Einstellungen.self, from: Data(s.utf8)).uebergang }
    #expect(try l("{}") == .ueberblenden)
    #expect(try l(#"{"ueberblenden":true}"#) == .ueberblenden)
    #expect(try l(#"{"ueberblenden":false}"#) == .ohne)
    #expect(try l(#"{"ueberblenden":false,"uebergang":"wischen"}"#) == .wischen)
    #expect(try l(#"{"uebergang":"gibtesnicht"}"#) == .ueberblenden)
}

private func bild(_ id: String, _ pfad: String, _ h: Herkunft = .ordner) -> Bild { Bild(id: id, herkunft: h, datei: URL(fileURLWithPath: pfad), titel: id, zeile: "") }

@Test func unlesbarerEintragNimmtDenRestNichtMit() throws {
    var s = Stand()
    s.verlauf = [bild("1", "/a.jpg"), bild("2", "/b.jpg")]; s.gesperrt = ["x"]; s.stelle = 1; s.gemerkt = ["a.jpg": Gemerkt(bild: bild("1", "/a.jpg"))]
    #expect(try JSONDecoder().decode(Stand.self, from: JSONEncoder().encode(s)) == s)
    let fremd = String(decoding: try JSONEncoder().encode(s), as: UTF8.self).replacingOccurrences(of: #""id":"2""#, with: #""id":7"#)
    let n = try JSONDecoder().decode(Stand.self, from: Data(fremd.utf8))
    #expect(n.verlauf.map(\.id) == ["1"])
    #expect(n.gesperrt == ["x"])
    #expect(n.gemerkt?.keys.sorted() == ["a.jpg"])
}

@Test func gleicheNamenBleibenGetrennt() {
    let a = bild("/2023/IMG_1.jpg", "/2023/IMG_1.jpg"), b = bild("/2024/IMG_1.jpg", "/2024/IMG_1.jpg")
    #expect(Rahmen.vorsatz(a.datei) != Rahmen.vorsatz(b.datei))
    var s = Stand()
    #expect(s.merkname(b) == "IMG_1.jpg")
    s.gemerkt = ["IMG_1.jpg": Gemerkt(bild: a)]
    #expect(s.merkname(a) == "IMG_1.jpg")
    #expect(s.merkname(b) == nil)
    #expect(Stand.freierName("IMG_1.jpg") { ["IMG_1.jpg", "IMG_1 2.jpg"].contains($0) } == "IMG_1 3.jpg")
    #expect(Stand.freierName("neu.jpg") { _ in false } == "neu.jpg")
}

@Test func schluesselGehtNichtAnFremdeServer() {
    func r(_ u: String, _ m: String = "POST", schluessel: Bool = true) -> URLRequest {
        var x = URLRequest(url: URL(string: u)!); x.httpMethod = m
        if schluessel { x.setValue("s", forHTTPHeaderField: "x-api-key") }
        return x
    }
    let alt = r("https://fotos.example.org/api/x")
    #expect(Umleitung.erlaubt(alt, r("https://fotos.example.org/immich/api/x")))
    #expect(!Umleitung.erlaubt(alt, r("https://login.example.org/")))
    #expect(!Umleitung.erlaubt(alt, r("http://fotos.example.org/api/x")))
    #expect(!Umleitung.erlaubt(alt, r("https://fotos.example.org/api/x", "GET")))
    #expect(Umleitung.erlaubt(r("http://fotos.example.org/api/x"), r("https://fotos.example.org/api/x")))
    #expect(Umleitung.erlaubt(r("https://a.org", "GET", schluessel: false), r("https://b.org", "GET", schluessel: false)))
}

@Test func einDefektesFotoStoertNicht() async throws {
    let gut = try await Quellen.zugleich(["1", "kaputt", "2", "unpassend"]) { x in
        if x == "kaputt" { throw Fehler("Das geladene Bild ist beschädigt.") }
        return x == "unpassend" ? nil : bild(x, "/\(x).jpg")
    }
    #expect(Set(gut.map(\.id)) == ["1", "2"])
    await #expect(throws: Fehler("Kein Internet.")) { try await Quellen.zugleich(["1", "2"]) { _ in throw Fehler("Kein Internet.") } }
}

@Test func zugangWirdErsetztUndBleibtPrivat() throws {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("zugang.env")
    defer { try? FileManager.default.removeItem(at: u.deletingLastPathComponent()) }
    for s in ["eins", "zwei"] {
        let z = Zugang(immichURL: URL(string: "https://fotos.example.org"), immichSchluessel: s)
        try z.sichern(u)
        #expect(Zugang.lesen(u) == z)
        #expect(try FileManager.default.attributesOfItem(atPath: u.path)[.posixPermissions] as? Int == 0o600)
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: u.deletingLastPathComponent().path) == ["zugang.env"])
    try Zugang().sichern(u)
    #expect(!FileManager.default.fileExists(atPath: u.path))
}

@Suite(.serialized) struct Zeitzone {
    @Test func kalenderFolgtDerZeitzone() {
        let vorher = NSTimeZone.default
        defer { NSTimeZone.default = vorher }
        NSTimeZone.default = TimeZone(identifier: "Asia/Tokyo")!
        #expect(Kirchenjahr.kalender.timeZone.identifier == "Asia/Tokyo")
    }
}

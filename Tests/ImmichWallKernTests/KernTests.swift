import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import ImmichWallKern

private func tag(_ j: Int, _ m: Int, _ t: Int, _ h: Int = 12) -> Date { Kirchenjahr.kalender.date(from: DateComponents(year: j, month: m, day: t, hour: h))! }

@Test func osternUndAdvent() {
    #expect(Kirchenjahr.ostersonntag(2027) == tag(2027, 3, 28, 0))
    #expect(Kirchenjahr.ostersonntag(2038) == tag(2038, 4, 25, 0))
    #expect(Kirchenjahr.ersterAdvent(2026) == tag(2026, 11, 29, 0))
    #expect(Kirchenjahr.ersterAdvent(2023) == tag(2023, 12, 3, 0))
}

/// Vergleich mit der geprüften Tabelle, wenn REFERENZ auf eine Datei „JJJJ-MM-TT zeit“ zeigt.
@Test func jederTagWieInDerReferenz() throws {
    guard let pfad = ProcessInfo.processInfo.environment["REFERENZ"] else { return }
    let zeilen = try String(contentsOfFile: pfad, encoding: .utf8).split(separator: "\n")
    #expect(zeilen.count > 18000)
    var falsch: [String] = []
    for z in zeilen {
        let t = z.split(separator: " "), d = t[0].split(separator: "-").compactMap { Int($0) }
        if Kirchenjahr.zeit(tag(d[0], d[1], d[2])).rawValue != t[1] { falsch.append(String(z)) }
    }
    #expect(falsch == [])
}

@Test func feiertage() {
    #expect(Kirchenjahr.heute(tag(2026, 12, 29)).titel == "Weihnachtszeit")
    #expect(Kirchenjahr.heute(tag(2023, 12, 24)).titel == "Heiligabend")
    #expect(Kirchenjahr.heute(tag(2027, 3, 26)).titel == "Karfreitag")
    #expect(Kirchenjahr.heute(tag(2027, 3, 26)).farbe == .schwarz)
    #expect(Kirchenjahr.heute(tag(2027, 10, 3)).titel == "Erntedank")
    #expect(Kirchenjahr.heute(tag(2026, 11, 22)).titel == "Ewigkeitssonntag")
}

@Test func jedesMotivHatEineUebersetzung() {
    let alle = Set(Zeit.allCases.flatMap(\.motive) + (0..<366).flatMap { Kirchenjahr.heute(tag(2027, 1, 1 + $0)).festmotive })
    #expect(alle.filter { Kirchenjahr.englisch[$0] == nil }.isEmpty)
    #expect(Kirchenjahr.suchwort("Büsum") == "Büsum")
}

@Test func motivwahl() {
    var e = Einstellungen()
    e.eigeneWoerter = ["Nordsee"]
    let karfreitag = Kirchenjahr.heute(tag(2027, 3, 26))
    #expect(e.motive(heute: karfreitag) == ["Steinkreuz", "Dunkle Wolken"])
    e.feiertage = false
    #expect(e.motive(heute: karfreitag) == Zeit.passion.motive)
    e.zeitMotive["passion"] = ["Moor"]
    #expect(e.motive(heute: karfreitag) == ["Moor"])
    e.motivwahl = .beides
    #expect(e.motive(heute: karfreitag) == ["Moor", "Nordsee"])
    e.motivwahl = .eigene
    #expect(e.motive(heute: karfreitag) == ["Nordsee"])
}

@Test func alteEinstellungenBleibenLesbar() throws {
    let e = try JSONDecoder().decode(Einstellungen.self, from: Data(#"{"takt":"stunde","unbekannt":1,"helligkeit":"quatsch"}"#.utf8))
    #expect(e.takt == .stunde)
    #expect(e.helligkeit == .alle)
    #expect(e.menschen == .ohne && e.format == .quer)
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)) == e)
}

@Test func takt() {
    let d = tag(2026, 12, 29, 12)
    #expect(Takt.dreiStunden.naechster(nach: d) == tag(2026, 12, 29, 15))
    #expect(Takt.taeglich.naechster(nach: d) == tag(2026, 12, 30, 5))
    #expect(Takt.vonHand.naechster(nach: d) == nil)
}

@Test func zugangAusSecrets() {
    let z = Zugang.aus("# Kommentar\nexport IMMICH_URL=\"https://foto.example\" # hier\nIMMICH_API_KEY='a b'\nexport UNSPLASH_ACCESS_KEY=xyz # neu\n")
    #expect(z.immichURL?.absoluteString == "https://foto.example")
    #expect(z.immichSchluessel == "a b")
    #expect(z.unsplashSchluessel == "xyz")
    #expect(Zugang.aus("IMMICH_API_KEY=\n").immichSchluessel == nil)
}

private func flaeche(_ grau: CGFloat) -> CGImage {
    let c = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    c.setFillColor(gray: grau, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
    return c.makeImage()!
}

@Test func helligkeitTrenntHellUndDunkel() {
    let dunkel = Pruefung.helligkeit(flaeche(0.1)), hell = Pruefung.helligkeit(flaeche(0.9))
    #expect(abs(dunkel - 0.1) < 0.02)
    #expect(abs(hell - 0.9) < 0.02)
    #expect(Helligkeit.dunkel.passt(dunkel, systemDunkel: false) && !Helligkeit.dunkel.passt(hell, systemDunkel: false))
    #expect(Helligkeit.wieSystem.passt(dunkel, systemDunkel: true) && !Helligkeit.wieSystem.passt(dunkel, systemDunkel: false))
}

@Test func nurQuerformatInGuterGroesse() {
    func b(_ w: Int?, _ h: Int?) -> ImmichBild { ImmichBild(id: "x", width: w, height: h, originalFileName: nil, localDateTime: nil, exifInfo: nil) }
    #expect(Quellen.eignet(b(5184, 3456), mindestbreite: 3840))
    #expect(!Quellen.eignet(b(3456, 5184), mindestbreite: 3840))
    #expect(!Quellen.eignet(b(1600, 900), mindestbreite: 3840))
    #expect(!Quellen.eignet(b(12000, 2000), mindestbreite: 3840))
    #expect(!Quellen.eignet(b(nil, nil), mindestbreite: 2560))
}

@Test func formatFilter() {
    func b(_ w: Int, _ h: Int) -> ImmichBild { ImmichBild(id: "x", width: w, height: h, originalFileName: nil, localDateTime: nil, exifInfo: nil) }
    #expect(Quellen.eignet(b(3024, 4032), mindestbreite: 3840, passt: Bildformat.hoch.passt))
    #expect(!Quellen.eignet(b(4032, 3024), mindestbreite: 3840, passt: Bildformat.hoch.passt))
    #expect(!Quellen.eignet(b(900, 1600), mindestbreite: 3840, passt: Bildformat.hoch.passt))
    #expect(Quellen.eignet(b(3024, 4032), mindestbreite: 3840, passt: Bildformat.beide.passt) && Quellen.eignet(b(4032, 3024), mindestbreite: 3840, passt: Bildformat.beide.passt))
    #expect(!Quellen.eignet(b(12000, 2000), mindestbreite: 3840, passt: Bildformat.beide.passt))
}

@Test func personenFilter() {
    var e = Einstellungen()
    e.personen = [AlbumWahl(id: "a", name: "Anna"), AlbumWahl(id: "b", name: "Ben")]
    #expect(Quellen.suche(e)["personIds"] == nil)
    e.motivwahl = .personen
    #expect(e.motive(heute: Kirchenjahr.heute()).isEmpty)
    #expect(Set((0..<100).map { _ in Quellen.suche(e)["personIds"] as? [String] }) == [["a"], ["b"]])
    e.personenZusammen = true
    #expect(Quellen.suche(e)["personIds"] as? [String] == ["a", "b"])
    e.personen.append(AlbumWahl(id: "a2", name: "Anna"))
    #expect(Set((0..<100).map { _ in Quellen.suche(e)["personIds"] as? [String] }) == [["a", "b"], ["a2", "b"]])
    #expect(e.personenNamen == ["Anna", "Ben"])
    e.gemerkte = true; e.ordnerAn = true; e.ordner = "/tmp"; e.immich = false
    #expect(Quellen.aktive(e) == [.immich])
    e.personen = []
    #expect(Quellen.aktive(e).isEmpty)
    e.motivwahl = .eigene
    #expect(Quellen.aktive(e) == [.unsplash, .ordner, .gemerkt])
}

@Test func fruehererSchalterOhneMenschen() throws {
    func l(_ s: String) throws -> Menschen { try JSONDecoder().decode(Einstellungen.self, from: Data(s.utf8)).menschen }
    #expect(try l(#"{"ohneMenschen":false}"#) == .egal)
    #expect(try l(#"{"ohneMenschen":true}"#) == .ohne)
}

@Test func fruehererPersonenfilterWirdZurAuswahl() throws {
    func l(_ s: String) throws -> Einstellungen { try JSONDecoder().decode(Einstellungen.self, from: Data(s.utf8)) }
    let e = try l(#"{"motivwahl":"eigene","menschen":"bestimmte","personen":[{"id":"a","name":"Anna"}]}"#)
    #expect(e.motivwahl == .personen && e.personen.map(\.id) == ["a"])
    #expect(try l(#"{"motivwahl":"eigene","menschen":"bestimmte"}"#).motivwahl == .eigene)
    #expect(try l(#"{"motivwahl":"eigene","menschen":"egal","personen":[{"id":"a","name":"Anna"}]}"#).motivwahl == .eigene)
}

@Test func frueheresAlbumWirdZurAuswahl() throws {
    func l(_ s: String) throws -> Motivwahl { try JSONDecoder().decode(Einstellungen.self, from: Data(s.utf8)).motivwahl }
    let album = #""alben":[{"id":"x","name":"Norwegen"}]"#
    #expect(try l("{\"albumNachMotiv\":false,\(album)}") == .alben)
    #expect(try l("{\"albumNachMotiv\":true,\(album)}") == .kirchenjahr)
    #expect(try l(#"{"albumNachMotiv":false,"alben":[]}"#) == .kirchenjahr)
    var e = Einstellungen(); e.alben = [AlbumWahl(id: "x", name: "Norwegen")]
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)) == e)
}

@Test func immerNurEineAuswahl() {
    var e = Einstellungen()
    e.alben = [AlbumWahl(id: "x", name: "Norwegen")]; e.personen = [AlbumWahl(id: "a", name: "Anna")]; e.gemerkte = true
    func felder(_ w: Motivwahl) -> [String?] { e.motivwahl = w; let f = Quellen.suche(e); return [(f["albumIds"] as? [String])?.first, (f["personIds"] as? [String])?.first] }
    #expect(felder(.kirchenjahr) == [nil, nil] && Quellen.aktive(e) == [.unsplash, .immich, .gemerkt])
    #expect(felder(.alben) == ["x", nil] && Quellen.aktive(e) == [.immich])
    #expect(felder(.personen) == [nil, "a"] && Quellen.aktive(e) == [.immich])
    #expect(felder(.zufall) == [nil, nil] && Quellen.aktive(e) == [.immich])
}

/// Echte Fotos quer durch die Mediathek: LIVE=<Ordner>.
@Test func echterZufall() async throws {
    guard let ordner = ProcessInfo.processInfo.environment["LIVE"] else { return }
    let ziel = URL(fileURLWithPath: ordner)
    var e = Einstellungen(); e.motivwahl = .zufall; e.menschen = .egal
    let a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 6016, meiden: [], gemerktOrdner: ziel)
    let b = try #require(try await Quellen(zugang: .lesen(), ablage: ziel).neue(a).first)
    #expect(b.herkunft == .immich && b.motiv == nil)
    print("LIVE Zufall \(b.titel) | \(b.zeile)")
}

@Test(arguments: [(Motivwahl.personen, "Es ist noch keine Person gewählt."), (.alben, "Es ist noch kein Album gewählt."), (.sammlungen, "Es ist noch keine Sammlung gewählt.")])
func ohneGewaehltesKommtEinHinweis(_ wahl: Motivwahl, _ text: String) async throws {
    var e = Einstellungen(); e.motivwahl = wahl
    let ordner = FileManager.default.temporaryDirectory
    let a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 3840, meiden: [], gemerktOrdner: ordner)
    await #expect(throws: Fehler(String.LocalizationValue(text))) { try await Quellen(zugang: .lesen(), ablage: ordner).neue(a) }
}

@Test func hochformatWirdEingepasst() throws {
    #expect(Rahmen.noetig(bild: (3024, 4032), schirm: CGSize(width: 1470, height: 956)))
    #expect(!Rahmen.noetig(bild: (4032, 3024), schirm: CGSize(width: 1470, height: 956)))
    #expect(!Rahmen.noetig(bild: (3024, 4032), schirm: CGSize(width: 1080, height: 1920)))
    let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: ordner) }
    let c = CGContext(data: nil, width: 300, height: 400, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
    let quelle = ordner.appendingPathComponent("a.png"), ziel = ordner.appendingPathComponent("r/a.jpg")
    let z = try #require(CGImageDestinationCreateWithURL(quelle as CFURL, "public.png" as CFString, 1, nil))
    CGImageDestinationAddImage(z, c.makeImage()!, nil); #expect(CGImageDestinationFinalize(z))
    try Rahmen.bauen(quelle, schirm: CGSize(width: 1600, height: 1000), ziel: ziel)
    #expect(try #require(Pruefung.masse(ziel)) == (1600, 1000))
    let fertig = try #require(Pruefung.bild(Data(contentsOf: ziel), kante: 1600))
    #expect(Pruefung.helligkeit(try #require(fertig.cropping(to: CGRect(x: 500, y: 50, width: 600, height: 900)))) > 0.97)
    #expect(Pruefung.helligkeit(try #require(fertig.cropping(to: CGRect(x: 0, y: 0, width: 200, height: 1000)))) < 0.85)
}

@Test func unsplashKommtZuletzt() {
    var e = Einstellungen()
    e.gemerkte = true
    #expect((0..<50).allSatisfy { _ in Quellen.reihenfolge(e).last == .unsplash })
    e.unsplashNurErsatz = false
    #expect(Set((0..<200).map { _ in Quellen.reihenfolge(e)[0] }) == [.unsplash, .immich, .gemerkt])
    e = Einstellungen(); e.immich = false
    #expect(Quellen.reihenfolge(e) == [.unsplash])
}

@Test func sammlungenUndQuellen() {
    var e = Einstellungen()
    e.immich = false; e.ordnerAn = true
    #expect(Quellen.aktive(e) == [.unsplash])
    e.ordner = "/tmp"
    #expect(Quellen.aktive(e) == [.unsplash, .ordner])
}

@Test func leereFlaecheZeigtNiemanden() { #expect(!Pruefung.zeigtMenschen(flaeche(0.5))) }

@Test func angabenUnterDemFoto() {
    var b = Bild(id: "x", herkunft: .immich, datei: URL(fileURLWithPath: "/x"), titel: "Foto", zeile: "", angaben: Angaben(album: "Norwegen", tag: "18. August 2023", ort: "Evje"))
    var w = Beschriftung()
    #expect(w.auswahl(b) == b.angaben)
    w.album = false
    #expect(w.auswahl(b) == Angaben(album: nil, tag: "18. August 2023", ort: "Evje"))
    w.datum = false; w.ort = false
    #expect(w.auswahl(b) == nil)
    w = Beschriftung(); w.an = false
    #expect(w.auswahl(b) == nil)
    b.herkunft = .unsplash; b.motiv = "Winterwald"; w.an = true
    #expect(w.auswahl(b) == nil)
    w.unsplash = true
    #expect(w.auswahl(b) == Angaben(album: "Winterwald", tag: nil, ort: "Foto: Foto"))
    #expect(Quellen.tag("2005-10-08T12:00:00.000Z", sprache: "de") == "8. Oktober 2005")
    #expect(Quellen.tag("2005-10-08T12:00:00.000Z", sprache: "en") == "8 Oktober 2005")
    #expect(Quellen.tag("2005-13-08") == nil && Quellen.tag(nil) == nil)
    func a(_ n: String, _ z: Int) -> Album { Album(id: n, albumName: n, assetCount: z) }
    #expect(Quellen.albumname([a("Alles", 900), a("Sichten – 2005 Kursfahrt", 20)]) == "2005 Kursfahrt")
    #expect(Quellen.albumname([]) == nil)
}

@Test func stylingZeilen() {
    let voll = Angaben(album: "Norwegen", tag: "18. August 2023", ort: "Evje")
    #expect(Styling.vorlage(.plakat).zeilen(voll) == .init(zahl: "18", oben: "August 2023", titel: "Norwegen", unten: "Evje"))
    #expect(Styling.vorlage(.magazin).zeilen(voll) == .init(zahl: nil, oben: nil, titel: "Norwegen", unten: "18. August 2023  ·  Evje"))
    #expect(Styling.vorlage(.magazin).zeilen(Angaben(album: nil, tag: "18. August 2023", ort: "Evje")) == .init(zahl: nil, oben: nil, titel: "18. August 2023", unten: "Evje"))
    #expect(Styling.vorlage(.plakat).zeilen(Angaben(album: nil, tag: nil, ort: "Evje")) == .init(zahl: nil, oben: nil, titel: "Evje", unten: nil))
    var s = Styling()
    s.titel = "Damals in {ort}"; s.unten = "{jahr} · Hallo"
    #expect(s.zeilen(voll) == .init(zahl: nil, oben: nil, titel: "Damals in Evje", unten: "2023  ·  Hallo"))
}

@Test func stylingSpeichernUndFarbe() throws {
    var b = Beschriftung(); b.stil = .eigen; b.eigenes.farbe = "#FF8000"; b.eigenes.farbeAutomatisch = false
    #expect(try JSONDecoder().decode(Beschriftung.self, from: JSONEncoder().encode(b)) == b)
    let alt = try JSONDecoder().decode(Beschriftung.self, from: Data(#"{"stil":"fein","eigenes":{"linie":true}}"#.utf8))
    #expect(alt.stil == .fein && alt.eigenes.linie && alt.eigenes.titel == "{album}" && alt.styling == .vorlage(.fein))
    let f = try #require(Styling.rgb("#FF8000"))
    #expect(f.0 == 1 && abs(f.1 - 128.0 / 255) < 0.001 && f.2 == 0)
    #expect(Styling.rgb("rot") == nil)
}

@Test func alterVerlaufOhneAngabenBleibtLesbar() throws {
    let alt = Data(#"{"id":"x","herkunft":"immich","datei":"file:///tmp/x.jpg","titel":"Dein Foto","zeile":"Immich"}"#.utf8)
    #expect(try JSONDecoder().decode(Bild.self, from: alt).angaben == nil)
}

@Test func gemerkteBehaltenIhreAngaben() async throws {
    let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: ordner) }
    let c = CGContext(data: nil, width: 160, height: 90, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    let datei = ordner.appendingPathComponent("abc.png")
    let ziel = try #require(CGImageDestinationCreateWithURL(datei as CFURL, "public.png" as CFString, 1, nil))
    CGImageDestinationAddImage(ziel, c.makeImage()!, nil)
    #expect(CGImageDestinationFinalize(ziel))
    let original = Bild(id: "abc", herkunft: .immich, datei: URL(fileURLWithPath: "/alt/abc.png"), titel: "Evje", zeile: "Immich", angaben: Angaben(album: "Norwegen", tag: nil, ort: nil))
    var e = Einstellungen()
    e.unsplash = false; e.immich = false; e.gemerkte = true
    let a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 100, meiden: [], gemerktOrdner: ordner, gemerkt: ["abc.png": original])
    let b = try await Quellen(zugang: .aus(""), ablage: ordner).neue(a)[0]
    #expect(b.herkunft == .gemerkt && b.immichId == "abc" && b.titel == "Evje")
    #expect(b.datei.lastPathComponent == "abc.png")
    #expect(Beschriftung().auswahl(b)?.album == "Norwegen")
}

/// Setzt an einem Foto den Favoriten und nimmt ihn zurück: FAVORIT=<Kennung>, die noch keiner ist.
@Test func favoritHinUndZurueck() async throws {
    guard let id = ProcessInfo.processInfo.environment["FAVORIT"] else { return }
    let q = Quellen(zugang: .lesen(), ablage: FileManager.default.temporaryDirectory)
    #expect(try await q.favorit(id, true))
    #expect(try await !q.favorit(id, true))
    #expect(try await q.favorit(id, false))
    #expect(try await !q.favorit(id, false))
}

/// Probe an einem echten Foto mit angeschnittener Person: MENSCH=<Datei>.
@Test func angeschnittenerMenschWirdErkannt() throws {
    guard let pfad = ProcessInfo.processInfo.environment["MENSCH"] else { return }
    #expect(Pruefung.zeigtMenschen(try #require(Pruefung.bild(Data(contentsOf: URL(fileURLWithPath: pfad))))))
}

/// Echte Abfragen, nur mit LIVE=<Ordner>; die Bilder landen dort zum Ansehen.
@Test(arguments: [Herkunft.unsplash, .immich])
func echteQuelle(_ q: Herkunft) async throws {
    guard let ordner = ProcessInfo.processInfo.environment["LIVE"] else { return }
    let ziel = URL(fileURLWithPath: ordner)
    let quellen = Quellen(zugang: .lesen(), ablage: ziel)
    var a = Auswahl(einstellungen: Einstellungen(), heute: Kirchenjahr.heute(), systemDunkel: true, bildschirmbreite: 6016, meiden: [], gemerktOrdner: ziel)
    for motiv in q == .immich ? ["Sonnenaufgang am Meer", "Verschneite Kirche", "Feuer", "Feuer", "Steinkreuz", "Steinkreuz", "Wind im Gras", "Wind im Gras", "Sommerwiese", "Sternenhimmel", "Winterwald", "Kornfeld"] : ["Sternenhimmel"] {
        let beginn = Date()
        do {
            let b = q == .immich ? try await quellen.vonImmich(motiv, a)[0] : try await quellen.vonUnsplash(motiv, a)[0]
            let (w, h) = try #require(Pruefung.masse(b.datei))
            #expect(w > h && w >= 2560)
            a.meiden.insert(b.id)
            print("LIVE \(q.rawValue) | \(motiv) | \(w)x\(h) | \(String(format: "%.1f", Date().timeIntervalSince(beginn))) s | \(b.titel) | \(b.zeile)")
        } catch let e as Fehler { print("LIVE \(q.rawValue) | \(motiv) | \(e.text) | \(String(format: "%.1f", Date().timeIntervalSince(beginn))) s") }
    }
}

/// Echte Fotos bestimmter Personen im Hochformat: PERSONEN=<Kennung,Kennung> und LIVE=<Ordner>.
@Test(arguments: [false, true])
func echtePersonen(_ zusammen: Bool) async throws {
    let u = ProcessInfo.processInfo.environment
    guard let ordner = u["LIVE"], let ids = u["PERSONEN"]?.split(separator: ",") else { return }
    let ziel = URL(fileURLWithPath: ordner)
    let quellen = Quellen(zugang: .lesen(), ablage: ziel)
    #expect(try await quellen.personen().contains { $0.id == ids[0] })
    var e = Einstellungen()
    e.motivwahl = .personen; e.format = .hoch; e.personenZusammen = zusammen; e.personen = ids.map { AlbumWahl(id: String($0), name: "Person") }
    let b = try await quellen.vonImmich("", Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 6016, meiden: [], gemerktOrdner: ziel))[0]
    let (w, h) = try #require(Pruefung.masse(b.datei))
    #expect(h > w)
    let beginn = Date()
    try Rahmen.bauen(b.datei, schirm: CGSize(width: 2940, height: 1912), ziel: ziel.appendingPathComponent("rahmen-\(zusammen).jpg"))
    print("LIVE Personen zusammen=\(zusammen) \(w)x\(h) Rahmen \(String(format: "%.2f", Date().timeIntervalSince(beginn))) s")
}

@Test func gestreckteBilderPassenAneinander() throws {
    let links = CGRect(x: 0, y: 0, width: 160, height: 100), rechts = CGRect(x: 160, y: 20, width: 200, height: 80)
    let g = Rahmen.gesamt([links, rechts])
    #expect(g == CGRect(x: 0, y: 0, width: 360, height: 100))
    #expect(Rahmen.gesamt([CGRect(x: -200, y: 0, width: 200, height: 80), links]) == CGRect(x: -200, y: 0, width: 360, height: 100))
    #expect(Rahmen.ausschnitt(rechts, in: g, skala: 2) == CGRect(x: 320, y: 40, width: 400, height: 160))
    #expect(Rahmen.kante((4000, 1000), fuellt: CGSize(width: 360, height: 100)) == 400)

    // Links schwarz, rechts weiß, Grenze genau an der Naht.
    let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: ordner) }
    let c = CGContext(data: nil, width: 720, height: 200, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 320, y: 0, width: 400, height: 200))
    let quelle = ordner.appendingPathComponent("a.png")
    let z = try #require(CGImageDestinationCreateWithURL(quelle as CFURL, "public.png" as CFString, 1, nil))
    CGImageDestinationAddImage(z, c.makeImage()!, nil); #expect(CGImageDestinationFinalize(z))
    for (schirm, hell) in [(links, 0.0), (rechts, 1.0)] {
        let ziel = ordner.appendingPathComponent("\(hell).jpg"), teil = Rahmen.ausschnitt(schirm, in: g, skala: 2)
        try Rahmen.bauen(quelle, schirm: CGSize(width: 720, height: 200), ausschnitt: teil, ziel: ziel)
        #expect(try #require(Pruefung.masse(ziel)) == (Int(teil.width), Int(teil.height)))
        #expect(abs(Pruefung.helligkeit(try #require(Pruefung.bild(Data(contentsOf: ziel)))) - hell) < 0.02)
    }
}

@Test func gestrecktNimmtNurBreites() {
    var e = Einstellungen(); e.format = .hoch
    var a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 3840, meiden: [], gemerktOrdner: URL(fileURLWithPath: "/tmp"))
    #expect(a.passt(3000, 4000) && !a.passt(4000, 3000) && !a.passt(12000, 2000))
    a.gestreckt = true
    #expect(!a.passt(3000, 4000) && a.passt(4000, 3000) && a.passt(12000, 2000) && a.quer)
}

@Test func zugangBleibtPrivat() throws {
    let datei = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "/neu/zugang.env")
    defer { try? FileManager.default.removeItem(at: datei.deletingLastPathComponent().deletingLastPathComponent()) }
    #expect(Zugang.lesen(datei) == Zugang())
    let z = Zugang(immichURL: URL(string: "https://foto.example"), immichSchluessel: try Zugang.schluessel(" a-1_b\n"), unsplashSchluessel: nil)
    try z.sichern(datei)
    #expect(Zugang.lesen(datei) == z && z.hatImmich && !z.hatUnsplash)
    #expect(try FileManager.default.attributesOfItem(atPath: datei.path)[.posixPermissions] as? Int == 0o600)
    #expect(throws: Fehler.self) { try Zugang.schluessel("a\nIMMICH_URL=x") }
    try Zugang().sichern(datei)
    #expect(!FileManager.default.fileExists(atPath: datei.path))
}

@Test func adresseWieAusDemBrowser() {
    func a(_ s: String) -> String? { Zugang.adresse(s)?.absoluteString }
    #expect(a("foto.example") == "https://foto.example")
    #expect(a(" https://foto.example/photos?x=1 ") == "https://foto.example")
    #expect(a("https://foto.example/api/") == "https://foto.example")
    #expect(a("192.168.1.5:2283") == "http://192.168.1.5:2283")
    #expect(a("http://nas.local:2283/") == "http://nas.local:2283")
    #expect(a("") == nil && a("ftp://x") == nil)
}

@Test func sammlungenAusEingaben() throws {
    #expect(Sammlung.kennung("https://unsplash.com/collections/1234/meer") == "1234")
    #expect(Sammlung.kennung("unsplash.com/collections/nMVOgbTb4rw?x=1") == "nMVOgbTb4rw")
    #expect(Sammlung.kennung("162468") == "162468" && Sammlung.kennung("Nebel") == nil && Sammlung.kennung("lost places") == nil)
    // Früher ein Textfeld.
    let e = try JSONDecoder().decode(Einstellungen.self, from: Data(#"{"sammlungen":"https://unsplash.com/collections/1234/meer, abcD"}"#.utf8))
    #expect(e.sammlungen.map(\.id) == ["1234", "abcD"])
    #expect(try JSONDecoder().decode(Einstellungen.self, from: Data(#"{"sammlungen":""}"#.utf8)).sammlungen.isEmpty)
}

@Test func sammlungenFragenNurUnsplash() {
    var e = Einstellungen(); e.motivwahl = .sammlungen; e.gemerkte = true
    var aus = Sammlung(id: "2", name: "B"); aus.an = false
    e.sammlungen = [Sammlung(id: "1", name: "A"), aus, Sammlung(id: "3", name: "C")]
    #expect(Quellen.aktive(e) == [.unsplash])
    var a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 3840, meiden: [], gemerktOrdner: URL(fileURLWithPath: "/tmp"))
    // Unsplash erlaubt Sammlung und Suchwort nicht in einer Abfrage.
    #expect(Quellen.frage("", a)["collections"] == "1,3" && Quellen.frage("", a)["query"] == nil)
    a.einstellungen.motivwahl = .kirchenjahr
    #expect(Quellen.frage("Wüste", a)["query"] == "desert landscape" && Quellen.frage("Wüste", a)["collections"] == nil)
    e.sammlungen = [aus]
    #expect(Quellen.aktive(e).isEmpty)
}

@Test(arguments: 1...9)
func rasterFuelltDieFlaeche(_ n: Int) {
    let flaeche = CGSize(width: 2560, height: 1664)
    for v in [Array(repeating: 1.5, count: n), Array(repeating: 0.75, count: n), (0..<n).map { $0 % 2 == 0 ? 1.5 : 0.75 }] {
        let z = Raster.zellen(v, in: flaeche)
        #expect(z.count == n)
        #expect(abs(z.reduce(0) { $0 + $1.width * $1.height } - 2560 * 1664) < 1)
        #expect(z.allSatisfy { $0.minX > -0.01 && $0.minY > -0.01 && $0.maxX < 2560.01 && $0.maxY < 1664.01 })
        for i in 0..<n { for j in 0..<i { let s = z[i].intersection(z[j]); #expect(s.isNull || s.width * s.height < 1) } }
        #expect(abs(z[0].minX) < 0.01 && abs(z[0].maxY - 1664) < 0.01)
        // Ab zwei Bildern bleibt von jedem mindestens gut die Hälfte sichtbar.
        if n > 1 { for (r, w) in zip(z, v) { let q = r.width / r.height / w; #expect(min(q, 1 / q) > 0.5) } }
    }
    let mitFugen = Raster.zellen(Array(repeating: 1.5, count: n), in: flaeche, fuge: 10)
    #expect(mitFugen.allSatisfy { $0.maxX < 2560.01 && $0.minY > -0.01 })
}

@Test func vierGleicheErgebenZweiMalZwei() {
    let z = Raster.zellen([1.5, 1.5, 1.5, 1.5], in: CGSize(width: 1600, height: 900))
    #expect(z.allSatisfy { abs($0.width - 800) < 0.01 && abs($0.height - 450) < 0.01 })
}

@Test func rasterBildUndEintrag() throws {
    let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: ordner) }
    let dateien = try (0..<2).map { i -> URL in
        let c = CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        c.setFillColor(gray: CGFloat(i), alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        let u = ordner.appendingPathComponent("\(i).png"), z = try #require(CGImageDestinationCreateWithURL(u as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(z, c.makeImage()!, nil); #expect(CGImageDestinationFinalize(z))
        return u
    }
    let ziel = ordner.appendingPathComponent("r/x.jpg")
    try Raster.bauen(dateien, schirm: CGSize(width: 200, height: 100), fugen: false, ziel: ziel)
    let b = try #require(Pruefung.bild(Data(contentsOf: ziel)))
    #expect(Pruefung.helligkeit(try #require(b.cropping(to: CGRect(x: 0, y: 0, width: 95, height: 100)))) < 0.02)
    #expect(Pruefung.helligkeit(try #require(b.cropping(to: CGRect(x: 105, y: 0, width: 95, height: 100)))) > 0.98)

    func bild(_ id: String, _ album: String, _ tag: String) -> Bild { Bild(id: id, herkunft: .immich, datei: dateien[0], titel: id, zeile: "", angaben: Angaben(album: album, tag: tag, ort: nil)) }
    var h = bild("1", "Norwegen", "1. Mai 2020"); h.teile = [bild("2", "Norwegen", "2. Mai 2020")]; h.weitere = [bild("3", "A", "x")]
    #expect(h.gemeinsameAngaben == Angaben(album: "Norwegen", tag: nil, ort: nil) && h.ueberall.map(\.id) == ["1", "2", "3"])
    h.ersetzen("1", durch: bild("9", "B", "y"))
    #expect(h.ueberall.map(\.id) == ["9", "2", "3"])
    h.aendern("3") { $0.titel = "neu" }
    #expect(h.weitere?[0].titel == "neu" && h.allein.ueberall.count == 1)
}

/// Neun verschiedene Fotos auf einmal: LIVE=<Ordner>.
@Test func echtesRaster() async throws {
    guard let ordner = ProcessInfo.processInfo.environment["LIVE"] else { return }
    let ziel = URL(fileURLWithPath: ordner)
    var e = Einstellungen(); e.motivwahl = .zufall; e.menschen = .egal; e.format = .beide
    var a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: false, bildschirmbreite: 2560, meiden: [], gemerktOrdner: ziel)
    a.raster = 9
    let beginn = Date(), b = try await Quellen(zugang: .lesen(), ablage: ziel).neue(a, anzahl: 9), geladen = Date()
    #expect(Set(b.map(\.id)).count == 9)
    try Raster.bauen(b.map(\.datei), schirm: CGSize(width: 2560, height: 1664), fugen: true, ziel: ziel.appendingPathComponent("raster.jpg"))
    print("LIVE Raster geladen in \(String(format: "%.1f", geladen.timeIntervalSince(beginn))) s, gebaut in \(String(format: "%.1f", Date().timeIntervalSince(geladen))) s")
}

@Test func weitereBilderBleibenImVerlauf() throws {
    var b = Bild(id: "1", herkunft: .immich, datei: URL(fileURLWithPath: "/a.jpg"), titel: "A", zeile: "Immich")
    b.weitere = [Bild(id: "2", herkunft: .immich, datei: URL(fileURLWithPath: "/b.jpg"), titel: "B", zeile: "Immich")]
    #expect(try JSONDecoder().decode(Bild.self, from: JSONEncoder().encode(b)).weitere?.map(\.id) == ["2"])
    #expect(b.alsGemerkt(URL(fileURLWithPath: "/c.jpg")).weitere == nil)
    var e = Einstellungen(); e.verteilung = .gestreckt; e.bewegung = .sanft; e.bewegungImAkku = true; e.ueberblenden = false
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)) == e)
}

@Test func kuerzelSindVorbelegt() throws {
    func l(_ s: String) throws -> [String: Kuerzel] { try JSONDecoder().decode(Einstellungen.self, from: Data(s.utf8)).kuerzel }
    #expect(try JSONDecoder().decode(Einstellungen.self, from: Data("{}".utf8)).ueberblenden)
    #expect(Einstellungen().kuerzel["weiter"]?.anzeige == "⌥⌘N")
    #expect(Set(Kuerzel.standard.values.map { "\($0.taste)-\($0.zusatz)" }).count == 4)
    #expect(try l(#"{"kuerzel":{}}"#) == Kuerzel.standard)
    #expect(try l(#"{"kuerzel":{"pause":{"taste":1,"zusatz":256,"anzeige":"⌘S"}}}"#).keys.sorted() == ["pause"])
    var e = Einstellungen(); e.kuerzel = [:]
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)).kuerzel.isEmpty)
}

@Test func eigenerAbstandUndCountdown() throws {
    let t = Date(timeIntervalSince1970: 1_000_000)
    var e = Einstellungen(); e.takt = .eigener; e.abstand = 45
    #expect(e.naechster(nach: t) == t.addingTimeInterval(45 * 60))
    e.abstandEinheit = .tage; e.abstand = 2
    #expect(e.naechster(nach: t) == t.addingTimeInterval(2 * 86400))
    e.abstandEinheit = .minuten; e.abstand = 0
    #expect(e.naechster(nach: t) == t.addingTimeInterval(60))
    e.countdown = true; e.abstand = 7
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)) == e)
    func c(_ s: Double) -> String { Countdown.text(bis: t.addingTimeInterval(s), jetzt: t, sprache: "de") }
    #expect([c(-5), c(0.4), c(59), c(60), c(2527), c(3541), c(8040), c(3 * 86400)] == ["0:00", "0:01", "0:59", "1 min", "43 min", "1:00 h", "2:14 h", "3 T"])
    #expect(Countdown.text(bis: t.addingTimeInterval(3 * 86400), jetzt: t, sprache: "en") == "3 d")
}

@Test func countdownRuhtBisSichDerTextAendert() throws {
    let t = Date(timeIntervalSince1970: 1_000_000)
    func n(_ s: Double) -> Double? { Countdown.wartezeit(bis: t.addingTimeInterval(s), jetzt: t) }
    #expect([n(2527), n(2520), n(60), n(30), n(29.5), n(0)] == [7, 60, 1, 1, 0.5, nil])
    for s in stride(from: 1.0, through: 9000, by: 37.5) {
        let w = try #require(n(s)), ziel = t.addingTimeInterval(s)
        #expect(Countdown.text(bis: ziel, jetzt: t) == Countdown.text(bis: ziel, jetzt: t.addingTimeInterval(w - 0.01)))
        #expect(Countdown.text(bis: ziel, jetzt: t) != Countdown.text(bis: ziel, jetzt: t.addingTimeInterval(w + 0.01)))
    }
}

@Test func platzhalterGeltenInBeidenSprachen() {
    var s = Styling(); s.titel = "{place}"; s.unten = "{date} · {jahr}"
    let z = s.zeilen(Angaben(album: nil, tag: "24. Dezember 2026", ort: "Büsum"))
    #expect(z.titel == "Büsum")
    #expect(z.unten == "24. Dezember 2026  ·  2026")
}

@Test func jederMotivnameHatEinenEnglischenText() throws {
    let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Resources/en.lproj/Localizable.strings")
    let texte = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: datei), format: nil) as? [String: String])
    #expect(Set(Kirchenjahr.englisch.keys).subtracting(texte.keys) == [])
}

@Test func ordnerZugriffBleibtErhaltenUndAlteStaendeLesbar() throws {
    #expect(try JSONDecoder().decode(Einstellungen.self, from: Data(#"{"ordner":"/Fotos","symbol":"hell"}"#.utf8)).ordnerZugriff == nil)
    var e = Einstellungen(); e.ordner = "/Fotos"; e.ordnerZugriff = Data([1, 2, 3])
    let neu = try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e))
    #expect(neu.ordner == "/Fotos")
    #expect(neu.ordnerZugriff == Data([1, 2, 3]))
}

@Test func profilBleibtImVerlaufUndFehltInAltenStaenden() throws {
    let alt = Data(#"{"id":"x","herkunft":"unsplash","datei":"file:///tmp/x.jpg","titel":"Ada","zeile":"Unsplash"}"#.utf8)
    var b = try JSONDecoder().decode(Bild.self, from: alt)
    #expect(b.profil == nil)
    b.profil = Quellen.mitHerkunft(URL(string: "https://unsplash.com/@ada")!)
    let neu = try JSONDecoder().decode(Bild.self, from: JSONEncoder().encode(b))
    #expect(neu.profil?.absoluteString == "https://unsplash.com/@ada?utm_source=immich-wall&utm_medium=referral")
}

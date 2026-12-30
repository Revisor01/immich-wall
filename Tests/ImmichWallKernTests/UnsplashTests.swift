#if UNSPLASH
import Foundation
import Testing
@testable import ImmichWallKern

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

@Test func profilBleibtImVerlaufUndFehltInAltenStaenden() throws {
    let alt = Data(#"{"id":"x","herkunft":"unsplash","datei":"file:///tmp/x.jpg","titel":"Ada","zeile":"Unsplash"}"#.utf8)
    var b = try JSONDecoder().decode(Bild.self, from: alt)
    #expect(b.profil == nil)
    b.profil = Quellen.mitHerkunft(URL(string: "https://unsplash.com/@ada")!)
    let neu = try JSONDecoder().decode(Bild.self, from: JSONEncoder().encode(b))
    #expect(neu.profil?.absoluteString == "https://unsplash.com/@ada?utm_source=immich-wall&utm_medium=referral")
}

@Test func leereSammlungenSagenEs() {
    #expect(Quellen.leer(.sammlungen).text == "Es ist noch keine Sammlung gewählt.")
}

@Test func schluesselBleibtInDerPrivatenFassung() throws {
    let datei = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".env")
    defer { try? FileManager.default.removeItem(at: datei) }
    let z = Zugang(unsplashSchluessel: "xyz")
    try z.sichern(datei)
    #expect(Zugang.lesen(datei) == z)
}

@Test func jedesMotivHatEineUebersetzung() {
    let alle = Set(Zeit.allCases.flatMap(\.motive) + (0..<366).flatMap { Kirchenjahr.heute(tag(2027, 1, 1 + $0)).festmotive })
    #expect(alle.filter { Kirchenjahr.englisch[$0] == nil }.isEmpty)
    #expect(Kirchenjahr.suchwort("Büsum") == "Büsum")
}
#endif

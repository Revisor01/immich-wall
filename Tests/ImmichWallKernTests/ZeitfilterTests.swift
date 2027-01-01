import Foundation
import Testing
@testable import ImmichWallKern

private let berlin: Calendar = { var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Berlin")!; return k }()
private func t(_ j: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date { berlin.date(from: DateComponents(year: j, month: m, day: d, hour: h))! }

@Test func jahreszeitNachAufnahmemonat() {
    let treffer = Jahreszeit.allCases.map { z in (1...12).filter { z.passt(String(format: "2024-%02d-15T10:00:00", $0)) } }
    #expect(treffer == [Array(1...12), [3, 4, 5], [6, 7, 8], [9, 10, 11], [1, 2, 12]])
    #expect(Jahreszeit.alle.passt(nil) && !Jahreszeit.sommer.passt(nil))
}

@Test func jahreAlsGrenzen() {
    #expect(Fenster.jahre(2024, 2024, kalender: berlin) == Fenster(ab: t(2024, 1, 1), bis: t(2025, 1, 1)))
    #expect(Fenster.jahre(2024, 2020, kalender: berlin) == Fenster(ab: t(2020, 1, 1), bis: t(2025, 1, 1)))
    #expect(Fenster.jahre(nil, 2020, kalender: berlin) == Fenster(ab: nil, bis: t(2021, 1, 1)))
    #expect(Fenster.jahre(nil, nil).frage.isEmpty)
    let f = Fenster.jahre(2024, 2024, kalender: berlin).frage as? [String: String]
    #expect(f == ["takenAfter": "2023-12-31T23:00:00.000Z", "takenBefore": "2024-12-31T22:59:59.999Z"])
}

@Test func jahrestagAuchUeberDenJahreswechsel() {
    #expect(Fenster.jahrestag(t(2027, 1, 1, 9), jahr: 2020, kalender: berlin) == Fenster(ab: t(2020, 1, 1), bis: t(2020, 1, 2)))
    #expect(Fenster.jahrestag(t(2027, 1, 1, 9), jahr: 2020, umkreis: 3, kalender: berlin) == Fenster(ab: t(2019, 12, 29), bis: t(2020, 1, 5)))
    #expect(Fenster.jahrestag(t(2028, 2, 29), jahr: 2027, kalender: berlin) == nil)
    #expect(Fenster.jahrestag(t(2028, 2, 29), jahr: 2024, kalender: berlin) == Fenster(ab: t(2024, 2, 29), bis: t(2024, 3, 1)))
}

@Test func rueckblickNimmtNurFruehereJahre() {
    var e = Einstellungen()
    #expect(Quellen.rueckblickJahre(e, heute: 2027) == Array(1997...2026))
    e.jahrVon = 2020; #expect(Quellen.rueckblickJahre(e, heute: 2027) == Array(2020...2026))
    e.jahrBis = 2018; #expect(Quellen.rueckblickJahre(e, heute: 2027) == [2018, 2019, 2020])
    e.jahrVon = 2027; e.jahrBis = nil; #expect(Quellen.rueckblickJahre(e, heute: 2027).isEmpty)
}

@Test func favoritenUndJahreStehenInDerFrage() {
    var e = Einstellungen(); e.motivwahl = .zufall
    #expect(Quellen.suche(e)["isFavorite"] == nil && Quellen.suche(e)["takenAfter"] == nil)
    e.nurFavoriten = true; e.jahrVon = 2024
    #expect(Quellen.suche(e)["isFavorite"] as? Bool == true)
    #expect(Quellen.suche(e)["takenAfter"] != nil && Quellen.suche(e)["takenBefore"] == nil)
}

@Test func abendsDunkelTagsHell() {
    #expect([6, 7, 18, 19].map { Tageslicht.abends(t(2027, 1, 1, $0), kalender: berlin) } == [true, false, false, true])
    #expect(Helligkeit.tageszeit.passt(0.2, systemDunkel: false, abends: true) && !Helligkeit.tageszeit.passt(0.2, systemDunkel: true, abends: false))
    #expect(Helligkeit.tageszeit.passt(0.7, systemDunkel: true, abends: false))
    #expect(Tageslicht.naechsterWechsel(nach: t(2027, 1, 1, 12), kalender: berlin) == t(2027, 1, 1, 19))
    #expect(Tageslicht.naechsterWechsel(nach: t(2027, 1, 1, 22), kalender: berlin) == t(2027, 1, 2, 7))
    let k = Calendar.current, mittags = k.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 17))!
    var e = Einstellungen(); e.takt = .sechsStunden
    #expect(e.naechster(nach: mittags) == mittags.addingTimeInterval(6 * 3600))
    e.helligkeit = .tageszeit; #expect(e.naechster(nach: mittags) == mittags.addingTimeInterval(2 * 3600))
    e.takt = .stunde; #expect(e.naechster(nach: mittags) == mittags.addingTimeInterval(3600))
    e.takt = .vonHand; #expect(e.naechster(nach: mittags) == nil)
}

@Test func profilAendertNurDieAuswahl() throws {
    var arbeit = Einstellungen()
    arbeit.motivwahl = .alben; arbeit.alben = [AlbumWahl(id: "a", name: "Meer")]; arbeit.nurFavoriten = true; arbeit.jahrVon = 2024; arbeit.takt = .taeglich
    let p = Profil(id: "p", name: "Arbeit", aus: arbeit)
    var e = Einstellungen(); e.takt = .stunde; e.raster = 4; e.profile = [p]
    let n = p.angewandt(auf: e)
    #expect(n.motivwahl == .alben && n.alben.map(\.id) == ["a"] && n.nurFavoriten && n.jahrVon == 2024)
    #expect(n.takt == .stunde && n.raster == 4 && n.profile == [p])
    #expect(try JSONDecoder().decode(Einstellungen.self, from: JSONEncoder().encode(e)) == e)
}

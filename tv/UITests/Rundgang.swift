import XCTest

/// Bedient die App wie mit der Fernbedienung, gegen den Server aus server.py auf Port 2283.
@MainActor
final class Rundgang: XCTestCase {
    private let app = XCUIApplication()
    private var tasten: XCUIRemote { .shared }
    private static let server = "http://127.0.0.1:2283"

    override func setUp() async throws { continueAfterFailure = false }

    private func starten(_ u: [String: String] = [:], angemeldet: Bool = true, sprache: String = "de") {
        app.launchArguments = ["-AppleLanguages", "(\(sprache))", "-AppleLocale", sprache == "de" ? "de_DE" : "en_US"]
        app.launchEnvironment = ["PROBE": "1", "PROBE_RUHEZEIT": "0"].merging(angemeldet ? ["PROBE_SERVER": Self.server] : [:]) { $1 }.merging(u) { $1 }
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }

    private func aufnehmen(_ name: String, nach s: Double = 1.5) {
        pausieren(s)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func pausieren(_ s: Double) { RunLoop.current.run(until: Date() + s) }

    private func warten(_ text: String, _ s: Double = 15, _ bis: () -> Bool) {
        let ende = Date() + s
        while !bis(), Date() < ende { pausieren(0.3) }
        XCTAssertTrue(bis(), text)
    }

    /// Geht in der Reiterleiste nach rechts, bis der Reiter den Fokus hat.
    private func reiter(_ name: String) {
        let t = app.tabBars.buttons[name]
        XCTAssertTrue(t.waitForExistence(timeout: 20), "Reiter \(name) fehlt")
        for _ in 0..<12 where !app.tabBars.buttons.allElementsBoundByIndex.contains(where: \.hasFocus) { tasten.press(.up); pausieren(0.5) }
        for _ in 0..<10 where !t.hasFocus { tasten.press(.right); pausieren(0.4) }
        XCTAssertTrue(t.hasFocus, "Reiter \(name) bekommt den Fokus nicht")
        pausieren(1)
    }

    private var fokus: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).element(boundBy: 0) }

    func testReiterUndBetrachter() {
        starten()
        XCTAssertTrue(element("starten").waitForExistence(timeout: 30))
        aufnehmen("01-start", nach: 4)
        reiter("Fotos")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        tasten.press(.down); pausieren(0.6); tasten.press(.right)
        aufnehmen("02-fotos", nach: 3)
        let foto = fokus.label
        XCTAssertTrue(foto.hasPrefix("Foto") || foto.hasPrefix("Video"), "Fokus liegt auf \(foto)")
        tasten.press(.select)
        XCTAssertTrue(element("betrachter").waitForExistence(timeout: 10))
        aufnehmen("03-betrachter", nach: 2)
        let erstes = element("betrachter").value as? String
        tasten.press(.right)
        warten("Blättern zeigt kein neues Foto") { self.element("betrachter").value as? String != erstes }
        tasten.press(.select)
        XCTAssertTrue(element("leiste.herz").waitForExistence(timeout: 5))
        aufnehmen("04-leiste")
        XCTAssertTrue(element("leiste.herz").hasFocus)
        let vorher = element("leiste.herz").label
        tasten.press(.select)
        warten("Herz wechselt nicht") { self.element("leiste.herz").label != vorher }
        tasten.press(.right); pausieren(0.5); tasten.press(.select)
        aufnehmen("05-infos", nach: 2)
        tasten.press(.menu); pausieren(1); tasten.press(.menu)
        warten("Menütaste schließt den Betrachter nicht") { !self.element("betrachter").exists }
        aufnehmen("06-zurueck")
        XCTAssertTrue(fokus.label.hasPrefix("Foto") || fokus.label.hasPrefix("Video"), "Nach dem Schließen liegt der Fokus auf \(fokus.label)")
        for _ in 0..<6 { tasten.press(.right); pausieren(0.3) }
        aufnehmen("07-jahre")
        for _ in 0..<5 { tasten.press(.down); pausieren(0.3) }
        tasten.press(.select)
        aufnehmen("08-sprung", nach: 2)
    }

    func testUebersichten() {
        starten()
        for (i, name) in ["Alben", "Personen", "Orte"].enumerated() {
            reiter(name)
            XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20), "\(name) leer")
            tasten.press(.down); pausieren(0.5)
            if name == "Alben" { tasten.press(.down); pausieren(0.5) }
            aufnehmen("1\(i)-\(name)", nach: 2)
            tasten.press(.select)
            XCTAssertTrue(element("alsWandbild").waitForExistence(timeout: 15), "\(name): Übersicht öffnet nicht")
            aufnehmen("1\(i)-\(name)-offen", nach: 2)
            tasten.press(.menu)
            warten("\(name): Menütaste führt nicht zurück") { !self.element("alsWandbild").exists }
            pausieren(1)
        }
        reiter("Favoriten")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        aufnehmen("14-favoriten", nach: 2)
        for t in [XCUIRemote.Button.down, .up] where !element("alsWandbild").hasFocus { tasten.press(t); pausieren(1) }
        XCTAssertTrue(element("alsWandbild").hasFocus)
        tasten.press(.select)
        XCTAssertTrue(element("wandbild").waitForExistence(timeout: 10))
        aufnehmen("15-favoriten-wandbild", nach: 5)
        tasten.press(.menu)
        warten("Wandbild schließt nicht") { !self.element("wandbild").exists }
        reiter("Suche")
        XCTAssertTrue(element("treffer").waitForExistence(timeout: 15))
        aufnehmen("16-suche", nach: 3)
        reiter("Einstellungen")
        aufnehmen("17-einstellungen", nach: 2)
        tasten.press(.down)
        for i in 0..<3 { for _ in 0..<9 { tasten.press(.down); pausieren(0.25) }; aufnehmen("18-einstellungen-\(i)") }
    }

    func testSucheMitText() {
        starten()
        reiter("Suche")
        tasten.press(.down); pausieren(1)
        app.typeText("an")
        warten("Keine Personen gefunden", 25) { self.app.staticTexts["Personen"].exists }
        aufnehmen("19-suche-text", nach: 3)
    }

    func testWandbild() {
        starten(["PROBE_EINSTELLUNGEN": #"{"sekunden":3600,"uhr":true}"#])
        XCTAssertTrue(element("starten").waitForExistence(timeout: 30))
        pausieren(1)
        for _ in 0..<4 where !element("starten").hasFocus { tasten.press(.down); pausieren(0.5) }
        tasten.press(.select)
        let w = element("wandbild")
        XCTAssertTrue(w.waitForExistence(timeout: 10))
        warten("Erstes Bild fehlt", 30) { (w.value as? String)?.isEmpty == false }
        aufnehmen("20-wandbild", nach: 3)
        let erstes = w.value as? String
        tasten.press(.right)
        warten("Rechts zeigt kein neues Bild", 30) { w.value as? String != erstes }
        aufnehmen("21-wandbild", nach: 3)
        tasten.press(.left)
        warten("Links führt nicht zurück", 30) { w.value as? String == erstes }
        pausieren(2)
        tasten.press(.select)
        XCTAssertTrue(element("leiste.pause").waitForExistence(timeout: 5))
        aufnehmen("22-wandbild-leiste", nach: 2)
        XCTAssertTrue(element("leiste.pause").hasFocus)
        for _ in 0..<3 { tasten.press(.right); pausieren(0.4) }
        tasten.press(.select)
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20), "Album öffnet nicht")
        aufnehmen("23-wandbild-album", nach: 2)
        tasten.press(.menu)
        warten("Zurück vom Album") { w.exists && !self.app.cells.firstMatch.exists }
        // Während des Überblendens nimmt tvOS keine Tasten an.
        pausieren(1.5)
        tasten.press(.menu)
        warten("Menütaste beendet das Wandbild nicht") { self.element("starten").exists && !w.exists }
    }

    func testRuhezeitFuehrtGenauZurueck() {
        starten(["PROBE_RUHEZEIT": "8", "PROBE_EINSTELLUNGEN": #"{"sekunden":5}"#])
        reiter("Fotos")
        tasten.press(.down); pausieren(0.5); tasten.press(.right); pausieren(0.5); tasten.press(.right); pausieren(0.5); tasten.press(.down); pausieren(1)
        let vorher = fokus.label
        XCTAssertFalse(vorher.isEmpty)
        XCTAssertTrue(element("wandbild").waitForExistence(timeout: 25), "Ruhezeit startet das Wandbild nicht")
        aufnehmen("30-ruhe", nach: 7)
        // Auswählen darf darunter kein Foto öffnen.
        tasten.press(.select)
        warten("Tastendruck beendet das Wandbild nicht") { !self.element("wandbild").exists }
        pausieren(1)
        XCTAssertFalse(element("betrachter").exists, "Der weckende Druck hat ein Foto geöffnet")
        XCTAssertEqual(fokus.label, vorher)
        aufnehmen("31-nach-ruhe", nach: 0)
    }

    func testFalscherSchluessel() {
        starten(["PROBE_ADRESSE": Self.server, "PROBE_SCHLUESSEL": "falsch"], angemeldet: false)
        let k = element("verbinden")
        XCTAssertTrue(k.waitForExistence(timeout: 30))
        aufnehmen("40-anmeldung")
        for _ in 0..<6 where !k.hasFocus { tasten.press(.down); pausieren(0.5) }
        XCTAssertTrue(k.hasFocus)
        tasten.press(.select)
        XCTAssertTrue(app.staticTexts["Immich lehnt den Zugang ab."].waitForExistence(timeout: 15))
        aufnehmen("41-anmeldung-fehler")
    }

    func testServerNichtErreichbar() {
        starten(["PROBE_SERVER": "http://127.0.0.1:9"])
        reiter("Fotos")
        XCTAssertTrue(app.buttons["Noch einmal versuchen"].waitForExistence(timeout: 30))
        aufnehmen("42-kein-server")
    }

    func testGleichWandbildUndRaster() {
        starten(["PROBE_EINSTELLUNGEN": #"{"beimOeffnen":true,"sekunden":3600,"wand":{"motivwahl":"rueckblick","format":"beide","raster":5,"mindestbreite":1200,"menschen":"egal","bewegung":"aus"}}"#])
        let w = element("wandbild")
        XCTAssertTrue(w.waitForExistence(timeout: 20), "Öffnet nicht gleich das Wandbild")
        aufnehmen("24-raster", nach: 12)
    }

    func testEnglisch() {
        starten(sprache: "en")
        XCTAssertTrue(element("starten").waitForExistence(timeout: 30))
        XCTAssertEqual(element("starten").label, "Start")
        reiter("Photos")
        XCTAssertTrue(app.staticTexts["December 2026"].waitForExistence(timeout: 20))
        aufnehmen("50-englisch", nach: 2)
    }

    func testVideo() async throws {
        // Der Server hat nur ein Video, wenn ihm jemand eines gibt.
        var r = URLRequest(url: URL(string: Self.server + "/api/assets/video")!)
        r.setValue("probe", forHTTPHeaderField: "x-api-key")
        let (_, a) = try await URLSession.shared.data(for: r)
        try XCTSkipIf((a as? HTTPURLResponse)?.statusCode != 200, "Kein Video auf dem Server")
        starten()
        reiter("Fotos")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        for t in [XCUIRemote.Button.down, .down, .right, .right] { tasten.press(t); pausieren(0.7) }
        for _ in 0..<3 where !fokus.label.hasPrefix("Video") { tasten.press(.right); pausieren(0.7) }
        XCTAssertTrue(fokus.label.hasPrefix("Video"), fokus.label)
        tasten.press(.select)
        XCTAssertTrue(element("betrachter").waitForExistence(timeout: 10))
        aufnehmen("60-video", nach: 2)
        tasten.press(.select)
        warten("Video startet nicht") { !self.element("betrachter").exists }
        aufnehmen("61-video-laeuft", nach: 2)
        // Nach dem Ende geht es von selbst zurück.
        warten("Nach dem Video geht es nicht zurück", 20) { self.element("betrachter").exists }
    }
}

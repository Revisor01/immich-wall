import AppKit
import IOKit.ps
import ServiceManagement
import SwiftUI
import ImmichWallKern

@MainActor
final class Modell: ObservableObject {
    @Published var einstellungen: Einstellungen { didSet { if einstellungen != oldValue { geaendert(oldValue) } } }
    /// Bildauswahl des laufenden Fokus; die eigenen Einstellungen bleiben darunter unberührt.
    @Published var fokus: String? { didSet { if fokus != oldValue { UserDefaults.standard.set(fokus, forKey: "fokus"); weckerStellen(); neueAuswahl() } } }
    /// Was gerade gilt: die Einstellungen, im Fokus mit dessen Bildauswahl.
    var wirksam: Einstellungen { fokusProfil?.angewandt(auf: einstellungen) ?? einstellungen }
    var fokusProfil: Profil? { fokus.flatMap { f in einstellungen.profile.first { $0.id == f } } }
    private var auswahlWartet = false

    @Published private(set) var stand: Stand { didSet { speichern(stand, "stand"); weckerStellen() } }
    @Published private(set) var laedt = false {
        didSet {
            leiste.laedt = laedt
            if !laedt, auswahlWartet { auswahlWartet = false; neueAuswahl() }
        }
    }
    @Published private(set) var meldung: String?
    @Published private(set) var vorschau: NSImage?
    /// Bildschirm, auf den sich Menü und Merken beziehen, wenn jeder ein anderes Bild zeigt.
    @Published var gewaehlt = 0 { didSet { if gewaehlt != oldValue { gewaehltesTeil = 0; vorschauLaden() } } }
    /// Bild im Raster, auf das sich Merken und Sperren beziehen.
    @Published var gewaehltesTeil = 0 { didSet { if gewaehltesTeil != oldValue { merkenPruefen() } } }
    /// Plätze im Raster als Anteile der Vorschau, Ursprung oben links.
    @Published private(set) var plaetze: [CGRect] = []
    @Published private(set) var flaeche = CGSize(width: 16, height: 9)
    @Published private(set) var schirmzahl = NSScreen.screens.count
    @Published private(set) var heute = Kirchenjahr.heute()
    @Published private(set) var alben: [Album]?
    @Published private(set) var albenMeldung: String?
    @Published private(set) var personen: [Person]?
    @Published private(set) var personenMeldung: String?
    @Published private(set) var gesichter: [String: NSImage] = [:]
    @Published private(set) var gemerktPfad: URL?

    @Published private(set) var zugang: Zugang
    private var quellen: Quellen
    private let ablage: URL
    let gemerktOrdner: URL
    private var offenerOrdner: URL?
    private var uhr: Timer?
    private var fruehestens = Date.distantPast
    private var inArbeit: Set<URL> = []
    private var rahmenOrdner: URL { ablage.appendingPathComponent("Rahmen") }
    private let tasten = Tastenkuerzel()
    private let schild = Schild()
    let leiste = Leiste()
    private var wecker: Timer?
    private let buehne = Buehne()
    private let blende = Blende()
    /// Kleine Fassung dessen, was auf jedem Bildschirm hängt.
    private var kleine: [NSImage?] = []

    init() {
        let fm = FileManager.default
        ablage = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Immich Wall/Bilder")
        gemerktOrdner = fm.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("Immich Wall")
        let z = Zugang.lesen()
        zugang = z
        quellen = Quellen(zugang: z, ablage: ablage)
        einstellungen = Self.laden("einstellungen") ?? .neu(immich: z.hatImmich)
        stand = Self.laden("stand") ?? Stand()
        fokus = UserDefaults.standard.string(forKey: "fokus")
    }

    /// Erst nach `ordnerOeffnen`: vorher sind Bilder aus dem gewählten Ordner für die App unsichtbar.
    private func verlaufPruefen() {
        let fm = FileManager.default
        var s = stand
        s.verlauf.removeAll { !$0.ueberall.allSatisfy { fm.fileExists(atPath: $0.datei.path) } }
        s.stelle = min(max(0, s.stelle), max(0, s.verlauf.count - 1))
        if s != stand { stand = s }
        // Nach Abbruch oder Beenden beim Laden bleiben Dateien übrig, die kein Eintrag mehr nennt.
        let bilder = s.verlauf.flatMap(\.ueberall), da = Set(bilder.map(\.datei.lastPathComponent)), rahmen = Set(bilder.map { Rahmen.vorsatz($0.datei) })
        func inhalt(_ o: URL) -> [URL] { (try? fm.contentsOfDirectory(at: o, includingPropertiesForKeys: [.isDirectoryKey])) ?? [] }
        for u in inhalt(ablage) where !u.hasDirectoryPath && !da.contains(u.lastPathComponent) { try? fm.removeItem(at: u) }
        for u in inhalt(rahmenOrdner) where !rahmen.contains(where: { u.lastPathComponent.hasPrefix($0) }) { try? fm.removeItem(at: u) }
    }

    func starten() {
        ordnerOeffnen()
        verlaufPruefen()
        vorschauLaden()
        kuerzelAnmelden()
        // Jede Minute nachsehen statt langer Uhr: übersteht Ruhezustand und Zeitumstellung.
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.nachsehen() } }
        t.tolerance = 20
        RunLoop.main.add(t, forMode: .common)
        uhr = t
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.schreibtischAngleichen() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.schirmeGeaendert() }
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.bewegen() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.objectWillChange.send(); self?.bewegen() }
        }
        angabenNachtragen()
        gemerkteNachtragen()
        fokusAbgleichen()
        schreibtischAngleichen()
        nachsehen()
        weckerStellen()
    }

    /// Genau zum nächsten Wechsel; die Minutenuhr fängt nur Ruhezustand und Zeitumstellung auf.
    private func weckerStellen() {
        let n = naechster.map { max($0, fruehestens) }
        leiste.pause = stand.pause
        leiste.ziel = einstellungen.countdown ? n : nil
        guard let n, uhr != nil else { wecker?.invalidate(); wecker = nil; return }
        if let w = wecker, w.isValid, w.fireDate == n { return }
        wecker?.invalidate()
        wecker = nil
        guard n > Date() else { return }
        let w = Timer(fire: n, interval: 0, repeats: false) { [weak self] _ in Task { @MainActor in self?.nachsehen() } }
        RunLoop.main.add(w, forMode: .common)
        wecker = w
    }

    /// Bilder aus früheren Fassungen haben noch keine Angaben.
    private func angabenNachtragen() {
        guard let h = haupt else { return }
        for b in h.ueberall where b.herkunft == .immich && b.angaben == nil {
            Task {
                guard let a = try? await quellen.angaben(b.id) else { return }
                aendern(b.id) { $0.angaben = a }
                beschriften()
            }
        }
    }

    func ordnerSetzen(_ url: URL) {
        do {
            let zugriff = try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess])
            var e = einstellungen
            e.ordner = url.path; e.ordnerZugriff = zugriff
            einstellungen = e
            ordnerOeffnen()
        } catch { meldung = error.localizedDescription }
    }

    private func ordnerOeffnen() {
        offenerOrdner?.stopAccessingSecurityScopedResource()
        offenerOrdner = nil
        guard let d = einstellungen.ordnerZugriff else { return }
        var veraltet = false
        guard let u = try? URL(resolvingBookmarkData: d, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &veraltet), u.startAccessingSecurityScopedResource() else { return }
        offenerOrdner = u
        if u.path != einstellungen.ordner { einstellungen.ordner = u.path }
        if veraltet, let neu = try? u.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess]) { einstellungen.ordnerZugriff = neu }
    }

    private func geaendert(_ alt: Einstellungen) {
        speichern(einstellungen, "einstellungen")
        weckerStellen()
        if einstellungen.kuerzel != alt.kuerzel { kuerzelAnmelden() }
        if einstellungen.verteilung != alt.verteilung { gewaehlt = 0; setzen(); vorschauLaden(); angleichen() } else if einstellungen.beschriftung != alt.beschriftung { beschriften() }
        if einstellungen.raster != alt.raster { rasterGeaendert() }
        if einstellungen.rasterFugen != alt.rasterFugen { setzen(); vorschauLaden() }
        if einstellungen.bewegung != alt.bewegung || einstellungen.bewegungImAkku != alt.bewegungImAkku { bewegen() }
    }

    private func schirmeGeaendert() {
        schirmzahl = NSScreen.screens.count
        if gewaehlt >= schirmzahl { gewaehlt = 0 }
        setzen()
        vorschauLaden()
        angleichen()
    }

    // MARK: Bildschirme

    var gestreckt: Bool { einstellungen.verteilung == .gestreckt && schirmzahl > 1 }
    var verschieden: Bool { einstellungen.verteilung == .verschieden && schirmzahl > 1 }
    private var gesamt: CGRect { Rahmen.gesamt(NSScreen.screens.map(\.frame)) }

    private func bild(_ schirm: Int) -> Bild? {
        guard let h = haupt else { return nil }
        guard verschieden, schirm > 0, let w = h.weitere, w.indices.contains(schirm - 1) else { return h }
        return w[schirm - 1]
    }

    /// Ändert ein Bild im Verlauf, auch das eines weiteren Bildschirms.
    private func aendern(_ id: String, _ tun: (inout Bild) -> Void) {
        var v = stand.verlauf
        for i in v.indices { v[i].aendern(id, tun) }
        stand.verlauf = v
    }

    private func beschriften() {
        let schirme = NSScreen.screens, ecke = einstellungen.beschriftung.ecke
        // Über alle gestreckt steht die Beschriftung einmal, ganz außen.
        let aussen = ecke.rechts ? schirme.max { $0.frame.maxX < $1.frame.maxX } : schirme.min { $0.frame.minX < $1.frame.minX }
        schild.zeigen(schirme.enumerated().map { i, s in
            (s, gestreckt && s != aussen ? nil : einstellungen.beschriftung.auswahl(bild(i)?.fuersSchild), kleine.indices.contains(i) ? kleine[i] : nil)
        }, wahl: einstellungen.beschriftung, weich: uebergang != .ohne)
    }

    // MARK: Bewegung

    /// Warum das Bild trotz Einstellung stillsteht.
    var bewegungRuht: String? {
        if einstellungen.bewegung == .aus { return nil }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return String(localized: "Ruht, weil in macOS „Bewegung reduzieren“ an ist.") }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return String(localized: "Ruht im Stromsparmodus.") }
        if !einstellungen.bewegungImAkku, Self.imAkku { return String(localized: "Ruht gerade, weil der Mac im Akkubetrieb läuft.") }
        return nil
    }

    private static var imAkku: Bool {
        guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return false }
        return IOPSGetProvidingPowerSourceType(i)?.takeUnretainedValue() as String? == kIOPMBatteryPowerKey
    }

    private func bewegen() {
        guard einstellungen.bewegung != .aus, haupt != nil else { buehne.schliessen(); return }
        let g = gesamt
        buehne.zeigen(NSScreen.screens.enumerated().map { i, s in
            guard let b = bild(i) else { return (s, nil) }
            let lage = CGRect(origin: .zero, size: s.frame.size)
            // Gestreckt bewegt sich das ganze Bild; ein Hochformat wäre dafür erst einzupassen und bleibt je Bildschirm.
            let ganz = gestreckt && b.alle.count == 1 && !(Pruefung.masse(b.datei).map { Rahmen.noetig(bild: $0, schirm: g.size) } ?? false)
            guard let datei = ganz ? b.datei : wand(b, s) else { return (s, nil) }
            return (s, Buehne.Szene(datei: datei, flaeche: ganz ? CGRect(x: g.minX - s.frame.minX, y: g.minY - s.frame.minY, width: g.width, height: g.height) : lage,
                                    skala: s.backingScaleFactor, zoom: gestreckt && !ganz ? 0 : einstellungen.bewegung.zoom, schwenk: !gestreckt))
        }, uebergang, laeuft: bewegungRuht == nil)
    }

    /// Aus dem Bild abgeleitet, damit alle Bildschirme denselben zeigen.
    private var uebergang: Uebergang { einstellungen.uebergang.gewaehlt(saat: haupt?.datei.lastPathComponent ?? "", bewegungReduzieren: Einblendung.bewegungReduzieren) }

    /// Bild im Menü: auf dem gewählten Bildschirm.
    var aktuelles: Bild? { bild(gewaehlt).map { $0.alle[min(gewaehltesTeil, $0.alle.count - 1)] } }
    private var haupt: Bild? { stand.verlauf.indices.contains(stand.stelle) ? stand.verlauf[stand.stelle] : nil }
    var kannZurueck: Bool { stand.stelle > 0 && !laedt }
    var naechster: Date? { stand.pause ? nil : wirksam.naechster(nach: stand.letzterWechsel ?? .distantPast) }

    var motiveHeute: [String] { wirksam.motive(heute: heute) }

    func nachsehen() {
        let neu = Kirchenjahr.heute()
        if neu != heute { heute = neu }
        if einstellungen.bewegung != .aus { bewegen() }
        guard !stand.pause, !laedt, bereit, Date() >= fruehestens, let n = naechster, n <= Date() else { return }
        holen()
    }

    /// Ohne Zugang und ohne Ordner gibt es nichts zu holen.
    var bereit: Bool {
        Quellen.aktive(wirksam).contains { q in
            switch q {
            case .immich: zugang.hatImmich
            case .unsplash: zugang.hatUnsplash
            case .ordner, .gemerkt: true
            }
        }
    }
    var eingerichtet: Bool { bereit || zugang.hatImmich || zugang.hatUnsplash }

    func weiter() {
        guard !laedt else { return }
        if stand.stelle < stand.verlauf.count - 1 { zeigen(stand.stelle + 1); leiste.zeigen(.vor) } else { holen() }
    }

    // MARK: Gesicherte Auswahl

    func auswahlSichern(_ name: String) { einstellungen.profile.append(Profil(name: name, aus: einstellungen)) }

    func auswahlLoeschen(_ id: String) {
        einstellungen.profile.removeAll { $0.id == id }
        if fokus == id { fokus = nil }
    }

    func anwenden(_ id: String) throws {
        guard let p = einstellungen.profile.first(where: { $0.id == id }) else { throw Fehler("Diese Bildauswahl gibt es nicht mehr.") }
        einstellungen = p.angewandt(auf: einstellungen)
        neueAuswahl()
    }

    /// Zeigt gleich ein Bild nach der neuen Auswahl; in der Pause bleibt das Bild stehen.
    private func neueAuswahl() {
        guard uhr != nil, !stand.pause, bereit else { return }
        if laedt { auswahlWartet = true } else { holen() }
    }

    /// Hat der Fokus gewechselt, während die App nicht lief, gilt der Stand von macOS.
    private func fokusAbgleichen() {
        Task { if let f = try? await BilderImFokus.current { fokus = f.auswahl?.id } else { fokus = nil } }
    }

    func zurueck() { if kannZurueck { zeigen(stand.stelle - 1); leiste.zeigen(.zurueck) } }
    func pauseUmschalten() { stand.pause.toggle(); if !stand.pause { leiste.zeigen(.weiter); nachsehen() } }

    func niewieder() {
        guard let b = aktuelles, !laedt else { return }
        // Gemerkte Bilder haben eine eigene Kennung, gesperrt ist auch das Original.
        stand.gesperrt.formUnion([b.id, b.ursprungId].compactMap { $0 })
        leiste.zeigen(.gesperrt)
        // Hängen mehrere Bilder, wird nur dieses eine ersetzt.
        if (haupt?.ueberall.count ?? 0) > 1 { ersetzen(b); return }
        stand.verlauf.remove(at: stand.stelle)
        stand.stelle = max(0, stand.verlauf.count - 1)
        holen(entsorgen: b)
    }

    func sperrenAufheben() { stand.gesperrt = [] }

    func merkenUmschalten() {
        guard let b = aktuelles else { return }
        do {
            if let p = gemerktPfad { try entmerken(b, p); leiste.zeigen(.herzWeg) } else {
                try FileManager.default.createDirectory(at: gemerktOrdner, withIntermediateDirectories: true)
                let name = Stand.freierName(b.datei.lastPathComponent) { FileManager.default.fileExists(atPath: gemerktOrdner.appendingPathComponent($0).path) }
                try FileManager.default.copyItem(at: b.datei, to: gemerktOrdner.appendingPathComponent(name))
                eintragen(b, name)
                leiste.zeigen(.herz)
            }
        } catch { leiste.zeigen(.fehler); meldung = String(localized: "Merken ging nicht: \(error.localizedDescription)") }
        merkenPruefen()
    }

    private func eintragen(_ b: Bild, _ name: String) {
        stand.gemerkt = (stand.gemerkt ?? [:]).merging([name: Gemerkt(bild: b.allein)]) { $1 }
        guard let id = b.immichId else { return }
        immichAuftrag { [weak self] in
            guard let self, try await quellen.favorit(id, true) else { return }
            if stand.gemerkt?[name] != nil { stand.gemerkt?[name]?.favoritGesetzt = true } else { verspaetet.insert(id) }
        }
    }

    private func entmerken(_ b: Bild, _ p: URL) throws {
        // Hängt gerade die gemerkte Datei selbst, braucht der Schreibtisch vorher eine eigene Kopie.
        if b.datei.standardizedFileURL == p.standardizedFileURL {
            try FileManager.default.createDirectory(at: ablage, withIntermediateDirectories: true)
            let kopie = ablage.appendingPathComponent(p.lastPathComponent)
            if !FileManager.default.fileExists(atPath: kopie.path) { try FileManager.default.copyItem(at: p, to: kopie) }
            aendern(b.id) { $0.datei = kopie }
            setzen()
        }
        try FileManager.default.trashItem(at: p, resultingItemURL: nil)
        guard let e = stand.gemerkt?.removeValue(forKey: p.lastPathComponent), let id = e.bild.immichId else { return }
        immichAuftrag { [weak self] in
            guard let self, verspaetet.remove(id) != nil || e.favoritGesetzt else { return }
            try await quellen.favorit(id, false)
        }
    }

    private var letzterAuftrag: Task<Void, Never>?
    /// Favoriten, die erst ankamen, als das Bild schon wieder entmerkt war.
    private var verspaetet: Set<String> = []

    /// Nacheinander, damit schnelles An und Aus in der richtigen Reihenfolge bei Immich ankommt.
    private func immichAuftrag(_ tun: @escaping @MainActor () async throws -> Void) {
        let davor = letzterAuftrag
        letzterAuftrag = Task {
            await davor?.value
            do { try await tun() } catch { meldung = String(localized: "Favorit in Immich nicht geändert: \(error.localizedDescription)") }
        }
    }

    /// Schon gemerkte Bilder aus früheren Fassungen bekommen Angaben und Favorit nachgetragen.
    private func gemerkteNachtragen() {
        for b in stand.verlauf where stand.gemerkt?[b.datei.lastPathComponent] == nil && FileManager.default.fileExists(atPath: gemerktOrdner.appendingPathComponent(b.datei.lastPathComponent).path) {
            eintragen(b, b.datei.lastPathComponent)
        }
    }

    private func merkenPruefen() {
        guard let b = aktuelles else { gemerktPfad = nil; return }
        gemerktPfad = stand.merkname(b).map { gemerktOrdner.appendingPathComponent($0) }.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
    }

    private var rasterWarten: Task<Void, Never>?

    /// Kurz warten, damit schnelles Umstellen nicht jede Zwischenstufe lädt.
    private func rasterGeaendert() {
        rasterWarten?.cancel()
        rasterWarten = Task {
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            angleichen()
        }
    }

    private var schirmeMitEigenen: Int { verschieden ? schirmzahl : 1 }

    /// Verteilt der Reihe nach; findet sich zu wenig, bleiben die hinteren Bildschirme beim Hauptbild.
    private func eintrag(_ bilder: [Bild], je: Int) -> Bild? {
        let gruppen = stride(from: 0, to: bilder.count, by: je).map { i -> Bild in
            var b = bilder[i].allein
            let rest = bilder[(i + 1)..<min(i + je, bilder.count)].map(\.allein)
            b.teile = rest.isEmpty ? nil : rest
            return b
        }
        guard var h = gruppen.first else { return nil }
        h.weitere = gruppen.count > 1 ? Array(gruppen.dropFirst()) : nil
        return h
    }

    /// Bringt das hängende Bild auf die gewählte Zahl von Bildern und Bildschirmen, ohne vorhandene zu tauschen.
    private func angleichen() {
        guard let h = haupt, bereit else { return }
        guard !laedt else { rasterGeaendert(); return }
        let je = einstellungen.bilderJeSchirm, soll = je * schirmeMitEigenen, da = h.ueberall
        // Beim Wechsel auf „überall gleich“ bleiben die übrigen Bilder liegen, falls es zurückgeht.
        if !verschieden, h.alle.count == je { return }
        if verschieden, h.alle.count == je, da.count >= soll { return }
        let vorhanden = Array((verschieden ? da : h.alle).prefix(soll))
        func fertig(_ bilder: [Bild]) {
            guard haupt?.id == h.id, let neu = eintrag(bilder, je: je) else { return }
            stand.verlauf[stand.stelle] = neu
            vorschauLaden()
            setzen()
            da.filter { x in !neu.ueberall.contains { $0.id == x.id } }.forEach { loeschen($0.allein) }
        }
        guard vorhanden.count < soll else { fertig(vorhanden); return }
        laedt = true
        meldung = nil
        var a = auswahl()
        a.gesperrt.formUnion(vorhanden.map(\.id))
        Task {
            defer { laedt = false }
            do {
                let mehr = try await quellen.neue(a, anzahl: soll - vorhanden.count)
                stand.gezeigt = (stand.gezeigt + mehr.map(\.id)).suffix(300)
                fertig(vorhanden + mehr)
            } catch { meldung = error.localizedDescription; leiste.zeigen(.fehler) }
        }
    }

    private func ersetzen(_ b: Bild) {
        laedt = true
        meldung = nil
        var a = auswahl()
        a.gesperrt.formUnion((haupt?.ueberall ?? []).map(\.id))
        Task {
            defer { laedt = false }
            do {
                guard let neu = try await quellen.neue(a).first, var h = haupt else { return }
                h.ersetzen(b.id, durch: neu)
                stand.gezeigt = (stand.gezeigt + [neu.id]).suffix(300)
                stand.verlauf[stand.stelle] = h
                vorschauLaden()
                setzen()
                leiste.zeigen(.vor)
                loeschen(b.allein)
            } catch { meldung = error.localizedDescription; leiste.zeigen(.fehler) }
        }
    }

    private func auswahl() -> Auswahl {
        let dunkel = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let schirme = NSScreen.screens
        let breite = gestreckt ? Int(gesamt.width * (schirme.map(\.backingScaleFactor).max() ?? 2)) : schirme.map { Int($0.frame.width * $0.backingScaleFactor) }.max() ?? 3840
        var a = Auswahl(einstellungen: wirksam, heute: heute, systemDunkel: dunkel, bildschirmbreite: breite,
                        meiden: stand.gesperrt.union(stand.gezeigt), gesperrt: stand.gesperrt, gemerktOrdner: gemerktOrdner, gemerkt: (stand.gemerkt ?? [:]).mapValues(\.bild))
        a.gestreckt = gestreckt
        a.raster = einstellungen.bilderJeSchirm
        return a
    }

    private func holen(entsorgen: Bild? = nil) {
        laedt = true
        meldung = nil
        let a = auswahl(), je = einstellungen.bilderJeSchirm, anzahl = je * schirmeMitEigenen
        Task {
            defer { laedt = false }
            do {
                let bilder = try await quellen.neue(a, anzahl: anzahl)
                guard let b = eintrag(bilder, je: je) else { return }
                stand.gezeigt = (stand.gezeigt + bilder.map(\.id)).suffix(300)
                stand.verlauf.append(b)
                zeigen(stand.verlauf.count - 1)
                leiste.zeigen(.vor)
                aufraeumen()
                if let entsorgen { loeschen(entsorgen) }
            } catch {
                meldung = error.localizedDescription
                fruehestens = Date().addingTimeInterval(300)
                leiste.zeigen(.fehler)
                weckerStellen()
                // Ein gesperrtes Bild verschwindet auch, wenn kein neues kommt; ohne Verlauf bliebe der Schreibtisch leer.
                if let entsorgen, haupt != nil { setzen(); loeschen(entsorgen) }
                vorschauLaden()
            }
        }
    }

    private func zeigen(_ i: Int) {
        gewaehltesTeil = 0
        stand.stelle = i
        stand.letzterWechsel = Date()
        vorschauLaden()
        setzen()
        angabenNachtragen()
    }

    private func setzen(weich: Bool = true) {
        for (i, s) in NSScreen.screens.enumerated() {
            guard let b = bild(i) else { continue }
            guard let datei = wand(b, s) else { einpassen(b, s); continue }
            // Mit Bewegung blendet schon die Bühne.
            if weich, uebergang != .ohne, einstellungen.bewegung == .aus, NSWorkspace.shared.desktopImageURL(for: s) != datei {
                blende.blenden(datei, uebergang, auf: s) { [weak self] in self?.aufhaengen(datei, s) }
            } else {
                // Sonst hängte eine noch laufende Blende gleich wieder das vorige Bild auf.
                blende.abbrechen(s)
                aufhaengen(datei, s)
            }
        }
    }

    private func aufhaengen(_ datei: URL, _ s: NSScreen) {
        do {
            try NSWorkspace.shared.setDesktopImageURL(datei, for: s, options: [.imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true])
        } catch { meldung = String(localized: "Hintergrund ließ sich nicht setzen: \(error.localizedDescription)") }
    }

    private func rahmenDatei(_ b: Bild, _ s: NSScreen) -> URL {
        let w = Int(s.frame.width * s.backingScaleFactor), h = Int(s.frame.height * s.backingScaleFactor)
        let name = "\(Rahmen.vorsatz(b.datei))\(w)x\(h)"
        // Aus welchen Bildern das Raster besteht, steckt als Prüfzahl im Namen.
        let mehr = b.alle.count > 1 ? "-r\(einstellungen.rasterFugen ? "f" : "")\(pruefzahl(b.alle.map(\.datei.path).joined(separator: "|")))" : ""
        guard gestreckt else { return rahmenOrdner.appendingPathComponent("\(name)\(mehr).jpg") }
        let g = gesamt, a = Rahmen.ausschnitt(s.frame, in: g, skala: s.backingScaleFactor)
        return rahmenOrdner.appendingPathComponent("\(name)+\(Int(a.minX))+\(Int(a.minY))+\(Int(g.width))x\(Int(g.height))\(mehr).jpg")
    }

    /// Was auf diesem Bildschirm hängt; nil heißt: es muss erst eingepasst oder zugeschnitten werden.
    private func wand(_ b: Bild, _ s: NSScreen) -> URL? {
        if !gestreckt, b.alle.count == 1 { guard let m = Pruefung.masse(b.datei), Rahmen.noetig(bild: m, schirm: s.frame.size) else { return b.datei } }
        let r = rahmenDatei(b, s)
        return FileManager.default.fileExists(atPath: r.path) ? r : nil
    }

    private func einpassen(_ b: Bild, _ s: NSScreen) {
        let k = s.backingScaleFactor, g = gestreckt ? gesamt : s.frame
        let ziel = rahmenDatei(b, s), schirm = CGSize(width: g.width * k, height: g.height * k), teil = Rahmen.ausschnitt(s.frame, in: g, skala: k)
        guard !inArbeit.contains(ziel) else { return }
        let quellen = b.alle.map(\.datei), fugen = einstellungen.rasterFugen
        inArbeit.insert(ziel)
        Task {
            defer { inArbeit.remove(ziel) }
            do {
                try await Task.detached(priority: .userInitiated) {
                    if quellen.count > 1 { try Raster.bauen(quellen, schirm: schirm, ausschnitt: teil, fugen: fugen, ziel: ziel) } else { try Rahmen.bauen(quellen[0], schirm: schirm, ausschnitt: teil, ziel: ziel) }
                }.value
                if NSScreen.screens.indices.contains(where: { bild($0)?.id == b.id }) { setzen(); vorschauLaden() }
            } catch { meldung = error.localizedDescription }
        }
    }

    /// macOS setzt das Bild nur auf dem sichtbaren Schreibtisch, die anderen folgen beim Wechsel dorthin.
    private func schreibtischAngleichen() {
        guard einstellungen.alleSchreibtische else { return }
        if NSScreen.screens.enumerated().contains(where: { i, s in bild(i).map { NSWorkspace.shared.desktopImageURL(for: s) != wand($0, s) } ?? false }) { setzen(weich: false) }
    }

    private func aufraeumen() {
        // Raster zählen mit allen Bildern, sonst wächst die Ablage auf das Neunfache.
        while stand.verlauf.count > 20 || (stand.verlauf.count > 3 && stand.verlauf.reduce(0) { $0 + $1.ueberall.count } > 48) {
            loeschen(stand.verlauf.removeFirst())
            stand.stelle = max(0, stand.stelle - 1)
        }
    }

    /// Löscht nur selbst geladene Dateien und eingepasste Fassungen, nie Bilder aus dem Ordner des Nutzers.
    private func loeschen(_ b: Bild) {
        if b.ueberall.count > 1 { b.ueberall.forEach { loeschen($0.allein) }; return }
        guard !stand.verlauf.contains(where: { $0.ueberall.contains { $0.datei == b.datei } }) else { return }
        if b.datei.deletingLastPathComponent().standardizedFileURL == ablage.standardizedFileURL { try? FileManager.default.removeItem(at: b.datei) }
        let vorn = Rahmen.vorsatz(b.datei)
        for u in (try? FileManager.default.contentsOfDirectory(at: rahmenOrdner, includingPropertiesForKeys: nil)) ?? [] where u.lastPathComponent.hasPrefix(vorn) { try? FileManager.default.removeItem(at: u) }
    }

    private func vorschauLaden() {
        merkenPruefen()
        var schon: [URL: NSImage] = [:]
        func klein(_ u: URL) -> NSImage? {
            if let b = schon[u] { return b }
            guard let d = try? Data(contentsOf: u), let c = Pruefung.bild(d, kante: 800) else { return nil }
            schon[u] = NSImage(cgImage: c, size: .zero)
            return schon[u]
        }
        kleine = NSScreen.screens.enumerated().map { i, s in bild(i).flatMap { klein(wand($0, s) ?? $0.datei) } }
        let raster = bild(gewaehlt).map(\.alle) ?? []
        if gewaehltesTeil >= raster.count { gewaehltesTeil = 0 }
        flaeche = gestreckt ? gesamt.size : NSScreen.screens.indices.contains(gewaehlt) ? NSScreen.screens[gewaehlt].frame.size : CGSize(width: 16, height: 9)
        plaetze = raster.count < 2 ? [] : Raster.zellen(raster.map { Pruefung.masse($0.datei).map { Double($0.0) / Double($0.1) } ?? 1 }, in: flaeche)
            .map { CGRect(x: $0.minX / flaeche.width, y: 1 - $0.maxY / flaeche.height, width: $0.width / flaeche.width, height: $0.height / flaeche.height) }
        if gestreckt, raster.count > 1 { rasterVorschau(raster) } else { vorschau = gestreckt ? haupt.flatMap { klein($0.datei) } : kleine.indices.contains(gewaehlt) ? kleine[gewaehlt] : nil }
        beschriften()
        bewegen()
    }

    /// Über alle Bildschirme liegt kein fertiges Gesamtbild vor, also klein nachbauen.
    private func rasterVorschau(_ bilder: [Bild]) {
        let quellen = bilder.map(\.datei), s = CGSize(width: 800, height: 800 * flaeche.height / flaeche.width), fugen = einstellungen.rasterFugen
        Task {
            guard let c = await Task.detached(priority: .userInitiated, operation: { Raster.bild(quellen, schirm: s, fugen: fugen) }).value, bild(gewaehlt)?.alle.map(\.datei) == quellen else { return }
            vorschau = NSImage(cgImage: c, size: .zero)
        }
    }

    /// Fragt bei den Diensten an, bevor etwas gespeichert wird.
    func zugangSichern(_ neu: Zugang) async throws {
        let probe = Quellen(zugang: neu, ablage: ablage)
        if neu.hatImmich, neu.immichURL != zugang.immichURL || neu.immichSchluessel != zugang.immichSchluessel { try await probe.immichPruefen() }
        #if UNSPLASH
        if neu.hatUnsplash, neu.unsplashSchluessel != zugang.unsplashSchluessel { try await probe.unsplashPruefen() }
        #endif
        try Task.checkCancellation()
        try neu.sichern()
        let erster = neu.hatImmich && !zugang.hatImmich && stand.verlauf.isEmpty
        zugang = neu
        quellen = probe
        alben = nil; personen = nil; gesichter = [:]
        fruehestens = .distantPast
        if erster { einstellungen.motivwahl = .zufall; einstellungen.menschen = .egal }
        nachsehen()
    }

    #if UNSPLASH
    func sammlungenSuchen(_ text: String) async throws -> [UnsplashSammlung] { try await quellen.sammlungenSuchen(text) }
    func bilderSuchen(_ text: String) async throws -> [UnsplashProbe] { try await quellen.bilderSuchen(text) }
    func probebild(_ url: URL) async -> NSImage? {
        guard let d = try? await quellen.vorschau(url), let c = Pruefung.bild(d, kante: 400) else { return nil }
        return NSImage(cgImage: c, size: .zero)
    }
    #endif

    func albenLaden() {
        guard alben == nil else { return }
        albenMeldung = nil
        Task { do { alben = try await quellen.alben() } catch { albenMeldung = error.localizedDescription } }
    }

    func gewaehlteGesichterLaden() async {
        for p in einstellungen.personen where gesichter[p.id] == nil {
            guard !Task.isCancelled else { return }
            if let d = try? await quellen.gesicht(p.id), let c = Pruefung.bild(d, kante: 96) { gesichter[p.id] = NSImage(cgImage: c, size: .zero) }
        }
    }

    func personenLaden() {
        guard personen == nil else { return }
        personenMeldung = nil
        Task {
            do {
                let p = try await quellen.personen()
                personen = p
                for x in p where gesichter[x.id] == nil { if let d = try? await quellen.gesicht(x.id), let c = Pruefung.bild(d, kante: 96) { gesichter[x.id] = NSImage(cgImage: c, size: .zero) } }
            } catch { personenMeldung = error.localizedDescription }
        }
    }

    // MARK: Anmeldung und Kürzel

    var startetMit: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { meldung = String(localized: "Anmeldestart ging nicht: \(error.localizedDescription)") }
        }
    }

    enum Aktion: String, CaseIterable {
        case weiter, zurueck, merken, pause
        var name: String {
            switch self {
            case .weiter: String(localized: "Nächstes Bild")
            case .zurueck: String(localized: "Vorheriges Bild")
            case .merken: String(localized: "Bild merken")
            case .pause: String(localized: "Pause an und aus")
            }
        }
    }

    @Published private(set) var belegt: Set<String> = []

    private func kuerzelAnmelden() {
        belegt = tasten.anmelden(einstellungen.kuerzel) { [weak self] name in
            switch Aktion(rawValue: name) {
            case .weiter: self?.weiter()
            case .zurueck: self?.zurueck()
            case .merken: self?.merkenUmschalten()
            case .pause: self?.pauseUmschalten()
            case nil: break
            }
        }
    }

    private func speichern<T: Encodable>(_ w: T, _ k: String) { if let d = try? JSONEncoder().encode(w) { UserDefaults.standard.set(d, forKey: k) } }
    private static func laden<T: Decodable>(_ k: String) -> T? { UserDefaults.standard.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
}

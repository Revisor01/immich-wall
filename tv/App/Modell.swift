import ImmichWallKern
import Observation
import TVServices
import UIKit

@MainActor
@Observable
final class Modell {
    static let eins = Modell()

    private(set) var zugang: Zugang
    private(set) var quellen: Quellen
    var fern: Fernsehen {
        didSet {
            if fern != oldValue { sichern() }
            if fern.regal != oldValue.regal { Schluesselbund.regal = fern.regal; TVTopShelfContentProvider.topShelfContentDidChange() }
        }
    }
    @ObservationIgnored var zugangGeaendert: () -> Void = {}
    /// Zuletzt gezeigte Fotos, damit sich der Zufall nicht gleich wiederholt.
    @ObservationIgnored private(set) var gezeigt: [String]

    static let ablage = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Wandbild")
    private static let merker = UserDefaults.standard

    private init() {
        let z = Schluesselbund.lesen()
        zugang = z
        quellen = Quellen(zugang: z, ablage: Self.ablage)
        fern = Self.merker.data(forKey: "fernsehen").flatMap { try? JSONDecoder().decode(Fernsehen.self, from: $0) } ?? Fernsehen()
        gezeigt = Self.merker.stringArray(forKey: "gezeigt") ?? []
    }

    var ruhezeit: Int {
        #if DEBUG
        if let s = Probe.ruhezeit { return s }
        #endif
        return fern.ruhezeit
    }

    static var vierK: Bool { UIScreen.main.nativeBounds.width > 2000 }
    var groesse: String { fern.schaerfe.groesse(vierK: Self.vierK) }

    private func sichern() {
        if let d = try? JSONEncoder().encode(fern) { Self.merker.set(d, forKey: "fernsehen") }
    }

    func merken(_ b: Bild) {
        gezeigt = Array((gezeigt.filter { id in !b.alle.contains { $0.id == id } } + b.alle.map(\.id)).suffix(300))
        Self.merker.set(gezeigt, forKey: "gezeigt")
    }

    func anmelden(_ neu: Zugang) async throws {
        try await Quellen(zugang: neu, ablage: Self.ablage).immichPruefen()
        try Schluesselbund.sichern(neu)
        setzen(neu)
    }

    func abmelden() {
        Schluesselbund.loeschen()
        Bildlader.eins.leeren()
        try? FileManager.default.removeItem(at: Self.ablage)
        gezeigt = []
        Self.merker.removeObject(forKey: "gezeigt")
        // Alben, Personen und gesicherte Auswahlen gehören zu diesem Server.
        fern.wand.alben = []; fern.wand.personen = []; fern.wand.profile = []; fern.wand.ort = nil
        if fern.wand.motivwahl == .alben || fern.wand.motivwahl == .personen { fern.wand.motivwahl = .zufall }
        setzen(Zugang())
    }

    #if DEBUG
    func setzenZurProbe(_ z: Zugang, _ f: Fernsehen) { fern = f; zugang = z; quellen = Quellen(zugang: z, ablage: Self.ablage) }
    #endif

    private func setzen(_ z: Zugang) {
        zugang = z
        quellen = Quellen(zugang: z, ablage: Self.ablage)
        zugangGeaendert()
        TVTopShelfContentProvider.topShelfContentDidChange()
    }

    func auswahl(_ e: Einstellungen) -> Auswahl {
        var a = Auswahl(einstellungen: e, heute: Kirchenjahr.heute(), systemDunkel: true, bildschirmbreite: 1920, meiden: Set(gezeigt), gemerktOrdner: Self.ablage)
        a.raster = e.bilderJeSchirm
        a.groesse = groesse
        // Apples Bewertung verwirft im Simulator alles und ist auf Apple TV HD ungemessen.
        a.ohneVision = true
        return a
    }
}

/// Meldungen in der Sprache der Leute, nicht der Netzwerkschicht.
func klartext(_ e: Error) -> String {
    if let f = e as? Fehler {
        if f.status == 403 { return String(localized: "Dem API-Schlüssel fehlt dafür ein Recht. Welche die App braucht, steht in den Einstellungen unter „Zugang“.") }
        return f.text
    }
    return e is DecodingError ? String(localized: "Immich hat anders geantwortet als erwartet. Vielleicht ist der Server sehr alt oder sehr neu.") : String(localized: "Immich ist gerade nicht erreichbar.")
}

#if DEBUG
/// Vorgaben aus der Umgebung für die automatischen Prüfungen.
@MainActor
enum Probe {
    private static let u = ProcessInfo.processInfo.environment
    static var ruhezeit: Int? { u["PROBE_RUHEZEIT"].flatMap(Int.init) }
    static var adresse: String? { u["PROBE_ADRESSE"] }
    static var schluessel: String? { u["PROBE_SCHLUESSEL"] }

    static func vorbereiten() {
        guard u["PROBE"] != nil else { return }
        Schluesselbund.loeschen()
        var f = Fernsehen()
        if let d = u["PROBE_EINSTELLUNGEN"]?.data(using: .utf8), let g = try? JSONDecoder().decode(Fernsehen.self, from: d) { f = g }
        let z = Zugang(immichURL: u["PROBE_SERVER"].flatMap(Zugang.adresse), immichSchluessel: u["PROBE_SERVER"] == nil ? nil : "probe")
        if z.hatImmich { try? Schluesselbund.sichern(z) }
        Modell.eins.setzenZurProbe(z, f)
    }
}
#endif

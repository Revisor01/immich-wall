import AppIntents
import ImmichWallKern

/// Zugriff für Kurzbefehle und Fokus; macOS startet die App dafür, wenn sie nicht läuft.
@MainActor
enum Laufend {
    static weak var modell: Modell?
    static func holen() throws -> Modell {
        guard let modell else { throw Fehler("Immich Wall läuft nicht.") }
        return modell
    }
}

struct ProfilEintrag: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Bildauswahl"
    static let defaultQuery = ProfilSuche()
    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct ProfilSuche: EntityQuery {
    @MainActor func suggestedEntities() async throws -> [ProfilEintrag] { (Laufend.modell?.einstellungen.profile ?? []).map { ProfilEintrag(id: $0.id, name: $0.name) } }
    @MainActor func entities(for ids: [String]) async throws -> [ProfilEintrag] { try await suggestedEntities().filter { ids.contains($0.id) } }
}

struct NaechstesBild: AppIntent {
    static let title: LocalizedStringResource = "Nächstes Bild"
    static let description = IntentDescription("Hängt das nächste Hintergrundbild auf.")
    @MainActor func perform() async throws -> some IntentResult { try Laufend.holen().weiter(); return .result() }
}

struct VorherigesBild: AppIntent {
    static let title: LocalizedStringResource = "Vorheriges Bild"
    static let description = IntentDescription("Geht ein Hintergrundbild zurück.")
    @MainActor func perform() async throws -> some IntentResult { try Laufend.holen().zurueck(); return .result() }
}

struct BildMerken: AppIntent {
    static let title: LocalizedStringResource = "Bild merken"
    static let description = IntentDescription("Merkt das aktuelle Hintergrundbild, in Immich auch als Favorit.")
    @MainActor func perform() async throws -> some IntentResult {
        let m = try Laufend.holen()
        if m.gemerktPfad == nil { m.merkenUmschalten() }
        return .result()
    }
}

struct PauseSetzen: AppIntent {
    static let title: LocalizedStringResource = "Bildwechsel anhalten"
    static let description = IntentDescription("Hält den Bildwechsel an oder setzt ihn fort.")
    @Parameter(title: "Pause", default: true) var pause: Bool
    @MainActor func perform() async throws -> some IntentResult {
        let m = try Laufend.holen()
        if m.stand.pause != pause { m.pauseUmschalten() }
        return .result()
    }
}

struct AuswahlWechseln: AppIntent {
    static let title: LocalizedStringResource = "Bildauswahl wechseln"
    static let description = IntentDescription("Stellt auf eine Bildauswahl um, die du in Immich Wall gesichert hast.")
    @Parameter(title: "Bildauswahl") var auswahl: ProfilEintrag
    @MainActor func perform() async throws -> some IntentResult { try Laufend.holen().anwenden(auswahl.id); return .result() }
}

struct BilderImFokus: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Hintergrundbilder wählen"
    static let description: IntentDescription? = IntentDescription("Zeigt in diesem Fokus Bilder aus einer gesicherten Bildauswahl.")
    /// Endet der Fokus, ruft macOS den Filter noch einmal ohne Auswahl auf.
    @Parameter(title: "Bildauswahl") var auswahl: ProfilEintrag?
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "Hintergrundbilder", subtitle: auswahl.map { "\($0.name)" }) }
    @MainActor func perform() async throws -> some IntentResult { try Laufend.holen().fokus = auswahl?.id; return .result() }
}

import ImmichWallKern
import UIKit

/// Startet nach einer Ruhezeit das Wandbild und beendet es bei der ersten Eingabe.
@MainActor
final class Waechter {
    static let eins = Waechter()

    private(set) var letzteEingabe = Date()
    /// Anmeldung und Videos dürfen nicht unterbrochen werden.
    var gesperrt: () -> Bool = { false }
    var starten: () -> Void = {}
    /// Gesetzt, solange das Wandbild als Bildschirmschoner läuft.
    var beenden: (() -> Void)?
    private var schluckt: Date?
    private var uhr: Timer?

    func beginnen() {
        uhr?.invalidate()
        uhr = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in MainActor.assumeIsolated { Waechter.eins.nachsehen() } }
    }

    func eingabe() { letzteEingabe = Date() }

    private func nachsehen() {
        guard beenden == nil, UIApplication.shared.applicationState == .active,
              Ruhe.faellig(letzte: letzteEingabe, jetzt: Date(), nach: Modell.eins.ruhezeit, gesperrt: gesperrt()) else { return }
        eingabe()
        starten()
    }

    /// Die weckende Eingabe soll darunter nichts auslösen.
    func schluckt(_ e: UIEvent) -> Bool {
        guard e.type == .presses || e.type == .touches else { return false }
        let druecke = (e as? UIPressesEvent)?.allPresses.map(\.phase) ?? [], finger = e.allTouches?.map(\.phase) ?? [], neu = druecke.contains(.began) || finger.contains(.began)
        if !druecke.isEmpty || !finger.isEmpty { eingabe() }
        if neu, let b = beenden {
            beenden = nil
            schluckt = Date()
            b()
        } else if let seit = schluckt, Date().timeIntervalSince(seit) > 0.7, neu {
            // Kam das Ende des weckenden Drucks nie an, zählt der nächste wieder.
            schluckt = nil
        }
        guard schluckt != nil else { return false }
        if druecke.allSatisfy({ $0 == .ended || $0 == .cancelled }), finger.allSatisfy({ $0 == .ended || $0 == .cancelled }) { schluckt = nil }
        return true
    }
}

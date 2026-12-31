import AppKit
import SwiftUI
import ImmichWallKern

/// Beschriftung auf dem Schreibtisch: über dem Hintergrundbild, unter Symbolen und Fenstern, für die Maus durchlässig.
@MainActor
final class Schild {
    private var fenster: [NSWindow] = []

    static func dunkleSchrift(_ bild: NSImage?, _ w: Beschriftung, _ schirm: CGSize) -> Bool {
        guard schirm.width > 0, let cg = bild?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return false }
        return Pruefung.helligkeitEcke(cg, rechts: w.ecke.rechts, oben: w.ecke.oben, schirm: schirm) > 0.52
    }

    /// Eine Beschriftung je Bildschirm; nil bleibt leer.
    func zeigen(_ schilder: [(schirm: NSScreen, angaben: Angaben?, bild: NSImage?)], wahl: Beschriftung, weich: Bool) {
        // Fenster wiederverwenden, sonst flackert es beim Ziehen der Regler.
        if fenster.count != schilder.count { schliessen() }
        for (i, (s, angaben, bild)) in schilder.enumerated() {
            if !fenster.indices.contains(i) { fenster.append(neu()) }
            let f = fenster[i]
            guard let angaben else { f.orderOut(nil); continue }
            let platz = s.visibleFrame
            let breite = platz.width * 0.75, hoehe = platz.height * 0.6
            let inhalt = SchildAnsicht(angaben: angaben, wahl: wahl, dunkleSchrift: Self.dunkleSchrift(bild, wahl, s.frame.size), e: s.frame.height / 1000 * wahl.groesse)
            if let alt = f.contentView as? NSHostingView<SchildAnsicht> {
                // Neues Bild: die Schrift wechselt so weich wie das Bild. Beim Ziehen der Regler sofort.
                if weich, alt.rootView.wahl == wahl, alt.rootView.angaben != angaben {
                    alt.wantsLayer = true
                    let a = CATransition(); a.type = .fade; a.duration = Uebergang.ueberblenden.dauer
                    alt.layer?.add(a, forKey: "wechsel")
                }
                alt.rootView = inhalt
            } else {
                let ansicht = NSHostingView(rootView: inhalt)
                // Sonst ändert der Inhalt die Fenstergröße.
                ansicht.sizingOptions = []
                f.contentView = ansicht
            }
            f.setFrame(NSRect(x: wahl.ecke.rechts ? platz.maxX - breite : platz.minX, y: wahl.ecke.oben ? platz.maxY - hoehe : platz.minY, width: breite, height: hoehe), display: true)
            if !f.isVisible { f.orderFrontRegardless() }
        }
    }

    /// Eins über dem bewegten Bild.
    private func neu() -> NSWindow { .schreibtisch(.zero, ueber: 2) }

    private func schliessen() {
        fenster.forEach { $0.orderOut(nil) }
        fenster = []
    }
}

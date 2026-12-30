import AppKit
import SwiftUI
import ImmichWallKern

/// Symbol in der Menüleiste: dreht beim Laden, zeigt kurz, was geschah, und auf Wunsch die Zeit bis zum nächsten Bild.
@MainActor
final class Leiste: ObservableObject {
    enum Zeichen: String {
        case vor = "arrow.right", zurueck = "arrow.left", herz = "heart.fill", herzWeg = "heart.slash", weiter = "play.fill", gesperrt = "eye.slash", fehler = "exclamationmark.triangle"
    }

    @Published private(set) var bild = Leiste.zeichnen("photo.on.rectangle.angled")
    @Published private(set) var ansage = "Immich Wall"

    var laedt = false { didSet { if laedt != oldValue { schritt = 0; takten() } } }
    var pause = false { didSet { if pause != oldValue { takten() } } }
    /// Zeitpunkt des nächsten Bildes; nil blendet den Countdown aus.
    var ziel: Date? { didSet { if ziel != oldValue { takten() } } }

    private var blitz: Zeichen?
    private var blitzSeit = Date.distantPast
    private var schritt = 0
    private var uhr: Timer?
    private var stand = ""
    private static let blitzdauer = 1.3

    func zeigen(_ z: Zeichen) {
        blitz = z
        blitzSeit = Date()
        takten()
    }

    private var ruhig: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    init() {
        // Im Ruhezustand steht die Uhr des Timers.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.takten() } }
    }

    /// Nur so oft wie nötig: Bilder je Sekunde beim Effekt, sonst erst, wenn sich der Countdown ändert.
    private func takten() {
        uhr?.invalidate()
        uhr = nil
        malen()
        let bewegt = blitz != nil || (laedt && !ruhig)
        let ruhe = pause ? nil : ziel.flatMap { Countdown.wartezeit(bis: $0, jetzt: Date()) }
        guard bewegt || ruhe != nil else { return }
        let t = bewegt
            ? Timer(timeInterval: 1.0 / 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
            : Timer(timeInterval: ruhe! + 0.02, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.takten() } }
        t.tolerance = bewegt ? 0.01 : 0.1
        RunLoop.main.add(t, forMode: .common)
        uhr = t
    }

    private func tick() {
        schritt += 1
        if blitz != nil, Date().timeIntervalSince(blitzSeit) > Self.blitzdauer { blitz = nil; takten() } else { malen() }
    }

    private func malen() {
        var name = pause ? "pause.fill" : "photo.on.rectangle.angled", winkel = 0.0, skala = 1.0
        if let blitz {
            name = blitz.rawValue
            // Springt kurz auf und kommt zur Ruhe.
            let t = Date().timeIntervalSince(blitzSeit)
            if !ruhig { skala = t < 0.12 ? 0.6 + t / 0.12 * 0.6 : max(1, 1.2 - (t - 0.12) / 0.2 * 0.2) }
        } else if laedt {
            name = "arrow.triangle.2.circlepath"
            if !ruhig { winkel = -Double(schritt % 30) * 12 }
        }
        let text = pause ? nil : ziel.map { Countdown.text(bis: $0, jetzt: Date()) }
        let neu = "\(name)|\(Int(winkel))|\(Int(skala * 50))|\(text ?? "")"
        guard neu != stand else { return }
        stand = neu
        bild = Self.zeichnen(name, winkel: winkel, skala: skala, text: text)
        ansage = pause ? String(localized: "Immich Wall, Pause") : laedt ? String(localized: "Immich Wall, Bild wird geladen") : text.map { String(localized: "Immich Wall, nächstes Bild in \($0)") } ?? "Immich Wall"
    }

    private static func zeichnen(_ name: String, winkel: Double = 0, skala: Double = 1, text: String? = nil) -> NSImage {
        let art = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(art)
        let schrift: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.black]
        let zeile = text.map { NSAttributedString(string: $0, attributes: schrift) }
        let feld = 24.0, hoehe = 18.0, breite = feld + (zeile.map { ceil($0.size().width) + 4 } ?? 0)
        let b = NSImage(size: NSSize(width: breite, height: hoehe), flipped: false) { _ in
            if let symbol, let c = NSGraphicsContext.current?.cgContext {
                c.saveGState()
                c.translateBy(x: feld / 2, y: hoehe / 2)
                c.rotate(by: winkel * .pi / 180)
                c.scaleBy(x: skala, y: skala)
                symbol.draw(in: NSRect(x: -symbol.size.width / 2, y: -symbol.size.height / 2, width: symbol.size.width, height: symbol.size.height))
                c.restoreGState()
            }
            if let zeile { zeile.draw(at: NSPoint(x: feld + 2, y: (hoehe - zeile.size().height) / 2)) }
            return true
        }
        b.isTemplate = true
        return b
    }
}

struct LeistenSymbol: View {
    @ObservedObject var leiste: Leiste
    var body: some View { Image(nsImage: leiste.bild).accessibilityLabel(leiste.ansage) }
}

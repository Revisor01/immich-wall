import AppKit
import ImmichWallKern

/// Bewegt das Hintergrundbild: eigene Fenster knapp über dem Schreibtischbild, unter Beschriftung und Symbolen.
@MainActor
final class Buehne {
    struct Szene: Equatable {
        var datei: URL
        /// Fläche des Bildes im Fenster; gestreckt ragt sie über den Bildschirm hinaus.
        var flaeche: CGRect
        var skala: CGFloat
        var zoom: Double
        /// Gestreckt wächst das Bild nur aus der Mitte, damit die Naht zwischen den Bildschirmen passt.
        var schwenk: Bool
    }

    @MainActor private final class Platz {
        let fenster: NSWindow
        var szene: Szene?
        var lager: CALayer?
        var beobachter: NSObjectProtocol?
        init(_ f: NSWindow) { fenster = f }
    }

    private static let dauer = 32.0
    /// Gemeinsamer Takt, damit alle Bildschirme gleich weit sind.
    private let beginn = CACurrentMediaTime()
    private var plaetze: [Platz] = []
    private var laeuft = true

    /// nil lässt auf dem Bildschirm stehen, was gerade läuft.
    func zeigen(_ szenen: [(NSScreen, Szene?)], _ art: Uebergang, laeuft: Bool) {
        if plaetze.count != szenen.count { schliessen() }
        self.laeuft = laeuft
        for (i, (schirm, szene)) in szenen.enumerated() {
            if !plaetze.indices.contains(i) { plaetze.append(platz(schirm)) }
            let p = plaetze[i]
            if p.fenster.frame != schirm.frame { p.fenster.setFrame(schirm.frame, display: true) }
            if let szene, szene != p.szene { p.szene = szene; laden(szene, art, p) }
            anhalten(p)
        }
    }

    func schliessen() {
        for p in plaetze {
            if let b = p.beobachter { NotificationCenter.default.removeObserver(b) }
            p.szene = nil
            p.fenster.orderOut(nil)
        }
        plaetze = []
    }

    private func platz(_ s: NSScreen) -> Platz {
        let f = NSWindow.schreibtisch(s.frame, ueber: 1)
        let v = NSView()
        v.layer = CALayer()
        v.wantsLayer = true
        v.layer?.masksToBounds = true
        f.contentView = v
        f.setFrame(s.frame, display: true)
        f.orderFrontRegardless()
        let p = Platz(f)
        // Ganz verdeckt muss sich nichts bewegen.
        p.beobachter = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: f, queue: .main) { [weak self, weak p] _ in
            MainActor.assumeIsolated { if let p { self?.anhalten(p) } }
        }
        return p
    }

    private func laden(_ s: Szene, _ art: Uebergang, _ p: Platz) {
        let groesse = CGSize(width: s.flaeche.width * s.skala, height: s.flaeche.height * s.skala)
        Task { [weak self] in
            // Mehr als 4K sieht man in Bewegung nicht, kostet aber doppelt so viel Speicher.
            let bild = await Leinwand.laden(s.datei, fuellt: groesse, hoechstens: 3840, weich: art == .scharfstellen)
            // Inzwischen kann schon das nächste Bild dran sein.
            guard let self, let bild, p.szene == s, let wurzel = p.fenster.contentView?.layer else { return }
            self.einblenden(bild, art, s, p, wurzel)
        }
    }

    private func einblenden(_ bild: Leinwand, _ art: Uebergang, _ s: Szene, _ p: Platz, _ wurzel: CALayer) {
        let alt = p.lager
        let neu = CALayer()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        neu.frame = s.flaeche
        neu.contents = bild.scharf
        neu.contentsGravity = .resizeAspectFill
        neu.masksToBounds = true
        let huelle = CALayer()
        huelle.frame = wurzel.bounds
        huelle.addSublayer(neu)
        wurzel.addSublayer(huelle)
        neu.add(fahrt(s), forKey: "fahrt")
        CATransaction.commit()
        p.lager = neu
        Einblendung.zeigen(huelle, art, weich: bild.weich, bildflaeche: s.flaeche) { alt?.superlayer?.removeFromSuperlayer() }
        anhalten(p)
    }

    private func fahrt(_ s: Szene) -> CAAnimation {
        let z = 1 + s.zoom
        var ziel = CATransform3DMakeScale(z, z, 1)
        if s.schwenk {
            // Aus dem Namen abgeleitet: jedes Bild fährt anders, dasselbe immer gleich.
            let n = s.datei.lastPathComponent.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
            let winkel = Double(n % 360) * .pi / 180
            // Höchstens so weit, wie der Zoom Rand schafft.
            ziel = CATransform3DConcat(ziel, CATransform3DMakeTranslation(cos(winkel) * s.zoom / 2 * s.flaeche.width * 0.95, sin(winkel) * s.zoom / 2 * s.flaeche.height * 0.95, 0))
        }
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = CATransform3DIdentity
        a.toValue = ziel
        a.duration = Self.dauer
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.beginTime = beginn
        // Langsame Fahrt braucht keine volle Bildrate, das spart Strom.
        a.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        return a
    }

    private func anhalten(_ p: Platz) {
        guard let l = p.lager else { return }
        let an = laeuft && p.fenster.occlusionState.contains(.visible)
        if an, l.speed == 0 {
            l.speed = 1; l.timeOffset = 0; l.beginTime = 0
        } else if !an, l.speed != 0 {
            let jetzt = l.convertTime(CACurrentMediaTime(), from: nil)
            l.speed = 0; l.timeOffset = jetzt
        }
    }
}

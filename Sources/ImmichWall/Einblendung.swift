import AppKit
import SwiftUI
import ImmichWallKern

/// Lässt eine Ebene über dem erscheinen, was darunter liegt.
@MainActor
enum Einblendung {
    /// `huelle` füllt die Bühne und trägt das Bild in `bildflaeche`; danach bleibt sie unverändert stehen.
    static func zeigen(_ huelle: CALayer, _ art: Uebergang, weich: CGImage? = nil, bildflaeche: CGRect? = nil, fertig: @escaping @MainActor () -> Void = {}) {
        guard art != .ohne else { fertig(); return }
        let g = huelle.bounds.size, mitte = huelle.position, jetzt = huelle.convertTime(CACurrentMediaTime(), from: nil)
        var beiwerk: [CALayer] = []

        func bewegen(_ l: CALayer, _ pfad: String, von: Any, bis: Any, ab: Double = 0, dauer: Double? = nil, kurve: CAMediaTimingFunctionName = .easeInEaseOut) {
            let a = CABasicAnimation(keyPath: pfad)
            a.fromValue = von
            a.toValue = bis
            a.duration = dauer ?? art.dauer
            a.beginTime = jetzt + ab
            a.fillMode = .both
            a.isRemovedOnCompletion = false
            a.timingFunction = CAMediaTimingFunction(name: kurve)
            l.add(a, forKey: "einblendung.\(pfad)")
        }

        func felder(_ f: [Uebergang.Feld], _ tun: (CALayer, _ ab: Double, _ dauer: Double) -> Void) {
            let maske = CALayer(), einzeln = art.dauer * 0.4
            maske.frame = huelle.bounds
            for x in f {
                let l = CALayer()
                l.backgroundColor = .black
                l.anchorPoint = CGPoint(x: 0, y: 0.5)
                l.frame = x.flaeche
                maske.addSublayer(l)
                tun(l, x.verzug * (art.dauer - einzeln), einzeln)
            }
            huelle.mask = maske
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock {
            MainActor.assumeIsolated {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                huelle.mask = nil
                for k in huelle.animationKeys() ?? [] where k.hasPrefix("einblendung.") { huelle.removeAnimation(forKey: k) }
                beiwerk.forEach { $0.removeFromSuperlayer() }
                CATransaction.commit()
                fertig()
            }
        }
        switch art {
        case .ohne, .zufaellig: break
        case .ueberblenden:
            bewegen(huelle, "opacity", von: 0, bis: 1)
        case .schwarz:
            let tuch = CALayer()
            tuch.frame = huelle.frame
            tuch.backgroundColor = .black
            huelle.superlayer?.insertSublayer(tuch, below: huelle)
            beiwerk.append(tuch)
            bewegen(tuch, "opacity", von: 0, bis: 1, dauer: art.dauer / 2, kurve: .easeIn)
            bewegen(huelle, "opacity", von: 0, bis: 1, ab: art.dauer / 2, dauer: art.dauer / 2, kurve: .easeOut)
        case .scharfstellen:
            bewegen(huelle, "opacity", von: 0, bis: 1, dauer: art.dauer * 0.5)
            guard let weich else { break }
            let schleier = CALayer()
            schleier.frame = bildflaeche ?? huelle.bounds
            schleier.contents = weich
            schleier.contentsGravity = .resizeAspectFill
            schleier.masksToBounds = true
            huelle.addSublayer(schleier)
            beiwerk.append(schleier)
            bewegen(schleier, "opacity", von: 1, bis: 0, ab: art.dauer * 0.4, dauer: art.dauer * 0.6)
        case .zoom:
            bewegen(huelle, "opacity", von: 0, bis: 1, dauer: art.dauer * 0.7)
            bewegen(huelle, "transform.scale", von: 1.18, bis: 1, kurve: .easeOut)
        case .wischen:
            // Deckt die ganze Fläche und läuft nach rechts in einen weichen Rand aus.
            let rand = g.width * 0.25, m = CAGradientLayer()
            m.colors = [CGColor.black, CGColor.black, CGColor.clear]
            m.locations = [0, NSNumber(value: Double(g.width / (g.width + rand))), 1]
            m.startPoint = CGPoint(x: 0, y: 0.5); m.endPoint = CGPoint(x: 1, y: 0.5)
            m.frame = CGRect(x: 0, y: 0, width: g.width + rand, height: g.height)
            huelle.mask = m
            bewegen(m, "position.x", von: m.position.x - m.bounds.width, bis: m.position.x)
        case .schieben:
            bewegen(huelle, "position.x", von: mitte.x + g.width, bis: mitte.x)
        case .kreis:
            // Der volle Teil des Verlaufs reicht am Ende bis in die Ecken.
            let voll = 0.85, kante = hypot(g.width, g.height) / voll, m = CAGradientLayer()
            m.type = .radial
            m.colors = [CGColor.black, CGColor.black, CGColor.clear]
            m.locations = [0, NSNumber(value: voll), 1]
            m.startPoint = CGPoint(x: 0.5, y: 0.5); m.endPoint = CGPoint(x: 1, y: 1)
            m.frame = CGRect(x: (g.width - kante) / 2, y: (g.height - kante) / 2, width: kante, height: kante)
            huelle.mask = m
            bewegen(m, "transform.scale", von: 0.001, bis: 1)
        case .jalousie:
            felder(Uebergang.lamellen(g)) { bewegen($0, "transform.scale.x", von: 0.001, bis: 1, ab: $1, dauer: $2) }
        case .kacheln:
            felder(Uebergang.mosaik(g)) { bewegen($0, "opacity", von: 0, bis: 1, ab: $1, dauer: $2) }
        }
        CATransaction.commit()
    }

    static var bewegungReduzieren: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}

/// Kleine Bühne in den Einstellungen; spielt bei jeder Wahl und beim Anklicken.
struct UebergangVorschau: NSViewRepresentable {
    let art: Uebergang
    let bild: NSImage?
    /// Zählt die Klicks.
    let mal: Int

    func makeNSView(context _: Context) -> Buehnchen { Buehnchen() }
    func updateNSView(_ v: Buehnchen, context _: Context) { v.zeigen(art, bild, mal) }

    @MainActor
    final class Buehnchen: NSView {
        private var zuletzt: (Uebergang, Int)?
        private var neues = false

        init() {
            super.init(frame: .zero)
            layer = CALayer()
            wantsLayer = true
            layer?.masksToBounds = true
            layer?.cornerRadius = 8
        }

        @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

        /// Der Klick gehört dem Knopf darum herum.
        override func hitTest(_: NSPoint) -> NSView? { nil }

        func zeigen(_ art: Uebergang, _ bild: NSImage?, _ mal: Int) {
            guard zuletzt == nil || zuletzt! != (art, mal) else { return }
            let erstes = zuletzt == nil
            zuletzt = (art, mal)
            // Beim Öffnen hat die Ansicht noch keine Größe.
            DispatchQueue.main.async { [weak self] in self?.spielen(erstes ? .ohne : art, bild, mal) }
        }

        private func spielen(_ art: Uebergang, _ bild: NSImage?, _ mal: Int) {
            guard let wurzel = layer, bounds.width > 0 else { return }
            neues.toggle()
            let huelle = CALayer(), cg = neues ? bild?.cgImage(forProposedRect: nil, context: nil, hints: nil) : nil
            huelle.frame = wurzel.bounds
            huelle.masksToBounds = true
            if let cg {
                huelle.contents = cg
                huelle.contentsGravity = .resizeAspectFill
            } else {
                let v = CAGradientLayer()
                v.frame = huelle.bounds
                v.colors = (neues ? [NSColor.systemOrange, .systemPink] : [NSColor.systemTeal, .systemIndigo]).map(\.cgColor)
                huelle.addSublayer(v)
            }
            let vorige = wurzel.sublayers ?? []
            wurzel.addSublayer(huelle)
            let wahl = art.gewaehlt(saat: "\(mal)", bewegungReduzieren: Einblendung.bewegungReduzieren)
            Einblendung.zeigen(huelle, wahl, weich: cg.flatMap { Rahmen.weichgezeichnet($0) }) { vorige.forEach { $0.removeFromSuperlayer() } }
        }
    }
}

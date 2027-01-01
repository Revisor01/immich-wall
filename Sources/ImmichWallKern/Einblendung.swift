import QuartzCore
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Lässt eine Ebene über dem erscheinen, was darunter liegt.
@MainActor
public enum Einblendung {
    private static let schwarz = CGColor(gray: 0, alpha: 1), klar = CGColor(gray: 0, alpha: 0)

    /// `huelle` füllt die Bühne und trägt das Bild in `bildflaeche`; danach bleibt sie unverändert stehen.
    public static func zeigen(_ huelle: CALayer, _ art: Uebergang, weich: CGImage? = nil, bildflaeche: CGRect? = nil, fertig: @escaping @MainActor () -> Void = {}) {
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
                l.backgroundColor = schwarz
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
            tuch.backgroundColor = schwarz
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
            m.colors = [schwarz, schwarz, klar]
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
            m.colors = [schwarz, schwarz, klar]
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

    public static var bewegungReduzieren: Bool {
        #if os(macOS)
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #else
        UIAccessibility.isReduceMotionEnabled
        #endif
    }

    /// Langsame Fahrt ins Bild; der Name bestimmt die Richtung, damit dasselbe Bild immer gleich fährt.
    public static func fahrt(_ name: String, zoom: Double, flaeche: CGSize, schwenk: Bool, dauer: Double, beginn: CFTimeInterval) -> CAAnimation {
        let z = 1 + zoom
        var ziel = CATransform3DMakeScale(z, z, 1)
        if schwenk {
            let n = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
            let winkel = Double(n % 360) * .pi / 180
            // Höchstens so weit, wie der Zoom Rand schafft.
            ziel = CATransform3DConcat(ziel, CATransform3DMakeTranslation(cos(winkel) * zoom / 2 * flaeche.width * 0.95, sin(winkel) * zoom / 2 * flaeche.height * 0.95, 0))
        }
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = CATransform3DIdentity
        a.toValue = ziel
        a.duration = dauer
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.beginTime = beginn
        // Langsame Fahrt braucht keine volle Bildrate, das spart Strom.
        a.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        return a
    }
}

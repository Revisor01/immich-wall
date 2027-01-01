import AppKit
import SwiftUI
import ImmichWallKern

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

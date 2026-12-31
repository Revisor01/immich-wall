import AppKit
import ImmichWallKern

/// Blendet ein neues Hintergrundbild über dem alten ein; macOS setzt es erst darunter, wenn es ganz deckt.
@MainActor
final class Blende {
    /// So lange braucht macOS höchstens, bis das gesetzte Bild wirklich dahinter steht.
    private static let nachlauf = 1.5

    private final class Lauf {
        let fenster: NSWindow
        var datei: URL
        init(_ f: NSWindow, _ d: URL) { fenster = f; datei = d }
    }
    private var laeufe: [CGDirectDisplayID: Lauf] = [:]

    /// Nimmt eine laufende Blende weg, bevor sie ihr Bild aufhängt.
    func abbrechen(_ s: NSScreen) {
        guard let nr = nummer(s), let lauf = laeufe.removeValue(forKey: nr) else { return }
        lauf.fenster.orderOut(nil)
    }

    private func nummer(_ s: NSScreen) -> CGDirectDisplayID? { s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }

    func blenden(_ datei: URL, _ art: Uebergang, auf s: NSScreen, setzen: @escaping @MainActor () -> Void) {
        guard let nr = nummer(s) else { setzen(); return }
        if laeufe[nr]?.datei == datei { return }
        let lauf: Lauf
        if let da = laeufe[nr] { da.datei = datei; lauf = da } else { lauf = Lauf(fenster(s), datei); laeufe[nr] = lauf }
        let groesse = CGSize(width: s.frame.width * s.backingScaleFactor, height: s.frame.height * s.backingScaleFactor)
        Task {
            let bild = await Leinwand.laden(datei, fuellt: groesse, weich: art == .scharfstellen)
            // Inzwischen kann schon das nächste Bild dran sein.
            guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            if let bild, let wurzel = lauf.fenster.contentView?.layer {
                einblenden(bild, art, wurzel)
                try? await Task.sleep(for: .seconds(art.dauer))
                guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            }
            setzen()
            try? await Task.sleep(for: .seconds(Self.nachlauf))
            guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            lauf.fenster.orderOut(nil)
            laeufe[nr] = nil
        }
    }

    private func einblenden(_ bild: Leinwand, _ art: Uebergang, _ wurzel: CALayer) {
        let l = CALayer()
        l.frame = wurzel.bounds
        l.contents = bild.scharf
        l.contentsGravity = .resizeAspectFill
        l.masksToBounds = true
        wurzel.addSublayer(l)
        Einblendung.zeigen(l, art, weich: bild.weich)
    }

    private func fenster(_ s: NSScreen) -> NSWindow {
        let f = NSWindow.schreibtisch(s.frame, ueber: 1)
        let v = NSView()
        v.layer = CALayer()
        v.wantsLayer = true
        f.contentView = v
        f.setFrame(s.frame, display: true)
        f.orderFrontRegardless()
        return f
    }
}

/// Bild in Anzeigegröße, auf Wunsch mit einer unscharfen Fassung; entsteht abseits des Hauptthreads.
struct Leinwand: Sendable {
    let scharf: CGImage
    let weich: CGImage?

    static func laden(_ datei: URL, fuellt groesse: CGSize, hoechstens: Int = .max, weich: Bool) async -> Leinwand? {
        await Task.detached(priority: .userInitiated) {
            guard let m = Pruefung.masse(datei), let d = try? Data(contentsOf: datei), let scharf = Pruefung.bild(d, kante: min(hoechstens, Rahmen.kante(m, fuellt: groesse))) else { return nil }
            return Leinwand(scharf: scharf, weich: weich ? Pruefung.bild(d, kante: 640).flatMap(Rahmen.weichgezeichnet) : nil)
        }.value
    }
}

extension NSWindow {
    /// Durchsichtiges Fenster knapp über dem Schreibtischbild, für die Maus durchlässig.
    static func schreibtisch(_ flaeche: NSRect, ueber ebene: Int) -> NSWindow {
        let f = NSWindow(contentRect: flaeche, styleMask: .borderless, backing: .buffered, defer: false)
        f.isReleasedWhenClosed = false
        f.isOpaque = false
        f.backgroundColor = .clear
        f.hasShadow = false
        f.ignoresMouseEvents = true
        f.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + ebene)
        f.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        return f
    }
}

import AppKit
import ImmichWallKern

/// Blendet ein neues Hintergrundbild über dem alten ein; macOS setzt es erst darunter, wenn es ganz deckt.
@MainActor
final class Blende {
    static let dauer = 1.2
    /// So lange braucht macOS höchstens, bis das gesetzte Bild wirklich dahinter steht.
    private static let nachlauf = 1.5

    private final class Lauf {
        let fenster: NSWindow
        var datei: URL
        init(_ f: NSWindow, _ d: URL) { fenster = f; datei = d }
    }
    private var laeufe: [CGDirectDisplayID: Lauf] = [:]

    func blenden(_ datei: URL, auf s: NSScreen, setzen: @escaping @MainActor () -> Void) {
        guard let nr = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { setzen(); return }
        if laeufe[nr]?.datei == datei { return }
        let lauf: Lauf
        if let da = laeufe[nr] { da.datei = datei; lauf = da } else { lauf = Lauf(fenster(s), datei); laeufe[nr] = lauf }
        let groesse = CGSize(width: s.frame.width * s.backingScaleFactor, height: s.frame.height * s.backingScaleFactor)
        Task {
            let bild = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let m = Pruefung.masse(datei), let d = try? Data(contentsOf: datei) else { return nil }
                return Pruefung.bild(d, kante: Rahmen.kante(m, fuellt: groesse))
            }.value
            // Inzwischen kann schon das nächste Bild dran sein.
            guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            if let bild, let wurzel = lauf.fenster.contentView?.layer {
                einblenden(bild, wurzel)
                try? await Task.sleep(for: .seconds(Self.dauer))
                guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            }
            setzen()
            try? await Task.sleep(for: .seconds(Self.nachlauf))
            guard laeufe[nr] === lauf, lauf.datei == datei else { return }
            lauf.fenster.orderOut(nil)
            laeufe[nr] = nil
        }
    }

    private func einblenden(_ bild: CGImage, _ wurzel: CALayer) {
        let l = CALayer()
        l.frame = wurzel.bounds
        l.contents = bild
        l.contentsGravity = .resizeAspectFill
        l.masksToBounds = true
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0; a.toValue = 1; a.duration = Self.dauer
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        l.add(a, forKey: "blende")
        wurzel.addSublayer(l)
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

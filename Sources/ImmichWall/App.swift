import Combine
import SwiftUI

@main
struct ImmichWallApp: App {
    @NSApplicationDelegateAdaptor(Start.self) private var start

    var body: some Scene {
        // Eine Szene muss sein; Menü und Einstellungen öffnet `Start` selbst.
        Settings { EmptyView() }
            .commands { CommandGroup(replacing: .appSettings) { Button("Einstellungen") { start.einstellungen() }.keyboardShortcut(",") } }
    }
}

@MainActor
final class Start: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let modell = Modell()
    private var fenster: NSWindow?
    private var eintrag: NSStatusItem?
    private let menue = NSPopover()
    private var abos: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_: Notification) {
        Laufend.modell = modell
        leiste()
        modell.starten()
        if CommandLine.arguments.contains("--einstellungen") || !modell.eingerichtet { einstellungen() }
    }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { einstellungen(); return false }

    /// Eigener Eintrag statt MenuBarExtra: nur ein Popover hat den Pfeil zum Symbol.
    private func leiste() {
        let e = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        eintrag = e
        menue.behavior = .transient
        menue.delegate = self
        guard let k = e.button else { return }
        k.target = self
        k.action = #selector(menueUmschalten)
        // Beim Loslassen wäre das Menü schon zu und ginge gleich wieder auf.
        k.sendAction(on: [.leftMouseDown, .rightMouseDown])
        modell.leiste.$bild.sink { [weak k] in k?.image = $0 }.store(in: &abos)
        modell.leiste.$ansage.sink { [weak k] in k?.setAccessibilityLabel($0) }.store(in: &abos)
    }

    @objc private func menueUmschalten() {
        guard let k = eintrag?.button else { return }
        if menue.isShown { menue.performClose(nil); return }
        let c = NSHostingController(rootView: Menue(modell: modell) { [weak self] in self?.menue.performClose(nil); self?.einstellungen() })
        c.sizingOptions = .preferredContentSize
        menue.contentViewController = c
        NSApp.activate(ignoringOtherApps: true)
        menue.show(relativeTo: k.bounds, of: k, preferredEdge: .minY)
        c.view.window?.makeKey()
        // Erst nach dem Klick, sonst nimmt macOS die Hervorhebung gleich zurück.
        DispatchQueue.main.async { [weak self] in if self?.menue.isShown == true { k.highlight(true) } }
    }

    func popoverDidClose(_: Notification) {
        eintrag?.button?.highlight(false)
        // Geschlossen braucht das Menü weder Speicher noch Rechenzeit.
        menue.contentViewController = nil
    }

    /// Eigenes Fenster: die Settings-Szene kommt bei Menüleisten-Apps nicht zuverlässig nach vorn.
    func einstellungen() {
        if fenster == nil {
            let c = NSHostingController(rootView: EinstellungenAnsicht(titel: { [weak self] in self?.fenster?.title = $0 }, modell: modell))
            c.sceneBridgingOptions = [.toolbars]
            let f = NSWindow(contentViewController: c)
            f.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            f.toolbarStyle = .unified
            f.isReleasedWhenClosed = false
            f.setContentSize(NSSize(width: 780, height: min(660, (NSScreen.main?.visibleFrame.height ?? 660) - 40)))
            f.center()
            fenster = f
        }
        NSApp.activate(ignoringOtherApps: true)
        fenster?.makeKeyAndOrderFront(nil)
        // Sonst landet Getipptes unbemerkt im ersten Textfeld.
        DispatchQueue.main.async { [weak self] in self?.fenster?.makeFirstResponder(nil) }
    }
}

import SwiftUI

@main
struct ImmichWallApp: App {
    @NSApplicationDelegateAdaptor(Start.self) private var start

    var body: some Scene {
        MenuBarExtra {
            Menue(modell: start.modell) { start.einstellungen() }
        } label: {
            LeistenSymbol(leiste: start.modell.leiste)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class Start: NSObject, NSApplicationDelegate {
    let modell = Modell()
    private var fenster: NSWindow?

    func applicationDidFinishLaunching(_: Notification) {
        modell.starten()
        if CommandLine.arguments.contains("--einstellungen") || !modell.eingerichtet { einstellungen() }
    }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { einstellungen(); return false }

    /// Eigenes Fenster: die Settings-Szene kommt bei Menüleisten-Apps nicht zuverlässig nach vorn.
    func einstellungen() {
        if fenster == nil {
            let c = NSHostingController(rootView: EinstellungenAnsicht(modell: modell))
            c.sceneBridgingOptions = [.title, .toolbars]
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

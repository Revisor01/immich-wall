import AppKit
import Carbon.HIToolbox
import SwiftUI
import ImmichWallKern

/// Systemweite Kürzel über Carbon: braucht keine Bedienungshilfen-Freigabe.
@MainActor
final class Tastenkuerzel {
    private var angemeldet: [EventHotKeyRef] = []
    private var namen: [UInt32: String] = [:]
    private var aktion: ((String) -> Void)?
    private var empfaenger: EventHandlerRef?

    /// Liefert die Namen, deren Kürzel schon ein anderes Programm hält.
    func anmelden(_ kuerzel: [String: Kuerzel], aktion: @escaping (String) -> Void) -> Set<String> {
        self.aktion = aktion
        angemeldet.forEach { UnregisterEventHotKey($0) }
        angemeldet = []; namen = [:]
        if empfaenger == nil {
            var art = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetEventDispatcherTarget(), { _, ereignis, zeiger in
                var id = EventHotKeyID()
                GetEventParameter(ereignis, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                let selbst = Unmanaged<Tastenkuerzel>.fromOpaque(zeiger!).takeUnretainedValue()
                let nummer = id.id
                MainActor.assumeIsolated { if let n = selbst.namen[nummer] { selbst.aktion?(n) } }
                return noErr
            }, 1, &art, Unmanaged.passUnretained(self).toOpaque(), &empfaenger)
        }
        var belegt: Set<String> = []
        for (i, (name, k)) in kuerzel.sorted(by: { $0.key < $1.key }).enumerated() {
            var ref: EventHotKeyRef?
            let nummer = UInt32(i + 1)
            let e = RegisterEventHotKey(k.taste, k.zusatz, EventHotKeyID(signature: 0x5742_4C44, id: nummer), GetEventDispatcherTarget(), 0, &ref)
            if e == noErr, let ref { angemeldet.append(ref); namen[nummer] = name } else { belegt.insert(name) }
        }
        return belegt
    }
}

struct KuerzelFeld: View {
    @Binding var kuerzel: Kuerzel?
    let belegt: Bool
    @State private var lauscht = false
    @State private var horcher: Any?

    var body: some View {
        HStack(spacing: 6) {
            if belegt { Text("Schon belegt").font(.caption).foregroundStyle(.secondary) }
            Button(lauscht ? String(localized: "Tasten drücken") : (kuerzel?.anzeige ?? String(localized: "Festlegen"))) { lauscht ? beenden() : beginnen() }
                .monospacedDigit()
            if kuerzel != nil, !lauscht {
                Button { kuerzel = nil } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless).foregroundStyle(.secondary).help("Kürzel entfernen").accessibilityLabel("Kürzel entfernen")
            }
        }
        .onDisappear(perform: beenden)
    }

    private func beginnen() {
        lauscht = true
        horcher = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            let m = e.modifierFlags.intersection([.command, .option, .control, .shift])
            if e.keyCode == UInt16(kVK_Escape), m.isEmpty { beenden(); return nil }
            // Ohne Befehl, Wahl oder Ctrl würde das Kürzel normales Tippen abfangen.
            guard !m.intersection([.command, .option, .control]).isEmpty else { NSSound.beep(); return nil }
            var z: UInt32 = 0, text = ""
            if m.contains(.control) { z |= UInt32(controlKey); text += "⌃" }
            if m.contains(.option) { z |= UInt32(optionKey); text += "⌥" }
            if m.contains(.shift) { z |= UInt32(shiftKey); text += "⇧" }
            if m.contains(.command) { z |= UInt32(cmdKey); text += "⌘" }
            let sonder: [Int: String] = [kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Space: String(localized: "Leertaste"), kVK_Return: "↩", kVK_Delete: "⌫", kVK_Tab: "⇥"]
            kuerzel = Kuerzel(taste: UInt32(e.keyCode), zusatz: z, anzeige: text + (sonder[Int(e.keyCode)] ?? e.charactersIgnoringModifiers?.uppercased() ?? "?"))
            beenden()
            return nil
        }
    }

    private func beenden() {
        lauscht = false
        if let h = horcher { NSEvent.removeMonitor(h) }
        horcher = nil
    }
}

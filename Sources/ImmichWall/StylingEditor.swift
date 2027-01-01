import SwiftUI
import ImmichWallKern

/// Eigenes Styling mit großer Vorschau; jede Änderung erscheint sofort auch auf dem Schreibtisch.
struct StylingEditor: View {
    @ObservedObject var modell: Modell
    @Environment(\.dismiss) private var schliessen

    private enum Feld: Hashable { case oben, titel, unten }
    @FocusState private var aktiv: Feld?
    @State private var zuletzt = Feld.titel

    private var s: Binding<Styling> { $modell.einstellungen.beschriftung.eigenes }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                SchildVorschau(modell: modell)
                HStack(spacing: 12) {
                    Menu("Vorlage laden") {
                        ForEach(Beschriftung.Stil.allCases.filter { $0 != .eigen }, id: \.self) { v in Button(v.name) { s.wrappedValue = .vorlage(v) } }
                    }
                    .fixedSize()
                    Text("Ersetzt dein aktuelles Styling.").font(.callout).foregroundStyle(.secondary)
                }
                Picker("Position", selection: $modell.einstellungen.beschriftung.ecke) { ForEach(Beschriftung.Ecke.allCases, id: \.self) { Text($0.name) } }.fixedSize()
                Slider(value: $modell.einstellungen.beschriftung.groesse, in: 0.6...1.6, step: 0.1) { Text("Alles zusammen") } minimumValueLabel: { Text("Klein") } maximumValueLabel: { Text("Groß") }
                Spacer(minLength: 0)
                HStack { Spacer(); Button("Fertig") { schliessen() }.keyboardShortcut(.defaultAction) }
            }
            .padding(20)
            .frame(width: 560)
            regler.frame(width: 400)
        }
        .frame(height: 560)
    }

    private var regler: some View {
        Form {
            Section {
                TextField("Obere Zeile", text: s.oben, prompt: Text("leer")).focused($aktiv, equals: .oben)
                TextField("Titel", text: s.titel, prompt: Text("leer")).focused($aktiv, equals: .titel)
                TextField("Untere Zeile", text: s.unten, prompt: Text("leer")).focused($aktiv, equals: .unten)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Einfügen in „\(feldname)“").font(.callout).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        ForEach(["Album", "Datum", "Tag", "Monat", "Jahr", "Ort"], id: \.self) { n in
                            Button(Sprache.wort(n)) { einfuegen(Styling.platzhalter(n.lowercased())) }.help(Styling.platzhalter(n.lowercased()))
                        }
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("Großer Tag daneben", isOn: s.grosserTag)
                if s.wrappedValue.grosserTag { schieber("Größe des Tages", s.tagGroesse, 60...320) }
            } header: { Text("Inhalt") } footer: {
                Text("Eigener Text geht auch, zum Beispiel „Damals in {ort}“.").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section("Titel") {
                SchriftWahl(schrift: s.titelSchrift)
                schieber("Größe", s.titelGroesse, 20...200)
                schieber("Laufweite", s.titelSperrung, -6...20)
                Toggle("Großbuchstaben", isOn: s.titelVersalien)
            }
            Section("Kleine Zeilen") {
                SchriftWahl(schrift: s.textSchrift)
                schieber("Größe", s.textGroesse, 10...80)
                schieber("Laufweite", s.textSperrung, -3...12)
                Toggle("Großbuchstaben", isOn: s.textVersalien)
                schieber("Zeilenabstand", s.abstand, -20...50)
                Toggle("Linie dazwischen", isOn: s.linie)
            }
            Section("Farbe und Wirkung") {
                Toggle("Farbe passt sich dem Bild an", isOn: s.farbeAutomatisch)
                if !s.wrappedValue.farbeAutomatisch { farbe("Schriftfarbe", s.farbe) }
                schieber("Schatten", s.schatten, 0...1)
                schieber("Deckkraft", s.deckkraft, 0.2...1)
                schieber("Drehung", s.drehung, -15...15)
                schieber("Abstand zum Rand", s.rand, 0...200)
            }
            Section("Kasten") {
                Toggle("Kasten hinter der Schrift", isOn: s.kasten)
                if s.wrappedValue.kasten {
                    farbe("Farbe", s.kastenFarbe)
                    schieber("Deckkraft", s.kastenDeckkraft, 0.1...1)
                    schieber("Rundung", s.kastenRundung, 0...80)
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: aktiv) { if let aktiv { zuletzt = aktiv } }
    }

    private var feldname: String {
        switch zuletzt { case .oben: String(localized: "Obere Zeile"); case .titel: String(localized: "Titel"); case .unten: String(localized: "Untere Zeile") }
    }

    /// An die Schreibmarke; ist alles markiert, wie nach dem Anspringen des Felds, wird angehängt statt ersetzt.
    private func einfuegen(_ platzhalter: String) {
        if aktiv != nil, let t = NSApp.keyWindow?.firstResponder as? NSTextView {
            var wo = t.selectedRange()
            let laenge = (t.string as NSString).length
            if wo.length == laenge { wo = NSRange(location: laenge, length: 0) }
            let vor = wo.location > 0 ? (t.string as NSString).substring(with: NSRange(location: wo.location - 1, length: 1)) : " "
            t.insertText((vor == " " ? "" : " ") + platzhalter, replacementRange: wo)
            return
        }
        let w: WritableKeyPath<Styling, String> = switch zuletzt { case .oben: \.oben; case .titel: \.titel; case .unten: \.unten }
        let alt = s.wrappedValue[keyPath: w]
        s.wrappedValue[keyPath: w] = alt.isEmpty || alt.hasSuffix(" ") ? alt + platzhalter : alt + " " + platzhalter
    }

    private func schieber(_ t: LocalizedStringKey, _ w: Binding<Double>, _ b: ClosedRange<Double>) -> some View { Slider(value: w, in: b) { Text(t) } }

    private func farbe(_ t: LocalizedStringKey, _ hex: Binding<String>) -> some View {
        ColorPicker(t, selection: Binding(get: { Color(hex: hex.wrappedValue) }, set: { hex.wrappedValue = $0.hex }), supportsOpacity: false)
    }
}

/// Alle auf dem Mac installierten Schriften, Familie und Schnitt getrennt.
struct SchriftWahl: View {
    @Binding var schrift: String
    private static let familien = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    private var familie: String { NSFont(name: schrift, size: 12)?.familyName ?? "" }

    private func schnitte(_ f: String) -> [(name: String, stil: String)] {
        (NSFontManager.shared.availableMembers(ofFontFamily: f) ?? []).compactMap { m in
            guard let n = m[0] as? String, let s = m[1] as? String else { return nil }
            return (n, s)
        }
    }

    var body: some View {
        Picker("Schrift", selection: Binding(get: { familie }, set: { f in
            let alle = schnitte(f)
            schrift = (alle.first { ["Regular", "Roman", "Book", "Medium"].contains($0.stil) } ?? alle.first)?.name ?? schrift
        })) { ForEach(Self.familien, id: \.self) { Text($0) } }
        let alle = schnitte(familie)
        if alle.count > 1 { Picker("Schnitt", selection: $schrift) { ForEach(alle, id: \.name) { Text($0.stil).tag($0.name) } } }
    }
}

extension Color {
    var hex: String {
        let f = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return String(format: "#%02X%02X%02X", Int((f.redComponent * 255).rounded()), Int((f.greenComponent * 255).rounded()), Int((f.blueComponent * 255).rounded()))
    }
}

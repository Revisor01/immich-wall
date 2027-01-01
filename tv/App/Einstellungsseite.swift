import ImmichWallKern
import SwiftUI

struct EinstellungenSeite: View {
    @State private var modell = Modell.eins
    @State private var abmelden = false
    @State private var sichern = false
    @State private var name = ""
    private static let jahr = Calendar.current.component(.year, from: Date())

    static func dauer(_ s: Int) -> String {
        s == 0 ? String(localized: "Nie") : Duration.seconds(s).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide).locale(Locale(identifier: Sprache.kuerzel)))
    }

    /// „2015 bis 2020“, „ab 2015“; nil ohne Eingrenzung.
    static func jahre(_ e: Einstellungen) -> String? {
        switch (e.jahrVon, e.jahrBis) {
        case (nil, nil): nil
        case (let a?, nil): String(localized: "ab \(String(a))")
        case (nil, let b?): String(localized: "bis \(String(b))")
        case (let a?, let b?): a == b ? String(a) : "\(min(a, b)) – \(max(a, b))"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bilder") {
                    Picker("Bilder nach", selection: $modell.fern.wand.motivwahl) { ForEach(Motivwahl.waehlbar, id: \.self) { Text(WandbildSeite.name($0)).tag($0) } }
                    if modell.fern.wand.motivwahl == .personen { ziel("Personen", modell.fern.wand.personenNamen.joined(separator: ", ")) { MehrfachWahl(art: .personen) } }
                    if modell.fern.wand.motivwahl == .alben { ziel("Alben", modell.fern.wand.alben.map(\.name).joined(separator: ", ")) { MehrfachWahl(art: .alben) } }
                    if modell.fern.wand.motivwahl == .eigene || modell.fern.wand.motivwahl == .beides { ziel("Eigene Schlagwörter", modell.fern.wand.eigeneWoerter.joined(separator: ", ")) { MotiveWahl() } }
                    if modell.fern.wand.motivwahl.nutztKirchenjahr { Schalter(titel: "Eigene Motive an Feiertagen", an: $modell.fern.wand.feiertage) }
                    Schalter(titel: "Nur Favoriten aus Immich", an: $modell.fern.wand.nurFavoriten)
                    Picker("Ab Jahr", selection: $modell.fern.wand.jahrVon) { jahreswahl }
                    Picker("Bis Jahr", selection: $modell.fern.wand.jahrBis) { jahreswahl }
                    if modell.fern.wand.motivwahl != .rueckblick { wahl("Jahreszeit", $modell.fern.wand.jahreszeit, \.name) }
                    if modell.fern.wand.motivwahl != .personen { wahl("Menschen", $modell.fern.wand.menschen, \.name) }
                    Picker("Helligkeit", selection: $modell.fern.wand.helligkeit) { ForEach(Helligkeit.allCases.filter { $0 != .wieSystem }, id: \.self) { Text($0.name).tag($0) } }
                    wahl("Format", $modell.fern.wand.format, \.name)
                }
                .pickerStyle(.navigationLink)
                Section {
                    ForEach(modell.fern.wand.profile) { p in
                        Menu(p.name) {
                            Button("Anwenden") { modell.fern.wand = p.angewandt(auf: modell.fern.wand) }
                            Button("Löschen", role: .destructive) { modell.fern.wand.profile.removeAll { $0.id == p.id } }
                        }
                    }
                    Button("Jetzige Auswahl sichern …") { name = ""; sichern = true }
                } header: { Text("Gesicherte Auswahl") }
                Section("Ablauf") {
                    Picker("Neues Bild alle", selection: $modell.fern.sekunden) { ForEach(Fernsehen.takte, id: \.self) { Text(Self.dauer($0)).tag($0) } }
                    wahl("Übergang", $modell.fern.wand.uebergang, \.name)
                    wahl("Bewegung im Bild", $modell.fern.wand.bewegung, \.name)
                    Picker("Bilder auf einmal", selection: $modell.fern.wand.raster) { ForEach(1...Raster.hoechstens, id: \.self) { Text($0.formatted()).tag($0) } }
                    if modell.fern.wand.raster > 1 { Schalter(titel: "Fugen zwischen den Bildern", an: $modell.fern.wand.rasterFugen) }
                    wahl("Schärfe", $modell.fern.schaerfe, \.name)
                }
                .pickerStyle(.navigationLink)
                Section("Beschriftung") {
                    Schalter(titel: "Beschriftung zeigen", an: $modell.fern.wand.beschriftung.an)
                    if modell.fern.wand.beschriftung.an {
                        Picker("Stil", selection: $modell.fern.wand.beschriftung.stil) { ForEach(Beschriftung.Stil.allCases.filter { $0 != .eigen }, id: \.self) { Text($0.name).tag($0) } }
                        wahl("Ecke", $modell.fern.wand.beschriftung.ecke, \.name)
                        Picker("Größe", selection: $modell.fern.wand.beschriftung.groesse) {
                            Text("Klein").tag(1.0); Text("Mittel").tag(1.3); Text("Groß").tag(1.6)
                        }
                        Schalter(titel: "Album", an: $modell.fern.wand.beschriftung.album)
                        Schalter(titel: "Datum", an: $modell.fern.wand.beschriftung.datum)
                        Schalter(titel: "Ort", an: $modell.fern.wand.beschriftung.ort)
                    }
                    Schalter(titel: "Uhrzeit zeigen", an: $modell.fern.uhr)
                }
                .pickerStyle(.navigationLink)
                Section {
                    Picker("Wandbild nach Ruhe von", selection: $modell.fern.ruhezeit) { ForEach(Fernsehen.ruhezeiten, id: \.self) { Text(Self.dauer($0)).tag($0) } }
                    Schalter(titel: "Beim Öffnen gleich das Wandbild", an: $modell.fern.beimOeffnen)
                } header: { Text("Bildschirmschoner") } footer: {
                    Text("Apple TV lässt als Bildschirmschoner nur die eigenen zu. Solange diese App offen ist, übernimmt das Wandbild diese Aufgabe; jede Taste führt zurück. Wähle eine kürzere Zeit als in den Einstellungen von Apple TV, sonst kommt dessen Bildschirmschoner zuerst.").foregroundStyle(Color(white: 0.68))
                }
                .pickerStyle(.navigationLink)
                Section {
                    wahl("Auf dem Startbildschirm", $modell.fern.regal, \.name)
                } footer: { Text("Liegt die App in der obersten Reihe, zeigt Apple TV darüber Fotos, auch wenn die App zu ist. Alle im Raum können sie sehen.").foregroundStyle(Color(white: 0.68)) }
                .pickerStyle(.navigationLink)
                Section {
                    LabeledContent("Server", value: modell.zugang.immichURL?.host() ?? "")
                    Button("Abmelden") { abmelden = true }.accessibilityIdentifier("abmelden")
                } header: { Text("Zugang") } footer: { Text("Rechte des API-Schlüssels: \(Quellen.rechte.joined(separator: ", ")).").foregroundStyle(Color(white: 0.68)) }
                Section {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                } footer: { Text("Kein offizielles Programm von Immich. Quelltext: github.com/Revisor01/immich-wall").foregroundStyle(Color(white: 0.68)) }
            }
        }
        .alert("Abmelden?", isPresented: $abmelden) {
            Button("Abmelden", role: .destructive) { modell.abmelden() }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text("Die App vergisst Adresse und Schlüssel. In Immich bleibt der Schlüssel stehen, dort kannst du ihn löschen.") }
        .alert("Auswahl sichern", isPresented: $sichern) {
            TextField("Name", text: $name)
            Button("Sichern") {
                let n = name.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { modell.fern.wand.profile.append(Profil(name: n, aus: modell.fern.wand)) }
            }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    @ViewBuilder private var jahreswahl: some View {
        Text("Egal").tag(Int?.none)
        ForEach((1950...Self.jahr).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) }
    }

    private func ziel(_ t: LocalizedStringKey, _ wert: String, @ViewBuilder _ zu: () -> some View) -> some View {
        NavigationLink { zu() } label: { LabeledContent(t) { Text(wert).lineLimit(1) } }
    }

    private func wahl<T: Hashable & CaseIterable>(_ t: LocalizedStringKey, _ b: Binding<T>, _ name: KeyPath<T, String>) -> some View where T.AllCases: RandomAccessCollection {
        Picker(t, selection: b) { ForEach(T.allCases, id: \.self) { Text($0[keyPath: name]).tag($0) } }
    }
}

/// Der Schalter von SwiftUI blieb im Simulator auch auf Deutsch bei „On“ und „Off“.
struct Schalter: View {
    let titel: LocalizedStringKey
    @Binding var an: Bool

    var body: some View {
        Button { an.toggle() } label: { LabeledContent(titel) { Text(an ? "An" : "Aus") } }
            .accessibilityAddTraits(.isToggle)
    }
}

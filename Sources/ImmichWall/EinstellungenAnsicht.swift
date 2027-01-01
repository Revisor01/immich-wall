import SwiftUI
import ImmichWallKern

struct EinstellungenAnsicht: View {
    var titel: (String) -> Void = { _ in }
    @ObservedObject var modell: Modell
    @State private var albenOffen = false
    @State private var personenOffen = false
    @State private var stylingOffen = false
    @State private var zugangOffen = false
    #if UNSPLASH
    @State private var sucheOffen = false
    #endif

    private enum Bereich: CaseIterable {
        case bilder, anordnung, wechsel, beschriftung, allgemein, ueber
        var name: String {
            switch self {
            case .bilder: String(localized: "Bilder")
            case .anordnung: String(localized: "Anordnung")
            case .wechsel: String(localized: "Wechsel")
            case .beschriftung: String(localized: "Beschriftung")
            case .allgemein: String(localized: "Allgemein")
            case .ueber: String(localized: "Über")
            }
        }
        var symbol: String {
            switch self {
            case .bilder: "photo.on.rectangle.angled"
            case .anordnung: "rectangle.3.group"
            case .wechsel: "clock.arrow.circlepath"
            case .beschriftung: "textformat"
            case .allgemein: "gearshape"
            case .ueber: "info.circle"
            }
        }
    }
    @State private var bereich = Bereich.bilder
    @State private var probe = 0
    @State private var profilname = ""

    var body: some View {
        NavigationSplitView {
            List(Bereich.allCases, id: \.self, selection: Binding(get: { bereich }, set: { if let n = $0 { bereich = n } })) { b in
                Label(b.name, systemImage: b.symbol)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            VStack(spacing: 0) {
                // Steht über der Liste, damit jede Änderung beim Einstellen zu sehen ist.
                if bereich == .beschriftung, modell.einstellungen.beschriftung.an {
                    SchildVorschau(modell: modell).frame(width: 400).padding(.top, 20)
                }
                Form {
                    switch bereich {
                    case .bilder: if !modell.eingerichtet { einrichten }; motive; if modell.einstellungen.motivwahl.istMotiv { quellen }; filter; profile
                    case .anordnung: raster; groesse; bildschirme
                    case .wechsel: zeitplan; uebergang; bewegung
                    case .beschriftung: beschriftung
                    case .allgemein: allgemein; zugaenge; kuerzel
                    case .ueber: ueber
                    }
                }
                .formStyle(.grouped)
                // Je Bereich eine eigene Liste, sonst bleibt die Rollposition des vorigen stehen.
                .id(bereich)
            }
            .navigationTitle(bereich.name)
            // Beim ersten Öffnen reicht SwiftUI den Titel nicht immer an das Fenster weiter.
            .task(id: bereich) { titel(bereich.name) }
        }
        .frame(minWidth: 720, minHeight: 440)
        .sheet(isPresented: $zugangOffen) { ZugangAnsicht(modell: modell) }
        #if UNSPLASH
        .sheet(isPresented: $sucheOffen) { UnsplashSuche(modell: modell) }
        #endif
        .onAppear { if !modell.eingerichtet { zugangOffen = true } }
        .sheet(isPresented: $albenOffen) { AlbenAuswahl(modell: modell) }
        .sheet(isPresented: $personenOffen) { PersonenAuswahl(modell: modell) }
        .sheet(isPresented: $stylingOffen) { StylingEditor(modell: modell) }
    }

    private var einrichten: some View {
        Section {
            LabeledContent {
                Button("Einrichten") { zugangOffen = true }.buttonStyle(.borderedProminent)
            } label: {
                Text("Noch nicht verbunden")
                #if UNSPLASH
                Text("Verbinde Immich oder Unsplash, dann kommt das erste Bild.")
                #else
                Text("Verbinde Immich, dann kommt das erste Bild.")
                #endif
            }
        }
    }

    private var allgemein: some View {
        Section {
            Toggle("Bei der Anmeldung starten", isOn: Binding(get: { modell.startetMit }, set: { modell.startetMit = $0 }))
            if !modell.stand.gesperrt.isEmpty {
                LabeledContent(modell.stand.gesperrt.count == 1 ? "1 gesperrtes Bild" : "\(modell.stand.gesperrt.count) gesperrte Bilder") { Button("Wieder erlauben") { modell.sperrenAufheben() } }
            }
        }
    }

    @ViewBuilder private var ueber: some View {
        Section {
            VStack(spacing: 4) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
                Text("Immich Wall").font(.title2.weight(.semibold))
                Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8)
        }
        Section {
            #if UNSPLASH
            Text("Deine Fotos kommen von deinem Server mit Immich, der freien Fotoverwaltung zum Selbstbetreiben. Weitere Bilder stammen von den Fotografinnen und Fotografen bei Unsplash.")
            #else
            Text("Deine Fotos kommen von deinem Server mit Immich, der freien Fotoverwaltung zum Selbstbetreiben.")
            #endif
            LabeledContent("Immich") { Link("immich.app", destination: URL(string: "https://immich.app")!) }
            #if UNSPLASH
            LabeledContent("Unsplash") { Link("unsplash.com", destination: Quellen.mitHerkunft(URL(string: "https://unsplash.com")!)) }
            #endif
            LabeledContent("Quelltext und Hilfe") { Link("Immich Wall auf GitHub", destination: URL(string: "https://github.com/Revisor01/immich-wall")!) }
        } footer: {
            VStack(spacing: 14) {
                #if UNSPLASH
                Text("Immich Wall ist ein eigenständiges Projekt und gehört weder zu Immich noch zu Unsplash.").multilineTextAlignment(.center)
                #else
                Text("Immich Wall ist ein eigenständiges Projekt und gehört nicht zu Immich.").multilineTextAlignment(.center)
                #endif
                fuss
            }
            .font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 8)
        }
    }

    private var motive: some View {
        Section {
            Picker("Bilder nach", selection: $modell.einstellungen.motivwahl) { ForEach(Motivwahl.waehlbar, id: \.self) { Text($0.name) } }
            if modell.einstellungen.nachPersonen {
                LabeledContent("Personen") {
                    gesichter
                    Text(modell.einstellungen.personen.isEmpty ? String(localized: "Noch niemand gewählt") : modell.einstellungen.personenNamen.joined(separator: ", ")).lineLimit(3)
                    Button("Auswählen") { personenOffen = true }
                }
                if modell.einstellungen.personenNamen.count > 1 {
                    Picker("Auf dem Foto", selection: $modell.einstellungen.personenZusammen) {
                        Text("Mindestens eine davon").tag(false)
                        Text("Alle zusammen").tag(true)
                    }
                }
            } else if modell.einstellungen.motivwahl == .alben {
                LabeledContent("Alben") {
                    Text(modell.einstellungen.alben.isEmpty ? String(localized: "Noch keins gewählt") : modell.einstellungen.alben.map(\.name).joined(separator: ", ")).lineLimit(3)
                    Button("Auswählen") { albenOffen = true }
                }
            } else if modell.einstellungen.motivwahl == .sammlungen {
                #if UNSPLASH
                sammlungen
                #endif
            } else if modell.einstellungen.motivwahl.istMotiv {
                if modell.einstellungen.motivwahl != .kirchenjahr {
                    WortFeld(titel: "Eigene Schlagwörter", woerter: $modell.einstellungen.eigeneWoerter, leer: "Nordsee, Nebel, Leuchtturm")
                    #if UNSPLASH
                    LabeledContent("Schlagwörter ausprobieren") { Button("Bei Unsplash suchen") { sucheOffen = true }.disabled(!modell.zugang.hatUnsplash) }
                    #endif
                }
                if modell.einstellungen.motivwahl != .eigene {
                    Toggle("Eigene Motive an Feiertagen", isOn: $modell.einstellungen.feiertage)
                    DisclosureGroup("Motive je Zeit") {
                        ForEach(Zeit.allCases, id: \.self) { z in
                            WortFeld(titel: z.name, woerter: Binding(
                                get: { modell.einstellungen.motive(fuer: z) },
                                set: { modell.einstellungen.zeitMotive[z.rawValue] = $0.isEmpty || $0 == z.motive ? nil : $0 }), leer: z.motive.joined(separator: ", "))
                        }
                    }
                }
                if modell.einstellungen.motivwahl.nutztKirchenjahr {
                    LabeledContent("Heute, \(modell.heute.titel)") { Text(modell.motiveHeute.joined(separator: ", ")).multilineTextAlignment(.trailing) }
                } else if modell.einstellungen.eigeneWoerter.isEmpty {
                    Text("Trag mindestens ein Schlagwort ein. Bis dahin gelten die Motive des Kirchenjahrs.").foregroundStyle(.secondary)
                }
            }
        } header: { Text("Auswahl") } footer: {
            if !modell.einstellungen.motivwahl.istMotiv {
                #if UNSPLASH
                let herkunft: LocalizedStringKey = modell.einstellungen.motivwahl == .sammlungen ? "Diese Bilder kommen direkt von Unsplash." : "Diese Bilder kommen direkt aus Immich."
                #else
                let herkunft: LocalizedStringKey = "Diese Bilder kommen direkt aus Immich."
                #endif
                Text(herkunft).font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Höchstens vier, sonst bleibt für die Namen kein Platz.
    private var gesichter: some View {
        HStack(spacing: -6) {
            ForEach(modell.einstellungen.personenNamen.prefix(4), id: \.self) { name in
                if let g = modell.einstellungen.personen.lazy.filter({ $0.name == name }).compactMap({ modell.gesichter[$0.id] }).first {
                    Image(nsImage: g).resizable().scaledToFill().frame(width: 24, height: 24).clipShape(Circle())
                        .overlay(Circle().strokeBorder(.background, lineWidth: 1.5))
                }
            }
        }
        .accessibilityHidden(true)
        .task(id: modell.einstellungen.personen.map(\.id)) { await modell.gewaehlteGesichterLaden() }
    }

    #if UNSPLASH
    @ViewBuilder private var sammlungen: some View {
        ForEach($modell.einstellungen.sammlungen) { $s in
            HStack {
                Toggle(isOn: $s.an) {
                    Text(s.name).lineLimit(1)
                    if let n = s.anzahl { Text(s.von.map { "\(n) Bilder, von \($0)" } ?? "\(n) Bilder").lineLimit(1) }
                }
                Button { modell.einstellungen.sammlungen.removeAll { $0.id == s.id } } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless).foregroundStyle(.secondary).help("Sammlung entfernen").accessibilityLabel("Sammlung entfernen")
            }
        }
        LabeledContent(modell.einstellungen.sammlungen.isEmpty ? "Noch keine gemerkt" : "Weitere Sammlungen") {
            Button("Bei Unsplash suchen") { sucheOffen = true }.disabled(!modell.zugang.hatUnsplash)
        }
    }
    #endif

    private var zugaenge: some View {
        Section("Zugänge") {
            LabeledContent("Immich") {
                if modell.zugang.hatImmich { Text(modell.zugang.immichURL?.host() ?? "").lineLimit(1).truncationMode(.middle) }
                Button(modell.zugang.hatImmich ? "Ändern" : "Adresse und Schlüssel eintragen") { zugangOffen = true }
            }
            #if UNSPLASH
            LabeledContent("Unsplash") {
                if modell.zugang.hatUnsplash { Text("Schlüssel eingetragen") }
                Button(modell.zugang.hatUnsplash ? "Ändern" : "Schlüssel eintragen") { zugangOffen = true }
            }
            #endif
        }
    }

    private var quellen: some View {
        Section("Quellen") {
        Toggle("Eigene Fotos aus Immich", isOn: $modell.einstellungen.immich).disabled(!modell.zugang.hatImmich)
        Toggle("Ordner auf dem Mac", isOn: $modell.einstellungen.ordnerAn)
        if modell.einstellungen.ordnerAn {
            LabeledContent("Ordner") {
                Text(modell.einstellungen.ordner.isEmpty ? String(localized: "Keiner gewählt") : (modell.einstellungen.ordner as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
                Button("Auswählen", action: ordnerWaehlen)
            }
        }
        Toggle("Gemerkte Bilder", isOn: $modell.einstellungen.gemerkte)
        #if UNSPLASH
        Toggle("Unsplash", isOn: $modell.einstellungen.unsplash).disabled(!modell.zugang.hatUnsplash)
        if modell.einstellungen.unsplash {
            Toggle("Nur, wenn die anderen nichts Passendes haben", isOn: $modell.einstellungen.unsplashNurErsatz)
        }
        #endif
        if Quellen.aktive(modell.einstellungen).isEmpty { Text("Schalte mindestens eine Quelle ein, sonst bleibt das Bild stehen.").foregroundStyle(.secondary) }
        }
    }

    private var filter: some View {
        Section("Welche Bilder") {
            if !modell.einstellungen.nachPersonen, modell.einstellungen.motivwahl != .sammlungen, modell.einstellungen.immich || !modell.einstellungen.motivwahl.istMotiv {
                Picker(selection: $modell.einstellungen.menschen) { ForEach(Menschen.allCases, id: \.self) { Text($0.name) } } label: {
                    Text("Eigene Fotos")
                    if modell.einstellungen.menschen == .ohne { Text("Die Erkennung kann einzelne Personen übersehen.") }
                }
            }
            if ausImmich { aufnahmezeit }
            Picker("Helligkeit", selection: $modell.einstellungen.helligkeit) { ForEach(Helligkeit.allCases, id: \.self) { Text($0.name) } }
        }
    }

    private var ausImmich: Bool { Quellen.aktive(modell.einstellungen).contains(.immich) }

    @ViewBuilder private var aufnahmezeit: some View {
        Toggle("Nur Favoriten aus Immich", isOn: $modell.einstellungen.nurFavoriten)
        jahr("Ab Jahr", $modell.einstellungen.jahrVon)
        jahr("Bis Jahr", $modell.einstellungen.jahrBis)
        if modell.einstellungen.motivwahl != .rueckblick {
            Picker("Jahreszeit", selection: $modell.einstellungen.jahreszeit) { ForEach(Jahreszeit.allCases, id: \.self) { Text($0.name) } }
        }
    }

    private func jahr(_ titel: LocalizedStringKey, _ wahl: Binding<Int?>) -> some View {
        Picker(titel, selection: wahl) {
            Text("Egal").tag(Int?.none)
            // Ohne Tausenderpunkt.
            ForEach((1950...Calendar.current.component(.year, from: Date())).reversed(), id: \.self) { Text(verbatim: "\($0)").tag(Int?.some($0)) }
        }
    }

    private var profile: some View {
        Section {
            ForEach(modell.einstellungen.profile) { p in
                LabeledContent {
                    Button("Anwenden") { try? modell.anwenden(p.id) }
                    Button { modell.auswahlLoeschen(p.id) } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).help("Bildauswahl löschen").accessibilityLabel("Bildauswahl \(p.name) löschen")
                } label: {
                    Text(p.name)
                    if modell.fokus == p.id { Text("Gilt gerade durch den Fokus") }
                }
            }
            LabeledContent {
                Button("Sichern", action: auswahlSichern).disabled(profilname.trimmingCharacters(in: .whitespaces).isEmpty)
            } label: {
                TextField("Name", text: $profilname, prompt: Text("Aktuelle Auswahl sichern als")).labelsHidden().onSubmit(auswahlSichern)
            }
        } header: { Text("Gesicherte Auswahl") } footer: {
            Text("Im Fokus andere Bilder: in den Systemeinstellungen unter „Fokus“ einen Fokusfilter für Immich Wall hinzufügen. In der App „Kurzbefehle“ steht die Auswahl auch bereit.")
                .font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func auswahlSichern() {
        let n = profilname.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        modell.auswahlSichern(n)
        profilname = ""
    }

    private var groesse: some View {
        Section("Format und Größe") {
            Picker("Format", selection: $modell.einstellungen.format) { ForEach(Bildformat.allCases, id: \.self) { Text($0.name) } }
            Picker("Mindestgröße", selection: $modell.einstellungen.mindestbreite) {
                Text("Klein (2560 Punkte)").tag(2560)
                Text("4K (3840 Punkte)").tag(3840)
                Text("5K (5120 Punkte)").tag(5120)
                Text("6K (6016 Punkte)").tag(6016)
            }
        }
    }

    private var zeitplan: some View {
        Section("Zeitplan") {
            Picker("Neues Bild", selection: $modell.einstellungen.takt) { ForEach(Takt.allCases, id: \.self) { Text($0.name) } }
            if modell.einstellungen.takt == .eigener {
                LabeledContent {
                    HStack(spacing: 6) {
                        TextField("Abstand", value: Binding(get: { modell.einstellungen.abstand }, set: { modell.einstellungen.abstand = min(max(1, $0), 999) }), format: .number.grouping(.never))
                            .labelsHidden().multilineTextAlignment(.trailing).frame(width: 48)
                        Stepper("Abstand", value: $modell.einstellungen.abstand, in: 1...999).labelsHidden()
                        Picker("Einheit", selection: $modell.einstellungen.abstandEinheit) { ForEach(Einheit.allCases, id: \.self) { Text($0.name) } }.labelsHidden().fixedSize()
                    }
                } label: {
                    Text("Alle")
                    #if UNSPLASH
                    if modell.einstellungen.eigenerAbstand < 300, Quellen.aktive(modell.einstellungen).contains(.unsplash) { Text("Unsplash begrenzt die Abfragen je Stunde.") }
                    #endif
                }
            }
            if modell.einstellungen.takt != .vonHand { Toggle("Countdown in der Menüleiste", isOn: $modell.einstellungen.countdown) }
        }
    }

    private var uebergang: some View {
        Section("Übergang") {
            Picker(selection: $modell.einstellungen.uebergang) { ForEach(Uebergang.allCases, id: \.self) { Text($0.name) } } label: {
                Text("Neues Bild erscheint")
                if Einblendung.bewegungReduzieren, !modell.einstellungen.uebergang.ruhig { Text("In macOS ist „Bewegung reduzieren“ an, deshalb laufen nur ruhige Übergänge.") }
            }
            if modell.einstellungen.uebergang != .ohne {
                Button { probe += 1 } label: {
                    UebergangVorschau(art: modell.einstellungen.uebergang, bild: modell.vorschau, mal: probe)
                        .aspectRatio(16 / 10, contentMode: .fit).frame(width: 240).frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain).help("Anklicken spielt den Übergang noch einmal").accessibilityLabel("Übergang abspielen")
            }
        }
    }

    private var bewegung: some View {
        Section("Bewegung") {
            Picker("Bewegung im Bild", selection: $modell.einstellungen.bewegung) { ForEach(Bewegung.allCases, id: \.self) { Text($0.name) } }
            if modell.einstellungen.bewegung != .aus {
                Toggle(isOn: $modell.einstellungen.bewegungImAkku) {
                    Text("Auch im Akkubetrieb")
                    if let r = modell.bewegungRuht { Text(r) }
                }
            }
        }
    }

    private var raster: some View {
        Section("Raster") {
            Picker("Bilder im Raster", selection: $modell.einstellungen.raster) {
                Text("Nur eins").tag(1)
                ForEach(2...Raster.hoechstens, id: \.self) { Text("\($0) Bilder").tag($0) }
            }
            if modell.einstellungen.raster > 1 { Toggle("Schmale Fugen dazwischen", isOn: $modell.einstellungen.rasterFugen) }
        }
    }

    private var bildschirme: some View {
        Section("Bildschirme") {
            Picker(selection: $modell.einstellungen.verteilung) { ForEach(Verteilung.allCases, id: \.self) { Text($0.name) } } label: {
                Text("Mehrere Bildschirme")
                if modell.schirmzahl < 2 { Text("Wirkt, sobald ein zweiter angeschlossen ist.") }
            }
            Toggle(isOn: $modell.einstellungen.alleSchreibtische) {
                Text("Auf allen Schreibtischen")
                Text("Gemeint sind die Spaces in Mission Control.")
            }
        }
    }

    @ViewBuilder private var beschriftung: some View {
        Section { Toggle("Album, Datum und Ort anzeigen", isOn: $modell.einstellungen.beschriftung.an) }
        if modell.einstellungen.beschriftung.an {
            Section("Aussehen") {
                Picker("Schrift", selection: $modell.einstellungen.beschriftung.stil) { ForEach(Beschriftung.Stil.allCases, id: \.self) { Text($0.name) } }
                LabeledContent(modell.einstellungen.beschriftung.stil == .eigen ? "Schriften, Farben, Inhalt" : "Diesen Stil selbst umbauen") {
                    Button("Anpassen", action: anpassen)
                }
                Picker("Position", selection: $modell.einstellungen.beschriftung.ecke) { ForEach(Beschriftung.Ecke.allCases, id: \.self) { Text($0.name) } }
                Slider(value: $modell.einstellungen.beschriftung.groesse, in: 0.6...1.6, step: 0.1) { Text("Größe") } minimumValueLabel: { Text("Klein") } maximumValueLabel: { Text("Groß") }
            }
            Section("Inhalt") {
                Toggle("Album", isOn: $modell.einstellungen.beschriftung.album)
                Toggle("Aufnahmedatum", isOn: $modell.einstellungen.beschriftung.datum)
                Toggle("Ort", isOn: $modell.einstellungen.beschriftung.ort)
                #if UNSPLASH
                Toggle("Motiv und Name bei Unsplash", isOn: $modell.einstellungen.beschriftung.unsplash)
                #endif
            }
        }
    }

    /// Eine Vorlage wird zum Ausgangspunkt des eigenen Stylings; ein vorhandenes eigenes bleibt beim Öffnen unberührt.
    private func anpassen() {
        var b = modell.einstellungen.beschriftung
        if b.stil != .eigen { b.eigenes = .vorlage(b.stil); b.stil = .eigen; modell.einstellungen.beschriftung = b }
        stylingOffen = true
    }

    private var kuerzel: some View {
        Section("Tastenkürzel") {
            ForEach(Modell.Aktion.allCases, id: \.self) { a in
                LabeledContent(a.name) {
                    KuerzelFeld(kuerzel: Binding(get: { modell.einstellungen.kuerzel[a.rawValue] }, set: { modell.einstellungen.kuerzel[a.rawValue] = $0 }), belegt: modell.belegt.contains(a.rawValue))
                }
            }
        }
    }

    private var fuss: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) { Text("Made with"); Image(systemName: "bird").foregroundStyle(.red); Text("in Hennstedt") }
            Text("Friede. Schalom. Salam.").font(.caption2).italic().foregroundStyle(.tertiary)
        }
        .font(.caption).foregroundStyle(.secondary)
    }

    private func ordnerWaehlen() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.prompt = String(localized: "Auswählen")
        if p.runModal() == .OK, let u = p.url { modell.ordnerSetzen(u) }
    }
}

/// Kleines Abbild des Schreibtischs; ohne passendes Foto mit Beispieltext.
struct SchildVorschau: View {
    @ObservedObject var modell: Modell
    var body: some View {
        let w = modell.einstellungen.beschriftung
        let nichts = !w.album && !w.datum && !w.ort
        let a = w.auswahl(modell.aktuelles) ?? (nichts ? nil : Angaben(album: w.album ? String(localized: "Norwegen") : nil, tag: w.datum ? Quellen.tag("2023-08-18") : nil, ort: w.ort ? "Evje" : nil))
        GeometryReader { g in
            ZStack {
                Rectangle().fill(modell.heute.farbe.anzeige.gradient)
                if let v = modell.vorschau { Image(nsImage: v).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }
                if let a {
                    SchildAnsicht(angaben: a, wahl: w, dunkleSchrift: Schild.dunkleSchrift(modell.vorschau, w, g.size), e: g.size.height / 1000 * w.groesse)
                }
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel("Vorschau der Beschriftung")
    }
}

/// Wortliste als Text; übernommen wird erst beim Verlassen, sonst verschwände das Komma beim Tippen.
struct WortFeld: View {
    let titel: String
    @Binding var woerter: [String]
    let leer: String
    @State private var text = ""
    @FocusState private var aktiv: Bool

    var body: some View {
        TextField(titel, text: $text, prompt: Text(leer))
            .focused($aktiv)
            .onAppear { text = woerter.joined(separator: ", ") }
            .onSubmit(uebernehmen)
            .onChange(of: aktiv) { if !aktiv { uebernehmen() } }
            .onDisappear(perform: uebernehmen)
    }

    private func uebernehmen() {
        let neu = Einstellungen.woerter(aus: text)
        if neu != woerter { woerter = neu }
        text = woerter.joined(separator: ", ")
    }
}

struct AlbenAuswahl: View {
    @ObservedObject var modell: Modell
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""

    private var treffer: [Album] { (modell.alben ?? []).filter { suche.isEmpty || $0.albumName.localizedCaseInsensitiveContains(suche) } }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Album suchen", text: $suche).textFieldStyle(.roundedBorder).padding(16)
            Group {
                if let m = modell.albenMeldung { ContentUnavailableView("Alben nicht geladen", systemImage: "wifi.slash", description: Text(m)) }
                else if modell.alben == nil { ProgressView().frame(maxHeight: .infinity) }
                else if modell.alben?.isEmpty == true { ContentUnavailableView("Noch keine Alben", systemImage: "rectangle.stack", description: Text("Lege in Immich ein Album an, dann steht es hier.")) }
                else if treffer.isEmpty { ContentUnavailableView.search(text: suche) }
                else {
                    List(treffer) { a in
                        Toggle(isOn: Binding(
                            get: { modell.einstellungen.alben.contains { $0.id == a.id } },
                            set: { an in if an { modell.einstellungen.alben.append(AlbumWahl(id: a.id, name: a.albumName)) } else { modell.einstellungen.alben.removeAll { $0.id == a.id } } })) {
                                HStack { Text(a.albumName).lineLimit(1); Spacer(); Text("\(a.assetCount)").foregroundStyle(.secondary).monospacedDigit() }
                            }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                Button("Auswahl leeren") { modell.einstellungen.alben = [] }.disabled(modell.einstellungen.alben.isEmpty)
                Spacer()
                Button("Fertig") { schliessen() }.keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 440, height: 520)
        .onAppear { modell.albenLaden() }
    }
}

struct PersonenAuswahl: View {
    @ObservedObject var modell: Modell
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""

    /// Doppelt geführte Personen stehen einmal da und werden zusammen gewählt.
    private var treffer: [Person] {
        var namen: Set<String> = []
        return (modell.personen ?? []).filter { (suche.isEmpty || $0.name.localizedCaseInsensitiveContains(suche)) && namen.insert($0.name).inserted }
    }

    private func waehlen(_ name: String, _ an: Bool) {
        modell.einstellungen.personen.removeAll { $0.name == name }
        if an { modell.einstellungen.personen += (modell.personen ?? []).filter { $0.name == name }.map { AlbumWahl(id: $0.id, name: name) } }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Person suchen", text: $suche).textFieldStyle(.roundedBorder).padding(16)
            Group {
                if let m = modell.personenMeldung { ContentUnavailableView("Personen nicht geladen", systemImage: "wifi.slash", description: Text(m)) }
                else if modell.personen == nil { ProgressView().frame(maxHeight: .infinity) }
                else if modell.personen?.isEmpty == true { ContentUnavailableView("Noch niemand mit Namen", systemImage: "person.crop.circle.badge.questionmark", description: Text("Gib Personen in Immich einen Namen, dann stehen sie hier.")) }
                else if treffer.isEmpty { ContentUnavailableView.search(text: suche) }
                else {
                    List(treffer) { p in
                        Toggle(isOn: Binding(
                            get: { modell.einstellungen.personen.contains { $0.name == p.name } },
                            set: { waehlen(p.name, $0) })) {
                                HStack(spacing: 10) {
                                    Group {
                                        if let g = modell.gesichter[p.id] { Image(nsImage: g).resizable().scaledToFill() } else { Circle().fill(.quaternary) }
                                    }
                                    .frame(width: 32, height: 32).clipShape(Circle()).accessibilityHidden(true)
                                    Text(p.name).lineLimit(1)
                                }
                            }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                Button("Auswahl leeren") { modell.einstellungen.personen = [] }.disabled(modell.einstellungen.personen.isEmpty)
                Spacer()
                Button("Fertig") { schliessen() }.keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 440, height: 520)
        .onAppear { modell.personenLaden() }
    }
}

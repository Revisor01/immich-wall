import ImmichWallKern
import SwiftUI

/// Erster Reiter: starten und wählen, welche Bilder laufen.
struct WandbildSeite: View {
    let starten: (Einstellungen?) -> Void
    @State private var modell = Modell.eins
    @State private var hintergrund: UIImage?
    @State private var pfad: [Auswahlziel] = []

    enum Auswahlziel: Hashable { case personen, alben, motive }

    private static let symbole: [(Motivwahl, String)] = [(.zufall, "shuffle"), (.rueckblick, "calendar.badge.clock"), (.personen, "person.2.fill"), (.alben, "rectangle.stack.fill"), (.eigene, "text.magnifyingglass"), (.kirchenjahr, "leaf.fill")]

    var body: some View {
        NavigationStack(path: $pfad) {
            VStack(alignment: .leading, spacing: 46) {
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Wandbild").font(.system(size: 92, weight: .bold))
                    Text(beschreibung).font(.title3).foregroundStyle(.secondary).lineLimit(2)
                }
                HStack(spacing: 30) {
                    Button { starten(nil) } label: { Label("Starten", systemImage: "play.fill").padding(.horizontal, 30) }.accessibilityIdentifier("starten")
                    if !modell.fern.wand.profile.isEmpty {
                        Menu {
                            ForEach(modell.fern.wand.profile) { p in Button(p.name) { modell.fern.wand = p.angewandt(auf: modell.fern.wand) } }
                        } label: { Label("Gesicherte Auswahl", systemImage: "bookmark") }
                    }
                }
                VStack(alignment: .leading, spacing: 20) {
                    Text("Welche Bilder?").font(.headline).foregroundStyle(.secondary)
                    HStack(spacing: 30) {
                        ForEach(Self.symbole, id: \.0) { w, s in karte(w, s) }
                    }
                }
                .focusSection()
            }
            .padding(.horizontal, 80).padding(.bottom, 60)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .ignoresSafeArea(edges: .horizontal)
            .background {
                ZStack {
                    Color.black
                    if let hintergrund {
                        GeometryReader { g in Image(uiImage: hintergrund).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }.transition(.opacity)
                        LinearGradient(colors: [.black.opacity(0.88), .black.opacity(0.35)], startPoint: .leading, endPoint: .trailing)
                        LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                    }
                }
                .ignoresSafeArea()
            }
            .navigationDestination(for: Auswahlziel.self) { z in
                switch z {
                case .personen: MehrfachWahl(art: .personen)
                case .alben: MehrfachWahl(art: .alben)
                case .motive: MotiveWahl()
                }
            }
        }
        .task { await bildLaden() }
    }

    private func karte(_ w: Motivwahl, _ symbol: String) -> some View {
        let an = modell.fern.wand.motivwahl == w
        return Button { waehlen(w) } label: {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: symbol).font(.system(size: 42, weight: .semibold))
                    Spacer()
                    if an { Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).accessibilityHidden(true) }
                }
                Spacer(minLength: 0)
                Text(Self.name(w)).font(.callout.weight(.semibold)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            }
            .padding(24)
            .frame(width: 268, height: 210, alignment: .leading)
            .background(.white.opacity(an ? 0.24 : 0.08))
        }
        .buttonStyle(.card)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityIdentifier("wahl.\(w.rawValue)")
    }

    static func name(_ w: Motivwahl) -> String { w == .zufall ? String(localized: "Zufällige Fotos") : w.name }

    private func waehlen(_ w: Motivwahl) {
        modell.fern.wand.motivwahl = w
        modell.fern.wand.ort = nil
        switch w {
        case .personen: pfad = [.personen]
        case .alben: pfad = [.alben]
        case .eigene: pfad = [.motive]
        default: break
        }
    }

    private var beschreibung: String {
        let e = modell.fern.wand, listen = ListFormatStyle<StringStyle, [String]>.list(type: .and).locale(Locale(identifier: Sprache.kuerzel))
        func kurz(_ n: [String]) -> String { n.count > 4 ? String(localized: "\(n.prefix(3).joined(separator: ", ")) und \(n.count - 3) weitere") : n.formatted(listen) }
        var t: [String]
        switch e.motivwahl {
        case .personen: t = [e.personen.isEmpty ? String(localized: "Es ist noch keine Person gewählt.") : kurz(e.personenNamen)]
        case .alben: t = [e.alben.isEmpty ? String(localized: "Es ist noch kein Album gewählt.") : kurz(e.alben.map(\.name))]
        case .eigene, .beides: t = [kurz(e.eigeneWoerter)]
        case .kirchenjahr: t = [Kirchenjahr.heute().titel]
        default: t = [e.ort ?? Self.name(e.motivwahl)]
        }
        if e.nurFavoriten { t.append(String(localized: "nur Favoriten")) }
        if let j = EinstellungenSeite.jahre(e) { t.append(j) }
        if e.jahreszeit != .alle { t.append(e.jahreszeit.name) }
        return t.joined(separator: "  ·  ")
    }

    private func bildLaden() async {
        guard hintergrund == nil else { return }
        let q = modell.quellen
        guard let b = try? await q.regal(.zufall, anzahl: 1).first, let d = try? Data(contentsOf: b.datei), let i = Pruefung.bild(d, kante: 1920) else { return }
        withAnimation(.easeIn(duration: 0.8)) { hintergrund = UIImage(cgImage: i) }
    }
}

/// Personen oder Alben ankreuzen.
struct MehrfachWahl: View {
    enum Art { case personen, alben }
    let art: Art
    @State private var modell = Modell.eins
    @State private var alle: [AlbumWahl]?
    @State private var meldung: String?

    private var gewaehlt: [AlbumWahl] { art == .personen ? modell.fern.wand.personen : modell.fern.wand.alben }

    var body: some View {
        Form {
            if art == .personen, modell.fern.wand.personenNamen.count > 1 {
                Section { Schalter(titel: "Nur Fotos, auf denen alle zusammen sind", an: $modell.fern.wand.personenZusammen) }
            }
            Section {
                if let alle {
                    if alle.isEmpty { Text(art == .personen ? "Noch keine Personen mit Namen. Benenne Gesichter in Immich, dann stehen sie hier." : "In Immich gibt es noch keine Alben.").foregroundStyle(.secondary) }
                    ForEach(alle) { w in
                        let an = gewaehlt.contains { $0.id == w.id }
                        Button { umschalten(w) } label: {
                            HStack { Text(w.name).lineLimit(1); Spacer(); if an { Image(systemName: "checkmark") } }
                        }
                        .accessibilityAddTraits(an ? .isSelected : [])
                    }
                } else if let meldung { Label(meldung, systemImage: "wifi.exclamationmark") } else { HStack { Spacer(); ProgressView(); Spacer() } }
            } header: { Text(art == .personen ? "Personen" : "Alben") }
        }
        .task {
            do {
                let n = art == .personen ? try await modell.quellen.personen().map { AlbumWahl(id: $0.id, name: $0.name) } : try await modell.quellen.alben().map { AlbumWahl(id: $0.id, name: $0.albumName) }
                // Gewähltes nach oben, sonst sucht man es in einer langen Liste.
                let an = Set(gewaehlt.map(\.id))
                alle = n.filter { an.contains($0.id) } + n.filter { !an.contains($0.id) }
            } catch { meldung = klartext(error) }
        }
    }

    private func umschalten(_ w: AlbumWahl) {
        var l = gewaehlt
        if let i = l.firstIndex(where: { $0.id == w.id }) { l.remove(at: i) } else { l.append(w) }
        if art == .personen { modell.fern.wand.personen = l } else { modell.fern.wand.alben = l }
    }
}

/// Schlagwörter für die Motivsuche.
struct MotiveWahl: View {
    @State private var modell = Modell.eins
    @State private var neu = ""

    var body: some View {
        Form {
            Section {
                TextField("Neues Schlagwort, zum Beispiel Strand", text: $neu).onSubmit(dazu)
            } footer: { Text("Immich sucht danach, was auf den Fotos zu sehen ist. Das Wort muss nirgends stehen.") }
            Section {
                ForEach(modell.fern.wand.eigeneWoerter, id: \.self) { w in
                    Button { modell.fern.wand.eigeneWoerter.removeAll { $0 == w } } label: { HStack { Text(w); Spacer(); Image(systemName: "minus.circle") } }
                        .accessibilityHint("Entfernt das Schlagwort")
                }
            } header: { Text("Eigene Schlagwörter") }
        }
    }

    private func dazu() {
        for w in Einstellungen.woerter(aus: neu) where !modell.fern.wand.eigeneWoerter.contains(w) { modell.fern.wand.eigeneWoerter.append(w) }
        neu = ""
    }
}

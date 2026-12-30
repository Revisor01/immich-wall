#if UNSPLASH
import SwiftUI
import ImmichWallKern

/// Sucht bei Unsplash nach Sammlungen oder probiert Schlagwörter aus.
struct UnsplashSuche: View {
    enum Art { case sammlungen, schlagwort }
    @ObservedObject var modell: Modell
    @Environment(\.dismiss) private var schliessen
    @State private var art = Art.sammlungen
    @State private var text = ""
    @State private var gesucht = ""
    @State private var sammlungen: [UnsplashSammlung] = []
    @State private var bilder: [UnsplashProbe] = []
    @State private var fehler: String?
    @State private var auftrag: Task<Void, Never>?
    @State private var laedt = false

    private let raster = [GridItem(.adaptive(minimum: 190), spacing: 14)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("Suchen nach", selection: $art) {
                    Text("Sammlungen").tag(Art.sammlungen)
                    Text("Schlagwort").tag(Art.schlagwort)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                TextField("Suchen", text: $text, prompt: Text(art == .sammlungen ? "Suchwort oder Adresse einer Sammlung" : "Schlagwort, zum Beispiel Nebel")).textFieldStyle(.roundedBorder).onSubmit(suchen)
                Button("Suchen", action: suchen).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(16)
            Group {
                if laedt { ProgressView().frame(maxHeight: .infinity) }
                else if let fehler { ContentUnavailableView("Suche ging nicht", systemImage: "exclamationmark.triangle", description: Text(fehler)) }
                else if gesucht.isEmpty { ContentUnavailableView(art == .sammlungen ? "Sammlungen finden" : "Schlagwort ausprobieren", systemImage: "photo.stack", description: Text(art == .sammlungen ? "Gemerkte Sammlungen stehen danach in den Einstellungen." : "Du siehst, was Unsplash dazu liefert, und kannst das Wort übernehmen.")) }
                else if art == .sammlungen ? sammlungen.isEmpty : bilder.isEmpty { ContentUnavailableView.search(text: gesucht) }
                else { ScrollView { ergebnisse.padding(16) } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                if art == .schlagwort, !gesucht.isEmpty, !bilder.isEmpty {
                    let schon = modell.einstellungen.eigeneWoerter.contains(gesucht)
                    Button(schon ? "„\(gesucht)“ ist übernommen" : "„\(gesucht)“ übernehmen") { modell.einstellungen.eigeneWoerter.append(gesucht) }.disabled(schon)
                }
                Spacer()
                Button("Fertig") { schliessen() }.keyboardShortcut(.cancelAction)
            }
            .padding(16)
        }
        .frame(width: 720, height: 600)
        .onAppear { art = modell.einstellungen.motivwahl == .sammlungen ? .sammlungen : .schlagwort }
        .onChange(of: art) { leeren(); if !text.trimmingCharacters(in: .whitespaces).isEmpty { suchen() } }
        .onDisappear { auftrag?.cancel() }
    }

    @ViewBuilder private var ergebnisse: some View {
        LazyVGrid(columns: raster, alignment: .leading, spacing: 18) {
            if art == .sammlungen {
                ForEach(sammlungen) { s in
                    let gemerkt = modell.einstellungen.sammlungen.contains { $0.id == s.id }
                    Button { umschalten(s) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Probebild(modell: modell, url: s.cover_photo?.urls.small)
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: gemerkt ? "checkmark.circle.fill" : "plus.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white, gemerkt ? Color.accentColor : .black.opacity(0.55)).padding(8)
                                }
                            Text(s.title).lineLimit(1)
                            Text("\(s.total_photos) Bilder, von \(s.user.name)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(gemerkt ? "\(s.title), gemerkt" : "\(s.title) merken")
                }
            } else {
                ForEach(bilder) { b in
                    VStack(alignment: .leading, spacing: 4) {
                        Probebild(modell: modell, url: b.urls.small)
                        Link(b.user.name, destination: Quellen.mitHerkunft(b.user.links?.html ?? b.links.html)).font(.caption).lineLimit(1)
                    }
                }
            }
        }
    }

    private func umschalten(_ s: UnsplashSammlung) {
        if modell.einstellungen.sammlungen.contains(where: { $0.id == s.id }) { modell.einstellungen.sammlungen.removeAll { $0.id == s.id } } else { modell.einstellungen.sammlungen.append(s.gemerkt) }
    }

    private func leeren() { auftrag?.cancel(); gesucht = ""; sammlungen = []; bilder = []; fehler = nil; laedt = false }

    private func suchen() {
        let wort = text.trimmingCharacters(in: .whitespacesAndNewlines), nach = art
        guard !wort.isEmpty else { return }
        leeren()
        laedt = true
        auftrag = Task {
            do {
                if nach == .sammlungen { let r = try await modell.sammlungenSuchen(wort); guard !Task.isCancelled else { return }; sammlungen = r }
                else { let r = try await modell.bilderSuchen(wort); guard !Task.isCancelled else { return }; bilder = r }
                gesucht = wort
            } catch { guard !Task.isCancelled else { return }; fehler = error.localizedDescription }
            laedt = false
        }
    }
}

private struct Probebild: View {
    let modell: Modell
    let url: URL?
    @State private var bild: NSImage?

    var body: some View {
        Rectangle().fill(.quaternary)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay { if let bild { Image(nsImage: bild).resizable().scaledToFill() } }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .task(id: url) { if let url { bild = await modell.probebild(url) } }
    }
}
#endif

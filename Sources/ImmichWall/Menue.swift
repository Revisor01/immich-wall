import SwiftUI
import ImmichWallKern

extension Farbe {
    var anzeige: Color {
        switch self {
        case .violett: Color(red: 0.47, green: 0.30, blue: 0.62)
        case .weiss: Color(red: 0.93, green: 0.89, blue: 0.78)
        case .gruen: Color(red: 0.29, green: 0.51, blue: 0.33)
        case .rot: Color(red: 0.74, green: 0.23, blue: 0.20)
        case .schwarz: Color(red: 0.13, green: 0.13, blue: 0.15)
        }
    }
}

struct Menue: View {
    @ObservedObject var modell: Modell
    let einstellungenZeigen: () -> Void
    static let breite: CGFloat = 348
    static let bildbreite = breite - 28

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            bild
            VStack(alignment: .leading, spacing: 14) {
                if modell.verschieden {
                    Picker("Bildschirm", selection: $modell.gewaehlt) { ForEach(0..<modell.schirmzahl, id: \.self) { Text("Bildschirm \($0 + 1)").tag($0) } }
                        .pickerStyle(.segmented).labelsHidden()
                }
                angaben
                if let m = modell.meldung {
                    Text(m).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if modell.eingerichtet { knoepfe } else {
                    #if UNSPLASH
                    Text("Verbinde Immich oder Unsplash, dann kommt das erste Bild.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    #else
                    Text("Verbinde Immich, dann kommt das erste Bild.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    #endif
                    Button("Einrichten", action: einstellungenZeigen).buttonStyle(.borderedProminent).controlSize(.large)
                }
                fuss
            }
            .padding(16)
        }
        .frame(width: Self.breite)
    }

    private var bild: some View {
        ZStack {
            // Die Farbe des Kirchenjahres trägt die Fläche, solange kein Bild da ist.
            Rectangle().fill(modell.heute.farbe.anzeige.gradient)
            if let v = modell.vorschau {
                Image(nsImage: v).resizable().scaledToFill()
                    .frame(width: Self.bildbreite, height: bildhoehe).clipped()
                    .opacity(modell.laedt ? 0.45 : 1)
                    .accessibilityLabel("Aktuelles Hintergrundbild")
            }
            if modell.plaetze.count > 1 { rasterwahl }
            if modell.laedt { ProgressView().controlSize(.small) }
        }
        .frame(width: Self.bildbreite, height: bildhoehe)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        // Helle und dunkle Kante: hebt sich auch vor demselben Bild auf dem Schreibtisch ab.
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.white.opacity(0.55), lineWidth: 1))
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(.black.opacity(0.22), lineWidth: 1).padding(-0.5))
        .shadow(color: .black.opacity(0.14), radius: 1, y: 1)
        .shadow(color: .black.opacity(0.24), radius: 9, y: 5)
        .padding([.horizontal, .top], 14)
        .animation(.easeOut(duration: 0.2), value: modell.laedt)
    }

    /// Im Raster zeigt die Vorschau alles unbeschnitten, damit jedes Bild anklickbar ist.
    private var bildhoehe: CGFloat {
        modell.plaetze.count > 1 ? min(240, Self.bildbreite * modell.flaeche.height / modell.flaeche.width) : Self.bildbreite * 9 / 16
    }

    private var rasterwahl: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(modell.plaetze.enumerated()), id: \.offset) { i, p in
                Button { modell.gewaehltesTeil = i } label: {
                    Rectangle().fill(.white.opacity(0.001))
                        .overlay { if i == modell.gewaehltesTeil { Rectangle().strokeBorder(.white, lineWidth: 3).shadow(color: .black.opacity(0.6), radius: 2) } }
                }
                .buttonStyle(.plain)
                .frame(width: p.width * Self.bildbreite, height: p.height * bildhoehe)
                .offset(x: p.minX * Self.bildbreite, y: p.minY * bildhoehe)
                .accessibilityLabel("Bild \(i + 1) im Raster")
                .accessibilityAddTraits(i == modell.gewaehltesTeil ? .isSelected : [])
            }
        }
        .frame(width: Self.bildbreite, height: bildhoehe, alignment: .topLeading)
    }

    private var angaben: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let b = modell.aktuelles, let p = b.profil { Link(b.titel, destination: p).font(.headline).lineLimit(1) } else {
                    Text(modell.aktuelles?.titel ?? (modell.laedt ? String(localized: "Erstes Bild wird geholt") : String(localized: "Noch kein Bild"))).font(.headline).lineLimit(1)
                }
                Spacer(minLength: 6)
                if let p = modell.fokusProfil {
                    Label(p.name, systemImage: "moon.fill").font(.callout).lineLimit(1).layoutPriority(1).help("Bildauswahl aus dem laufenden Fokus")
                } else if modell.einstellungen.motivwahl.nutztKirchenjahr {
                    Circle().fill(modell.heute.farbe.anzeige).overlay(Circle().strokeBorder(.primary.opacity(0.18))).frame(width: 10, height: 10)
                    Text(modell.heute.titel).font(.callout).lineLimit(1).layoutPriority(1)
                }
            }
            if let b = modell.aktuelles {
                HStack(spacing: 4) {
                    if let l = b.link { Link(b.zeile, destination: l) } else { Text(b.zeile) }
                    if let m = b.motiv { Text("· \(m)").foregroundStyle(.secondary).lineLimit(1) }
                }
                .font(.callout)
            }
        }
    }

    private var knoepfe: some View {
        HStack(spacing: 8) {
            symbol("chevron.left", String(localized: "Vorheriges Bild"), aus: !modell.kannZurueck) { modell.zurueck() }
            Button { modell.weiter() } label: { Text("Nächstes Bild").foregroundStyle(.white).frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).disabled(modell.laedt)
            symbol(modell.gemerktPfad == nil ? "heart" : "heart.fill", modell.gemerktPfad == nil ? (modell.aktuelles?.immichId == nil ? String(localized: "Bild merken") : String(localized: "Bild merken, auch als Favorit in Immich")) : String(localized: "Nicht mehr merken"), aus: modell.aktuelles == nil) { modell.merkenUmschalten() }
            symbol("eye.slash", String(localized: "Dieses Bild nie wieder zeigen"), aus: modell.aktuelles == nil || modell.laedt) { modell.niewieder() }
        }
        .controlSize(.large)
    }

    private func symbol(_ name: String, _ text: String, aus: Bool, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) { Image(systemName: name).foregroundStyle(name == "heart.fill" ? AnyShapeStyle(.pink) : AnyShapeStyle(.primary)).contentTransition(.symbolEffect(.replace)).frame(width: 20, height: 18) }
            .help(text).accessibilityLabel(text).disabled(aus)
    }

    private var fuss: some View {
        HStack(spacing: 0) {
            Button { modell.pauseUmschalten() } label: { HStack(spacing: 5) { Image(systemName: modell.stand.pause ? "play.fill" : "pause.fill").imageScale(.small); Text(modell.stand.pause ? "Fortsetzen" : "Pause") } }
            Text(wechsel).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
            Spacer()
            Button("Einstellungen", action: einstellungenZeigen)
            Button("Beenden") { NSApp.terminate(nil) }
        }
        .buttonStyle(Fusszeile()).font(.callout)
        // Der Innenabstand der Knöpfe ragt hinaus, damit ihr Text an der Bildkante sitzt.
        .padding(.horizontal, -8).padding(.bottom, -6)
    }

    private var wechsel: String {
        if modell.stand.pause { return String(localized: "Bild bleibt") }
        guard let n = modell.naechster else { return String(localized: "Nur von Hand") }
        if n <= Date() { return String(localized: "gleich") }
        return String(localized: "bis \(n.formatted(date: .omitted, time: .shortened))")
    }
}

/// Ruhiger Textknopf, der erst unter dem Zeiger eine Fläche bekommt.
private struct Fusszeile: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Flaeche(c: configuration) }

    private struct Flaeche: View {
        let c: Configuration
        @State private var darueber = false
        var body: some View {
            c.label.padding(.horizontal, 8).frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(.primary.opacity(c.isPressed ? 0.16 : darueber ? 0.08 : 0)))
                .contentShape(Rectangle()).onHover { darueber = $0 }
        }
    }
}

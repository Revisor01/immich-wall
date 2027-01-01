import ImmichWallKern
import SwiftUI

struct AnmeldungAnsicht: View {
    private enum Weg { case schluessel, passwort }
    private enum Feld { case adresse }

    @State private var adresse = ""
    @State private var weg = Weg.schluessel
    @State private var schluessel = ""
    @State private var mail = ""
    @State private var passwort = ""
    @State private var meldung: String?
    @State private var laeuft = false
    @FocusState private var feld: Feld?

    var body: some View {
        HStack(alignment: .top, spacing: 100) {
            VStack(alignment: .leading, spacing: 30) {
                Image("Marke").resizable().scaledToFit().frame(width: 190, height: 190).accessibilityHidden(true)
                Text(verbatim: "Immich Wall").font(.title.weight(.bold))
                Text("Deine Fotos aus Immich auf dem Fernseher: als Wandbild, das sich von selbst ändert, und zum Durchblättern.").font(.headline).foregroundStyle(.secondary)
                Text("Am schnellsten tippst du mit dem iPhone: Sobald ein Feld offen ist, erscheint dort die Tastatur.").font(.callout).foregroundStyle(.secondary)
            }
            .frame(width: 640, alignment: .leading)
            VStack(alignment: .leading, spacing: 28) {
                TextField("Adresse, zum Beispiel foto.example.org", text: $adresse).textContentType(.URL).keyboardType(.URL).focused($feld, equals: .adresse).accessibilityIdentifier("adresse")
                Picker("Anmelden mit", selection: $weg) {
                    Text("API-Schlüssel").tag(Weg.schluessel)
                    Text("E-Mail und Passwort").tag(Weg.passwort)
                }
                .pickerStyle(.segmented)
                if weg == .schluessel {
                    SecureField("API-Schlüssel", text: $schluessel).accessibilityIdentifier("schluessel")
                    hilfe("In Immich unter Kontoeinstellungen, „API-Schlüssel“. Nötige Rechte: \(Quellen.rechte.joined(separator: ", ")).")
                } else {
                    TextField("E-Mail-Adresse", text: $mail).textContentType(.username).keyboardType(.emailAddress)
                    SecureField("Passwort", text: $passwort).textContentType(.password)
                    hilfe("Die App legt damit in Immich einen eigenen API-Schlüssel mit nur den nötigen Rechten an. Dein Passwort speichert sie nicht.")
                }
                Button(action: verbinden) {
                    HStack(spacing: 20) { if laeuft { ProgressView() }; Text(laeuft ? "Verbinden …" : "Verbinden") }.frame(maxWidth: .infinity)
                }
                .disabled(laeuft || !vollstaendig)
                .accessibilityIdentifier("verbinden")
                if let meldung {
                    Label(meldung, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange).accessibilityIdentifier("meldung")
                }
            }
            .frame(width: 860)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(hex: "#232A5E"), Color(hex: "#0B0E24")], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .onAppear {
            #if DEBUG
            adresse = Probe.adresse ?? ""; schluessel = Probe.schluessel ?? ""
            #endif
        }
    }

    private var vollstaendig: Bool { !adresse.isEmpty && (weg == .schluessel ? !schluessel.isEmpty : !mail.isEmpty && !passwort.isEmpty) }

    private func hilfe(_ t: LocalizedStringKey) -> some View { Text(t).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }

    private func verbinden() {
        meldung = nil
        guard let url = Zugang.adresse(adresse) else { meldung = String(localized: "Diese Adresse lässt sich nicht lesen."); return }
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                let z = weg == .schluessel ? Zugang(immichURL: url, immichSchluessel: try Zugang.schluessel(schluessel))
                    : try await Quellen.anmelden(url, mail: mail, passwort: passwort, geraet: "Immich Wall (Apple TV)")
                passwort = ""
                try await Modell.eins.anmelden(z)
            } catch { meldung = klartext(error) }
        }
    }
}

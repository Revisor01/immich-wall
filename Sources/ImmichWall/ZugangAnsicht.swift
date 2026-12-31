import SwiftUI
import ImmichWallKern

struct ZugangAnsicht: View {
    @ObservedObject var modell: Modell
    @Environment(\.dismiss) private var schliessen
    @State private var adresse = ""
    @State private var immich = ""
    @State private var unsplash = ""
    @State private var fehler: String?
    @State private var pruefung: Task<Void, Never>?
    private var prueft: Bool { pruefung != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    TextField("Adresse", text: $adresse, prompt: Text("https://fotos.example.org"))
                    SecureField("API-Schlüssel", text: $immich)
                } header: { Text("Immich") } footer: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Der Schlüssel braucht Lesen für Fotos, Alben, Personen und Gesichter, dazu Herunterladen, Ansehen und für den Favoriten Ändern von Fotos.")
                        Spacer(minLength: 12)
                        if let u = Zugang.adresse(adresse) { Link("Schlüssel anlegen", destination: u.appending(path: "user-settings").appending(queryItems: [.init(name: "isOpen", value: "api-keys")])) }
                    }
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                #if UNSPLASH
                Section {
                    SecureField("Access Key", text: $unsplash)
                } header: { Text("Unsplash") } footer: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Lege bei Unsplash kostenlos eine Anwendung an und kopiere ihren Access Key. Erlaubt sind anfangs 50 Abfragen je Stunde.")
                        Spacer(minLength: 12)
                        Link("Anwendung anlegen", destination: URL(string: "https://unsplash.com/oauth/applications")!)
                    }
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                #endif
            }
            .formStyle(.grouped)
            HStack {
                if let fehler { Text(fehler).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) } else {
                    #if UNSPLASH
                    Text("Eins von beiden genügt. Die Daten bleiben auf diesem Mac.").foregroundStyle(.secondary)
                    #else
                    Text("Die Daten bleiben auf diesem Mac.").foregroundStyle(.secondary)
                    #endif
                }
                Spacer()
                if prueft { ProgressView().controlSize(.small) }
                Button("Abbrechen") { schliessen() }.keyboardShortcut(.cancelAction)
                Button("Prüfen und sichern", action: sichern).keyboardShortcut(.defaultAction).disabled(prueft)
            }
            .padding(16)
        }
        .frame(width: 560, height: Fassung.mitUnsplash ? 430 : 260)
        .onDisappear { pruefung?.cancel() }
        .onAppear {
            adresse = modell.zugang.immichURL?.absoluteString ?? ""
            immich = modell.zugang.immichSchluessel ?? ""
            unsplash = modell.zugang.unsplashSchluessel ?? ""
        }
    }

    private func sichern() {
        fehler = nil
        let url = Zugang.adresse(adresse)
        if url == nil, !adresse.trimmingCharacters(in: .whitespaces).isEmpty { fehler = Fehler("Die Adresse von Immich ist unvollständig.").text; return }
        pruefung = Task {
            defer { pruefung = nil }
            do {
                let neu = Zugang(immichURL: url, immichSchluessel: try Zugang.schluessel(immich), unsplashSchluessel: try Zugang.schluessel(unsplash))
                guard (neu.immichURL == nil) == (neu.immichSchluessel == nil) else { throw Fehler("Für Immich brauchst du Adresse und Schlüssel.") }
                try await modell.zugangSichern(neu)
                schliessen()
            } catch is CancellationError {} catch { fehler = error.localizedDescription }
        }
    }
}

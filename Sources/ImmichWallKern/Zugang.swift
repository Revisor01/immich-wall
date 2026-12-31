import Foundation

/// Zugangsdaten für Immich und Unsplash, in einer nur für den Nutzer lesbaren Datei.
public struct Zugang: Equatable, Sendable {
    public var immichURL: URL?
    public var immichSchluessel: String?
    public var unsplashSchluessel: String?

    public init(immichURL: URL? = nil, immichSchluessel: String? = nil, unsplashSchluessel: String? = nil) {
        self.immichURL = immichURL; self.immichSchluessel = immichSchluessel; self.unsplashSchluessel = unsplashSchluessel
    }

    public var hatImmich: Bool { immichURL != nil && immichSchluessel != nil }
    public var hatUnsplash: Bool { unsplashSchluessel != nil }

    /// Datei statt Schlüsselbund: ohne feste Signatur fragte macOS nach jeder neuen Fassung nach dem Passwort.
    public static let datei = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Immich Wall/zugang.env")

    public static func lesen(_ url: URL = datei) -> Zugang { aus((try? String(contentsOf: url, encoding: .utf8)) ?? "") }

    /// Ergänzt das Protokoll und nimmt weg, was beim Kopieren aus dem Browser mitkommt.
    public static func adresse(_ text: String) -> URL? {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        if !t.contains("://") { t = (t.hasPrefix("localhost") || t.first?.isNumber == true ? "http://" : "https://") + t }
        guard var u = URLComponents(string: t), ["http", "https"].contains(u.scheme), u.host?.isEmpty == false else { return nil }
        u.query = nil; u.fragment = nil
        for ende in ["/", "/api", "/photos"] where u.path.hasSuffix(ende) { u.path = String(u.path.dropLast(ende.count)) }
        return u.url
    }

    public static func schluessel(_ text: String) throws -> String? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { throw Fehler("Der Schlüssel enthält Zeichen, die dort nicht hingehören.") }
        return s.isEmpty ? nil : s
    }

    public func sichern(_ url: URL = datei) throws {
        let fm = FileManager.default
        #if UNSPLASH
        let privat = [("UNSPLASH_ACCESS_KEY", unsplashSchluessel)]
        #else
        let privat: [(String, String?)] = []
        #endif
        let zeilen = ([("IMMICH_URL", immichURL?.absoluteString), ("IMMICH_API_KEY", immichSchluessel)] + privat).compactMap { k, w in w.map { "\(k)=\($0)\n" } }
        guard !zeilen.isEmpty else {
            if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
            return
        }
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Rechte schon beim Anlegen, damit die Schlüssel nie für andere lesbar sind.
        let neben = url.appendingPathExtension("neu")
        guard fm.createFile(atPath: neben.path, contents: Data(zeilen.joined().utf8), attributes: [.posixPermissions: 0o600]) else { throw Fehler("Die Zugangsdaten ließen sich nicht speichern.") }
        // Erst tauschen, wenn die neue Datei steht, sonst wäre bei voller Platte auch der alte Zugang weg.
        guard rename(neben.path, url.path) == 0 else { try? fm.removeItem(at: neben); throw Fehler("Die Zugangsdaten ließen sich nicht speichern.") }
    }

    public static func aus(_ text: String) -> Zugang {
        var werte: [String: String] = [:]
        for roh in text.split(whereSeparator: \.isNewline) {
            var zeile = roh.trimmingCharacters(in: .whitespaces)
            if zeile.hasPrefix("export ") { zeile = String(zeile.dropFirst(7)) }
            guard !zeile.hasPrefix("#"), let gleich = zeile.firstIndex(of: "=") else { continue }
            var wert = zeile[zeile.index(after: gleich)...].trimmingCharacters(in: .whitespaces)
            if let q = wert.first, q == "\"" || q == "'", let ende = wert.dropFirst().firstIndex(of: q) {
                wert = String(wert[wert.index(after: wert.startIndex)..<ende])
            } else if let kommentar = wert.range(of: " #") {
                wert = wert[..<kommentar.lowerBound].trimmingCharacters(in: .whitespaces)
            }
            werte[zeile[..<gleich].trimmingCharacters(in: .whitespaces)] = wert
        }
        func w(_ k: String) -> String? { werte[k].flatMap { $0.isEmpty ? nil : $0 } }
        #if UNSPLASH
        let unsplash = w("UNSPLASH_ACCESS_KEY")
        #else
        let unsplash: String? = nil
        #endif
        return Zugang(immichURL: w("IMMICH_URL").flatMap(URL.init), immichSchluessel: w("IMMICH_API_KEY"), unsplashSchluessel: unsplash)
    }
}

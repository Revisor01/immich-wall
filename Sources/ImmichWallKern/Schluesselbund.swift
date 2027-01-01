#if os(tvOS)
import Foundation
import Security

/// Zugang im Schlüsselbund, geteilt zwischen App und Startbildschirm.
public enum Schluesselbund {
    public static let gruppe = "group.de.godsapp.immich-wall"
    private static let dienst = "de.godsapp.immich-wall.zugang"

    public static var einstellungen: UserDefaults { UserDefaults(suiteName: gruppe) ?? .standard }

    private static func frage(_ mitGruppe: Bool) -> [CFString: Any] {
        var f: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: dienst, kSecAttrAccount: "immich", kSecUseDataProtectionKeychain: true]
        if mitGruppe { f[kSecAttrAccessGroup] = gruppe }
        return f
    }

    public static func lesen() -> Zugang {
        for g in [true, false] {
            var treffer: CFTypeRef?
            if SecItemCopyMatching(frage(g).merging([kSecReturnData: true]) { $1 } as CFDictionary, &treffer) == errSecSuccess, let d = treffer as? Data {
                return Zugang.aus(String(decoding: d, as: UTF8.self))
            }
        }
        return Zugang()
    }

    public static func sichern(_ z: Zugang) throws {
        loeschen()
        guard let url = z.immichURL, let s = z.immichSchluessel else { return }
        let daten = Data("IMMICH_URL=\(url.absoluteString)\nIMMICH_API_KEY=\(s)\n".utf8)
        // Nach dem ersten Entsperren lesbar, sonst käme der Startbildschirm nach einem Neustart nicht daran.
        let werte: [CFString: Any] = [kSecValueData: daten, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        // Ohne die Gruppe in der Signatur läuft die App weiter, nur der Startbildschirm bleibt leer.
        for g in [true, false] where SecItemAdd(frage(g).merging(werte) { $1 } as CFDictionary, nil) == errSecSuccess { return }
        throw Fehler("Die Zugangsdaten ließen sich nicht speichern.")
    }

    public static func loeschen() { for g in [true, false] { SecItemDelete(frage(g) as CFDictionary) } }
}
#endif

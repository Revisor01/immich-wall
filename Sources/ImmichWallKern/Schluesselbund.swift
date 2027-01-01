#if os(tvOS)
import Foundation
import Security

/// Zugang im Schlüsselbund; App und Startbildschirm teilen ihn über die erste Gruppe in ihren Berechtigungen.
public enum Schluesselbund {
    private static let dienst = "de.godsapp.immich-wall.zugang"

    private static func frage(_ name: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: dienst, kSecAttrAccount: name, kSecUseDataProtectionKeychain: true]
    }

    private static func holen(_ name: String) -> String? {
        var treffer: CFTypeRef?
        guard SecItemCopyMatching(frage(name).merging([kSecReturnData: true]) { $1 } as CFDictionary, &treffer) == errSecSuccess, let d = treffer as? Data else { return nil }
        return String(decoding: d, as: UTF8.self)
    }

    private static func legen(_ name: String, _ text: String) -> Bool {
        SecItemDelete(frage(name) as CFDictionary)
        // Nach dem ersten Entsperren lesbar, sonst käme der Startbildschirm nach einem Neustart nicht daran.
        let werte: [CFString: Any] = [kSecValueData: Data(text.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        return SecItemAdd(frage(name).merging(werte) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    public static func lesen() -> Zugang { holen("immich").map(Zugang.aus) ?? Zugang() }

    public static func sichern(_ z: Zugang) throws {
        guard let url = z.immichURL, let s = z.immichSchluessel else { return loeschen() }
        guard legen("immich", "IMMICH_URL=\(url.absoluteString)\nIMMICH_API_KEY=\(s)\n") else { throw Fehler("Die Zugangsdaten ließen sich nicht speichern.") }
    }

    public static func loeschen() { SecItemDelete(frage("immich") as CFDictionary) }

    /// Was der Startbildschirm zeigt; die übrigen Einstellungen sieht nur die App.
    public static var regal: Regal {
        get { holen("regal").flatMap(Regal.init(rawValue:)) ?? Fernsehen().regal }
        set { _ = legen("regal", newValue.rawValue) }
    }
}
#endif

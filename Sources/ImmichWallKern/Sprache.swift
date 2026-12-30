import Foundation

/// Deutsch ist die Sprache im Quelltext, Übersetzungen liegen in Resources.
public enum Sprache {
    /// Sprache der App, nicht die des Systems.
    public static var kuerzel: String { Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true ? "en" : "de" }

    /// Für Wörter, die erst zur Laufzeit feststehen.
    public static func wort(_ deutsch: String) -> String { Bundle.main.localizedString(forKey: deutsch, value: deutsch, table: nil) }
}

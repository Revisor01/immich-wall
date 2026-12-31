import CoreGraphics
import Foundation

/// Wie ein neues Bild über dem alten erscheint.
public enum Uebergang: String, Codable, CaseIterable, Sendable {
    case ohne, ueberblenden, schwarz, scharfstellen, zoom, wischen, schieben, kreis, jalousie, kacheln, zufaellig

    public var name: String {
        switch self {
        case .ohne: String(localized: "Ohne")
        case .ueberblenden: String(localized: "Überblenden")
        case .schwarz: String(localized: "Über Schwarz")
        case .scharfstellen: String(localized: "Scharfstellen")
        case .zoom: String(localized: "Heranholen")
        case .wischen: String(localized: "Wischen")
        case .schieben: String(localized: "Hereinschieben")
        case .kreis: String(localized: "Kreis")
        case .jalousie: String(localized: "Jalousie")
        case .kacheln: String(localized: "Kacheln")
        case .zufaellig: String(localized: "Immer ein anderer")
        }
    }

    /// Ohne Bewegung auf dem Bildschirm, für „Bewegung reduzieren“.
    public var ruhig: Bool { [.ohne, .ueberblenden, .schwarz, .scharfstellen].contains(self) }

    public var dauer: Double {
        switch self {
        case .ohne: 0
        case .ueberblenden, .schieben, .zoom: 1.2
        case .schwarz, .scharfstellen, .wischen, .kreis: 1.6
        case .jalousie, .kacheln, .zufaellig: 1.8
        }
    }

    /// Was wirklich läuft; aus derselben Saat wird auf allen Bildschirmen dasselbe.
    public func gewaehlt(saat: String, bewegungReduzieren: Bool) -> Uebergang {
        guard self == .zufaellig else { return bewegungReduzieren && !ruhig ? .ueberblenden : self }
        let auswahl = Self.allCases.filter { $0 != .ohne && $0 != .zufaellig && ($0.ruhig || !bewegungReduzieren) }
        return auswahl[Int(pruefzahl(saat) % UInt64(auswahl.count))]
    }

    /// Teilfläche, die nach `verzug` (Anteil von 0 bis 1) erscheint.
    public struct Feld: Equatable, Sendable {
        public var flaeche: CGRect
        public var verzug: Double
    }

    /// Senkrechte Lamellen, von links nach rechts.
    public static func lamellen(_ g: CGSize, anzahl: Int = 14) -> [Feld] {
        gitter(g, spalten: anzahl, zeilen: 1).enumerated().map { Feld(flaeche: $1, verzug: Double($0) / Double(max(1, anzahl - 1))) }
    }

    /// Annähernd quadratische Kacheln in zufälliger Folge, zwölf auf der langen Seite.
    public static func mosaik(_ g: CGSize) -> [Feld] {
        guard g.width > 0, g.height > 0 else { return [] }
        let kante = max(g.width, g.height) / 12
        return gitter(g, spalten: max(1, Int((g.width / kante).rounded())), zeilen: max(1, Int((g.height / kante).rounded())))
            .map { Feld(flaeche: $0, verzug: .random(in: 0...1)) }
    }

    /// Auf ganze Punkte gerundet, sonst schimmert zwischen den Feldern eine Haarlinie.
    static func gitter(_ g: CGSize, spalten: Int, zeilen: Int) -> [CGRect] {
        func kanten(_ laenge: CGFloat, _ n: Int) -> [CGFloat] { (0...n).map { $0 == n ? laenge : (laenge * CGFloat($0) / CGFloat(n)).rounded() } }
        let x = kanten(g.width, spalten), y = kanten(g.height, zeilen)
        return (0..<zeilen).flatMap { z in (0..<spalten).map { s in CGRect(x: x[s], y: y[z], width: x[s + 1] - x[s], height: y[z + 1] - y[z]) } }
    }
}

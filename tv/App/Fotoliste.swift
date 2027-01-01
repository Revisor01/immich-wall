import Foundation
import ImmichWallKern

/// Die Fotos einer Übersicht; lädt Monate oder Seiten erst, wenn jemand hinsieht.
@MainActor
final class Fotoliste {
    enum Zustand: Equatable { case laedt, bereit, leer, fehler(String) }
    enum Aenderung { case alles, abschnitt(Int), eingefuegt(Range<Int>), foto(IndexPath) }

    let bestand: Bestand
    private let quellen: Quellen
    private(set) var monate: [Monat] = []
    private(set) var zustand = Zustand.laedt
    private(set) var geladen: Date?
    private var fotos: [String: [Foto]] = [:]
    private var unterwegs: Set<String> = []
    private var naechste: Int? = 1
    private var beobachter: [ObjectIdentifier: (Aenderung) -> Void] = [:]
    private static let seitenweise = "seiten"

    init(_ b: Bestand, _ q: Quellen) { bestand = b; quellen = q }

    var anzahl: Int { monate.reduce(0) { $0 + $1.anzahl } }
    var mitUeberschriften: Bool { bestand.hatMonate }

    func beobachten(_ wer: AnyObject, _ tun: @escaping (Aenderung) -> Void) { beobachter[ObjectIdentifier(wer)] = tun }
    func vergessen(_ wer: AnyObject) { beobachter[ObjectIdentifier(wer)] = nil }
    private func melden(_ a: Aenderung) { beobachter.values.forEach { $0(a) } }

    func starten() async {
        zustand = .laedt
        defer { geladen = Date() }
        do {
            if bestand.hatMonate {
                let neu = try await quellen.monate(bestand)
                // Sonst stünden nach dem Entfernen eines Herzens alte Fotos unter neuen Zahlen.
                fotos = [:]
                monate = neu
            } else {
                let s = try await quellen.seite(bestand, 1)
                fotos[Self.seitenweise] = eindeutig(s.fotos, zu: [])
                naechste = s.naechste
                let n = fotos[Self.seitenweise]?.count ?? 0
                monate = n == 0 ? [] : [Monat(id: Self.seitenweise, anzahl: n)]
            }
            zustand = monate.isEmpty ? .leer : .bereit
        } catch {
            if error is CancellationError { return }
            zustand = .fehler(klartext(error))
        }
        melden(.alles)
    }

    func foto(_ p: IndexPath) -> Foto? {
        guard monate.indices.contains(p.section), let f = fotos[monate[p.section].id], f.indices.contains(p.item) else { return nil }
        return f[p.item]
    }

    func laden(_ abschnitt: Int) {
        guard bestand.hatMonate, monate.indices.contains(abschnitt) else { return }
        let m = monate[abschnitt]
        guard fotos[m.id] == nil, unterwegs.insert(m.id).inserted else { return }
        Task {
            let neu = try? await quellen.fotos(bestand, monat: m.id)
            unterwegs.remove(m.id)
            guard let neu, let i = monate.firstIndex(where: { $0.id == m.id }) else { return }
            fotos[m.id] = neu
            // Seit dem Zählen kann etwas dazugekommen oder gelöscht worden sein.
            if neu.count != monate[i].anzahl { monate[i].anzahl = neu.count; melden(.alles) } else { melden(.abschnitt(i)) }
        }
    }

    /// Wartet, bis dieses Foto bekannt ist; nil, wenn es sich nicht laden lässt.
    func holen(_ p: IndexPath) async -> Foto? {
        for _ in 0..<100 {
            if let f = foto(p) { return f }
            laden(p.section)
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return nil }
        }
        return nil
    }

    /// Holt die nächste Seite, sobald das Ende in Sicht ist.
    func mehr(ab stelle: Int) {
        guard !bestand.hatMonate, let n = naechste, let alt = fotos[Self.seitenweise], stelle >= alt.count - 30, unterwegs.insert(Self.seitenweise).inserted else { return }
        Task {
            let s = try? await quellen.seite(bestand, n)
            unterwegs.remove(Self.seitenweise)
            guard let s, !monate.isEmpty else { return }
            naechste = s.naechste
            let neu = eindeutig(s.fotos, zu: alt)
            guard !neu.isEmpty else { return }
            fotos[Self.seitenweise] = alt + neu
            monate[0].anzahl = alt.count + neu.count
            melden(.eingefuegt(alt.count..<alt.count + neu.count))
        }
    }

    private func eindeutig(_ neu: [Foto], zu alt: [Foto]) -> [Foto] {
        var ids = Set(alt.map(\.id))
        return neu.filter { ids.insert($0.id).inserted }
    }

    func favorit(_ id: String, _ an: Bool) {
        for (i, m) in monate.enumerated() {
            guard let j = fotos[m.id]?.firstIndex(where: { $0.id == id }) else { continue }
            fotos[m.id]![j].favorit = an
            melden(.foto(IndexPath(item: j, section: i)))
        }
    }

    func nach(_ p: IndexPath) -> IndexPath? {
        if p.item + 1 < monate[p.section].anzahl { return IndexPath(item: p.item + 1, section: p.section) }
        return monate[(p.section + 1)...].firstIndex { $0.anzahl > 0 }.map { IndexPath(item: 0, section: $0) }
    }

    func vor(_ p: IndexPath) -> IndexPath? {
        if p.item > 0 { return IndexPath(item: p.item - 1, section: p.section) }
        return monate[..<p.section].lastIndex { $0.anzahl > 0 }.map { IndexPath(item: monate[$0].anzahl - 1, section: $0) }
    }
}

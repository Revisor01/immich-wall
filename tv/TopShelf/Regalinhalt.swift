import ImmichWallKern
@preconcurrency import TVServices

/// Fotos über der App auf dem Startbildschirm.
final class Regalinhalt: TVTopShelfContentProvider {
    override func loadTopShelfContent() async -> (any TVTopShelfContent)? {
        let merker = Schluesselbund.einstellungen
        let f = merker.data(forKey: "fernsehen").flatMap { try? JSONDecoder().decode(Fernsehen.self, from: $0) } ?? Fernsehen()
        let z = Schluesselbund.lesen()
        guard f.regal != .aus, z.hatImmich,
              let ordner = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Schluesselbund.gruppe)?.appendingPathComponent("Library/Caches/Regal") else { return nil }
        // Die Bilder vom letzten Mal braucht niemand mehr.
        try? FileManager.default.removeItem(at: ordner)
        guard let bilder = try? await Quellen(zugang: z, ablage: ordner).regal(f.regal, anzahl: 6), !bilder.isEmpty else { return nil }
        return TVTopShelfCarouselContent(style: .details, items: bilder.map { b in
            let i = TVTopShelfCarouselItem(identifier: b.id)
            i.contextTitle = b.motiv
            i.title = b.angaben?.album ?? b.angaben?.ort ?? b.angaben?.tag
            i.summary = [b.angaben?.tag, b.angaben?.ort].compactMap { $0 }.joined(separator: "  ·  ")
            i.setImageURL(b.datei, for: .screenScale1x)
            i.setImageURL(b.datei, for: .screenScale2x)
            let a = TVTopShelfAction(url: Sprungziel.foto(b.id).url)
            i.displayAction = a; i.playAction = a
            return i
        })
    }
}

import ImmichWallKern
import UIKit

/// Übersicht der Alben, Personen oder Orte.
final class KachelController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    enum Art { case alben, personen, orte }

    private let art: Art
    private let hinweis = Hinweis()
    private var raster: UICollectionView!
    private var kacheln: [Kachel] = []
    private var alben: [Album] = []
    private var orte: [String: Ort] = [:]
    private var nachName = false
    private var geladen: Date?

    init(_ a: Art) { art = a; super.init(nibName: nil, bundle: nil) }
    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    private var spalten: Int { art == .alben ? 5 : 6 }
    private var bildgroesse: CGSize {
        let b = ((1760 - 44 * CGFloat(spalten - 1)) / CGFloat(spalten)).rounded(.down)
        return art == .personen ? CGSize(width: b - 30, height: b - 30) : CGSize(width: b, height: (b * 0.75).rounded())
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        raster = UICollectionView(frame: view.bounds, collectionViewLayout: aufbau())
        raster.dataSource = self; raster.delegate = self
        raster.remembersLastFocusedIndexPath = true
        raster.clipsToBounds = false
        raster.backgroundColor = .clear
        raster.register(Zelle.self, forCellWithReuseIdentifier: Zelle.kennung)
        raster.register(Ordnung.self, forSupplementaryViewOfKind: "kopf", withReuseIdentifier: "k")
        raster.accessibilityIdentifier = "raster"
        raster.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(raster)
        setContentScrollView(raster)
        hinweis.frame = view.bounds
        hinweis.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hinweis)
        hinweis.zeigen(.laedt)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if geladen.map({ Date().timeIntervalSince($0) > 600 }) ?? true { laden() }
    }

    private func aufbau() -> UICollectionViewLayout {
        let g = bildgroesse, h = g.height + 104
        let element = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .absolute(g.width), heightDimension: .absolute(h)))
        let reihe = NSCollectionLayoutGroup.horizontal(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(h)), repeatingSubitem: element, count: spalten)
        reihe.interItemSpacing = .flexible(44)
        let a = NSCollectionLayoutSection(group: reihe)
        a.interGroupSpacing = 30
        a.contentInsets = .init(top: 30, leading: 80, bottom: 60, trailing: 80)
        let k = UICollectionViewCompositionalLayoutConfiguration()
        k.contentInsetsReference = .none
        if art == .alben { k.boundarySupplementaryItems = [.init(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(110)), elementKind: "kopf", alignment: .top)] }
        return UICollectionViewCompositionalLayout(section: a, configuration: k)
    }

    private func laden() {
        if kacheln.isEmpty { hinweis.zeigen(.laedt) }
        let q = Modell.eins.quellen
        Task {
            do {
                switch art {
                case .alben: alben = try await q.alben()
                case .personen: kacheln = try await q.personen().map { Kachel(id: $0.id, titel: $0.name, bild: "people/\($0.id)/thumbnail", rund: true) }
                case .orte:
                    let o = try await q.orte()
                    orte = Dictionary(o.map { ($0.id, $0) }) { a, _ in a }
                    kacheln = o.map { Kachel(id: $0.id, titel: $0.name, zeile: $0.land.map { Ort.landname($0) }, bild: Foto(id: $0.bild).klein) }
                }
                geladen = Date()
                ordnen()
            } catch {
                if kacheln.isEmpty { hinweis.zeigen(.fehler(klartext(error)) { [weak self] in self?.laden() }) }
            }
        }
    }

    private func ordnen() {
        if art == .alben {
            let a = nachName ? alben : alben.sorted { ($0.endDate ?? "") > ($1.endDate ?? "") }
            kacheln = a.map { Kachel(id: $0.id, titel: $0.albumName, zeile: [fotozahl($0.assetCount), $0.endDate.map { String($0.prefix(4)) }].compactMap { $0 }.joined(separator: "  ·  "), bild: $0.albumThumbnailAssetId.map { Foto(id: $0).klein }) }
        }
        raster.reloadData()
        hinweis.zeigen(kacheln.isEmpty ? leer : nil)
    }

    private var leer: Hinweis.Art {
        switch art {
        case .alben: .leer("rectangle.stack", String(localized: "In Immich gibt es noch keine Alben."))
        case .personen: .leer("person.2", String(localized: "Noch keine Personen mit Namen. Benenne Gesichter in Immich, dann stehen sie hier."))
        case .orte: .leer("map", String(localized: "Noch keine Orte. Immich erkennt sie an Fotos mit Standort."))
        }
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection _: Int) -> Int { kacheln.count }

    func collectionView(_ v: UICollectionView, cellForItemAt p: IndexPath) -> UICollectionViewCell {
        let z = v.dequeueReusableCell(withReuseIdentifier: Zelle.kennung, for: p) as! Zelle
        z.zeigen(kacheln[p.item], bildgroesse)
        return z
    }

    func collectionView(_ v: UICollectionView, viewForSupplementaryElementOfKind a: String, at p: IndexPath) -> UICollectionReusableView {
        let k = v.dequeueReusableSupplementaryView(ofKind: a, withReuseIdentifier: "k", for: p) as! Ordnung
        k.zeigen(nachName ? 1 : 0) { [weak self] i in self?.nachName = i == 1; self?.ordnen() }
        return k
    }

    func collectionView(_: UICollectionView, didSelectItemAt p: IndexPath) {
        let k = kacheln[p.item]
        if let c = Self.ziel(art, k, orte[k.id]) { navigationController?.pushViewController(c, animated: true) }
    }

    static func ziel(_ a: Art, _ k: Kachel, _ ort: Ort?) -> UIViewController? {
        let q = Modell.eins.quellen, wahl = AlbumWahl(id: k.id, name: k.titel)
        switch a {
        case .alben: return FotosController(Fotoliste(.album(k.id), q), titel: k.titel, wand: .album(wahl))
        case .personen: return FotosController(Fotoliste(.person(k.id), q), titel: k.titel, wand: .person(wahl))
        case .orte: return ort.map { FotosController(Fotoliste(.ort($0.name, land: $0.land), q), titel: $0.name, wand: .ort($0.name)) }
        }
    }
}

/// Umschalter über den Alben.
final class Ordnung: UICollectionReusableView {
    private let wahl = UISegmentedControl(items: [String(localized: "Neueste zuerst"), String(localized: "Von A bis Z")])
    private var tun: ((Int) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wahl.addAction(UIAction { [weak self] _ in if let self { self.tun?(self.wahl.selectedSegmentIndex) } }, for: .valueChanged)
        wahl.translatesAutoresizingMaskIntoConstraints = false
        addSubview(wahl)
        NSLayoutConstraint.activate([wahl.centerXAnchor.constraint(equalTo: centerXAnchor), wahl.centerYAnchor.constraint(equalTo: centerYAnchor)])
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    func zeigen(_ i: Int, _ f: @escaping (Int) -> Void) { tun = f; wahl.selectedSegmentIndex = i }
}

func fotozahl(_ n: Int) -> String { n == 1 ? String(localized: "Ein Foto") : String(localized: "\(n) Fotos") }

import ImmichWallKern
import UIKit

/// Suche nach Motiven, dazu passende Personen, Alben und Orte.
@MainActor
enum SucheController {
    static func neu() -> UISearchController {
        let e = Ergebnisse(), s = UISearchController(searchResultsController: e)
        s.searchResultsUpdater = e
        s.searchBar.placeholder = String(localized: "Motive, Personen, Alben, Orte")
        s.obscuresBackgroundDuringPresentation = false
        return s
    }
}

final class Ergebnisse: UIViewController, UISearchResultsUpdating, UICollectionViewDataSource, UICollectionViewDelegate {
    private enum Teil: Hashable { case filter, personen, alben, orte, fotos }

    private var raster: UICollectionView!
    private let hinweis = Hinweis()
    private var frage = Suchfrage()
    private var liste: Fotoliste?
    private var teile: [Teil] = [.filter]
    private var treffer: [Teil: [Kachel]] = [:]
    private var bekannt: [Teil: [Kachel]]?
    private var orte: [String: Ort] = [:]
    private var warten: Task<Void, Never>?
    private static let fotogroesse = CGSize(width: 264, height: 198), personengroesse = CGSize(width: 180, height: 180), albumgroesse = CGSize(width: 290, height: 218)

    override func viewDidLoad() {
        super.viewDidLoad()
        raster = UICollectionView(frame: view.bounds, collectionViewLayout: aufbau())
        raster.dataSource = self; raster.delegate = self
        raster.clipsToBounds = false
        raster.backgroundColor = .clear
        raster.register(Zelle.self, forCellWithReuseIdentifier: Zelle.kennung)
        raster.register(Filterzelle.self, forCellWithReuseIdentifier: "f")
        raster.register(Ueberschrift.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "u")
        raster.accessibilityIdentifier = "treffer"
        raster.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(raster)
        setContentScrollView(raster)
        hinweis.isUserInteractionEnabled = false
        hinweis.frame = view.bounds.offsetBy(dx: 0, dy: 160)
        hinweis.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hinweis)
        hinweis.zeigen(nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if liste == nil { suchen(sofort: true) }
    }

    func updateSearchResults(for s: UISearchController) {
        let t = s.searchBar.text ?? ""
        guard t != frage.text else { return }
        frage.text = t
        suchen(sofort: false)
    }

    /// Namen für die Treffer bei Personen, Alben und Orten; einmal geladen reicht.
    private func namen() async -> [Teil: [Kachel]] {
        if let bekannt { return bekannt }
        let q = Modell.eins.quellen
        async let p = try? q.personen()
        async let a = try? q.alben()
        async let o = try? q.orte()
        let (personen, alben, staedte) = await (p, a, o)
        orte = Dictionary((staedte ?? []).map { ($0.id, $0) }) { x, _ in x }
        let n: [Teil: [Kachel]] = [
            .personen: (personen ?? []).map { Kachel(id: $0.id, titel: $0.name, bild: "people/\($0.id)/thumbnail", rund: true) },
            .alben: (alben ?? []).sorted { ($0.endDate ?? "") > ($1.endDate ?? "") }.map { Kachel(id: $0.id, titel: $0.albumName, zeile: fotozahl($0.assetCount), bild: $0.albumThumbnailAssetId.map { Foto(id: $0).klein }) },
            .orte: (staedte ?? []).map { Kachel(id: $0.id, titel: $0.name, zeile: $0.land.map { Ort.landname($0) }, bild: Foto(id: $0.bild).klein) },
        ]
        if personen != nil, alben != nil, staedte != nil { bekannt = n }
        return n
    }

    private func suchen(sofort: Bool) {
        warten?.cancel()
        let f = frage
        warten = Task {
            // Beim Tippen nicht jeden Buchstaben suchen.
            if !sofort { try? await Task.sleep(for: .milliseconds(600)) }
            guard !Task.isCancelled else { return }
            hinweis.zeigen(.laedt)
            let l = Fotoliste(.suche(f), Modell.eins.quellen), text = f.text.trimmingCharacters(in: .whitespaces)
            async let laeuft: Void = l.starten()
            let n = text.isEmpty ? [:] : await namen()
            await laeuft
            guard !Task.isCancelled else { return }
            liste?.vergessen(self)
            liste = l
            treffer = n.mapValues { k in Array(k.filter { $0.titel.localizedStandardContains(text) }.prefix(12)) }.filter { !$0.value.isEmpty }
            teile = [.filter] + [.personen, .alben, .orte].filter { treffer[$0] != nil } + (l.monate.isEmpty ? [] : [.fotos])
            l.beobachten(self) { [weak self] in self?.geaendert($0) }
            raster.reloadData()
            switch l.zustand {
            case .fehler(let t): hinweis.zeigen(.leer("wifi.exclamationmark", t))
            case .leer where treffer.isEmpty: hinweis.zeigen(.leer("magnifyingglass", String(localized: "Nichts gefunden. Versuche ein anderes Wort oder nimm einen Filter weg.")))
            default: hinweis.zeigen(nil)
            }
        }
    }

    private func geaendert(_ a: Fotoliste.Aenderung) {
        guard let s = teile.firstIndex(of: .fotos) else { return }
        switch a {
        case .alles, .abschnitt: raster.reloadData()
        case .eingefuegt(let r): raster.performBatchUpdates { raster.insertItems(at: r.map { IndexPath(item: $0, section: s) }) }
        case .foto(let p): raster.reconfigureItems(at: raster.indexPathsForVisibleItems.filter { $0 == IndexPath(item: p.item, section: s) })
        }
    }

    private func aufbau() -> UICollectionViewLayout {
        let k = UICollectionViewCompositionalLayoutConfiguration()
        k.contentInsetsReference = .none
        return UICollectionViewCompositionalLayout(sectionProvider: { [weak self] i, _ in
            guard let self, self.teile.indices.contains(i) else { return nil }
            @MainActor func abschnitt(_ g: CGSize, text: CGFloat, zeile: Bool, luft: CGFloat) -> NSCollectionLayoutSection {
                let h = g.height + text
                let e = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .absolute(g.width), heightDimension: .absolute(h)))
                let gruppe = zeile ? NSCollectionLayoutGroup.horizontal(layoutSize: .init(widthDimension: .absolute(g.width), heightDimension: .absolute(h)), subitems: [e])
                    : .horizontal(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(h)), repeatingSubitem: e, count: 6)
                if !zeile { gruppe.interItemSpacing = .fixed(luft) }
                let a = NSCollectionLayoutSection(group: gruppe)
                a.interGroupSpacing = luft
                a.contentInsets = .init(top: 24, leading: 80, bottom: 36, trailing: 80)
                if zeile { a.orthogonalScrollingBehavior = .continuous }
                return a
            }
            let a: NSCollectionLayoutSection
            switch self.teile[i] {
            case .filter: return abschnitt(CGSize(width: 400, height: 70), text: 0, zeile: true, luft: 30)
            case .personen: a = abschnitt(Self.personengroesse, text: 74, zeile: true, luft: 50)
            case .alben, .orte: a = abschnitt(Self.albumgroesse, text: 104, zeile: true, luft: 44)
            case .fotos: a = abschnitt(Self.fotogroesse, text: 0, zeile: false, luft: 34)
            }
            a.boundarySupplementaryItems = [.init(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(50)), elementKind: UICollectionView.elementKindSectionHeader, alignment: .top)]
            return a
        }, configuration: k)
    }

    func numberOfSections(in _: UICollectionView) -> Int { teile.count }

    func collectionView(_: UICollectionView, numberOfItemsInSection s: Int) -> Int {
        switch teile[s] {
        case .filter: 4
        case .fotos: liste?.anzahl ?? 0
        default: treffer[teile[s]]?.count ?? 0
        }
    }

    func collectionView(_ v: UICollectionView, cellForItemAt p: IndexPath) -> UICollectionViewCell {
        if teile[p.section] == .filter {
            let z = v.dequeueReusableCell(withReuseIdentifier: "f", for: p) as! Filterzelle
            switch p.item {
            case 0: z.zeigen("calendar", frage.jahr.map { String($0) } ?? String(localized: "Alle Jahre"), an: frage.jahr != nil)
            case 1: z.zeigen(frage.favoriten ? "heart.fill" : "heart", String(localized: "Nur Favoriten"), an: frage.favoriten)
            case 2: z.zeigen("photo.on.rectangle", frage.art.name, an: frage.art != .alles)
            default: z.zeigen("play.rectangle.fill", String(localized: "Als Wandbild zeigen"), an: false)
            }
            return z
        }
        let z = v.dequeueReusableCell(withReuseIdentifier: Zelle.kennung, for: p) as! Zelle
        switch teile[p.section] {
        case .fotos: z.zeigen(liste?.foto(IndexPath(item: p.item, section: 0)), Self.fotogroesse)
        case .personen: z.zeigen(treffer[.personen]![p.item], Self.personengroesse)
        default: z.zeigen(treffer[teile[p.section]]![p.item], Self.albumgroesse)
        }
        return z
    }

    func collectionView(_: UICollectionView, willDisplay _: UICollectionViewCell, forItemAt p: IndexPath) {
        if teile.indices.contains(p.section), teile[p.section] == .fotos { liste?.mehr(ab: p.item) }
    }

    func collectionView(_ v: UICollectionView, viewForSupplementaryElementOfKind a: String, at p: IndexPath) -> UICollectionReusableView {
        let u = v.dequeueReusableSupplementaryView(ofKind: a, withReuseIdentifier: "u", for: p) as! Ueberschrift
        switch teile[p.section] {
        case .filter: u.text.text = nil
        case .personen: u.text.text = String(localized: "Personen")
        case .alben: u.text.text = String(localized: "Alben")
        case .orte: u.text.text = String(localized: "Orte")
        case .fotos: u.text.text = frage.leer ? String(localized: "Neueste") : String(localized: "Passende Fotos")
        }
        return u
    }

    func collectionView(_: UICollectionView, didSelectItemAt p: IndexPath) {
        let t = teile[p.section]
        switch t {
        case .filter: filtern(p.item)
        case .fotos:
            guard let liste, liste.foto(IndexPath(item: p.item, section: 0)) != nil else { return }
            oeffnen(BetrachterController(liste, IndexPath(item: p.item, section: 0)))
        case .personen, .alben, .orte:
            guard let k = treffer[t]?[p.item], let c = KachelController.ziel(t == .personen ? .personen : t == .alben ? .alben : .orte, k, orte[k.id]) else { return }
            let n = UINavigationController(rootViewController: c)
            n.setNavigationBarHidden(true, animated: false)
            oeffnen(n)
        }
    }

    /// Über der Suche, damit Text und Treffer danach noch dastehen.
    private func oeffnen(_ c: UIViewController) {
        c.modalPresentationStyle = .fullScreen
        c.modalTransitionStyle = .crossDissolve
        c.view.backgroundColor = .black
        present(c, animated: true)
    }

    private func filtern(_ i: Int) {
        func neu() { raster.reconfigureItems(at: (0..<4).map { IndexPath(item: $0, section: 0) }); suchen(sofort: true) }
        switch i {
        case 0:
            let a = UIAlertController(title: String(localized: "Jahr"), message: nil, preferredStyle: .actionSheet)
            a.addAction(UIAlertAction(title: String(localized: "Alle Jahre"), style: .default) { _ in self.frage.jahr = nil; neu() })
            Task {
                let jahre = ((try? await Modell.eins.quellen.monate(.alle)) ?? []).map(\.jahr).reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }
                for j in jahre { a.addAction(UIAlertAction(title: String(j), style: .default) { _ in self.frage.jahr = j; neu() }) }
                a.addAction(UIAlertAction(title: String(localized: "Abbrechen"), style: .cancel))
                present(a, animated: true)
            }
        case 1: frage.favoriten.toggle(); neu()
        case 2: frage.art = Suchfrage.Art.allCases[(Suchfrage.Art.allCases.firstIndex(of: frage.art)! + 1) % 3]; neu()
        default: wandbildZeigen(.suche(frage), von: self)
        }
    }
}

/// Umschalter über den Treffern.
final class Filterzelle: UICollectionViewCell {
    private let text = UILabel()
    private let bild = UIImageView()
    private var an = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 35
        contentView.layer.cornerCurve = .continuous
        text.font = .preferredFont(forTextStyle: .callout)
        text.adjustsFontSizeToFitWidth = true
        text.minimumScaleFactor = 0.7
        let s = UIStackView(arrangedSubviews: [bild, text])
        s.spacing = 16; s.alignment = .center
        bild.setContentHuggingPriority(.required, for: .horizontal)
        bild.setContentCompressionResistancePriority(.required, for: .horizontal)
        s.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(s)
        NSLayoutConstraint.activate([s.centerXAnchor.constraint(equalTo: contentView.centerXAnchor), s.centerYAnchor.constraint(equalTo: contentView.centerYAnchor), s.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, constant: -50)])
        isAccessibilityElement = true
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    func zeigen(_ symbol: String, _ t: String, an: Bool) {
        bild.image = UIImage(systemName: symbol); text.text = t; self.an = an
        accessibilityLabel = t
        accessibilityTraits = an ? [.button, .selected] : .button
        faerben()
    }

    private func faerben() {
        contentView.backgroundColor = isFocused ? .white : UIColor(white: 1, alpha: an ? 0.38 : 0.14)
        let f: UIColor = isFocused ? .black : .white
        text.textColor = f; bild.tintColor = f
        contentView.transform = isFocused ? CGAffineTransform(scaleX: 1.07, y: 1.07) : .identity
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with c: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: c)
        c.addCoordinatedAnimations { self.faerben() }
    }
}

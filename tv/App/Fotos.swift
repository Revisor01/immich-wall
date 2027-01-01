import ImmichWallKern
import UIKit

/// Raster aller Fotos eines Bestands, nach Monaten oder am Stück, mit Sprungleiste für Jahre.
final class FotosController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private static let spalten = 6, luft: CGFloat = 34
    private let liste: Fotoliste
    private let titeltext: String?
    private let wand: Wandwunsch?
    private let hinweis = Hinweis()
    private var raster: UICollectionView!
    private var leiste: Jahresleiste?
    private var gestartet = false

    init(_ l: Fotoliste, titel: String?, wand: Wandwunsch?) {
        liste = l; titeltext = titel; self.wand = wand
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    private var breiteRaster: CGFloat { 1920 - 160 - (liste.bestand == .alle ? 210 : 0) }
    private var kachel: CGSize {
        let b = ((breiteRaster - Self.luft * CGFloat(Self.spalten - 1)) / CGFloat(Self.spalten)).rounded(.down)
        return CGSize(width: b, height: (b * 0.75).rounded())
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        raster = UICollectionView(frame: view.bounds, collectionViewLayout: aufbau())
        raster.dataSource = self; raster.delegate = self
        raster.remembersLastFocusedIndexPath = true
        raster.clipsToBounds = false
        raster.backgroundColor = .clear
        raster.register(Zelle.self, forCellWithReuseIdentifier: Zelle.kennung)
        raster.register(Ueberschrift.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "u")
        raster.register(Kopf.self, forSupplementaryViewOfKind: "kopf", withReuseIdentifier: "k")
        raster.accessibilityIdentifier = "raster"
        raster.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(raster)
        setContentScrollView(raster)
        if liste.bestand == .alle {
            let l = Jahresleiste { [weak self] in self?.springen($0) }
            l.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(l)
            NSLayoutConstraint.activate([
                l.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -60), l.widthAnchor.constraint(equalToConstant: 210),
                l.topAnchor.constraint(equalTo: view.topAnchor, constant: 170), l.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
            leiste = l
        }
        hinweis.frame = view.bounds
        hinweis.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hinweis)
        hinweis.zeigen(.laedt)
        liste.beobachten(self) { [weak self] in self?.geaendert($0) }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Favoriten ändern sich unterwegs, alles andere reicht ab und zu.
        let alt = liste.geladen.map { Date().timeIntervalSince($0) > 1800 } ?? false
        if !gestartet || liste.bestand == .favoriten || alt { gestartet = true; neu() }
    }

    private func neu() {
        if liste.monate.isEmpty { hinweis.zeigen(.laedt) }
        Task { await liste.starten() }
    }

    private func aufbau() -> UICollectionViewLayout {
        let g = kachel, rand = self.liste.bestand == .alle ? 210.0 : 0
        let element = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .absolute(g.width), heightDimension: .absolute(g.height)))
        let reihe = NSCollectionLayoutGroup.horizontal(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(g.height)), repeatingSubitem: element, count: Self.spalten)
        reihe.interItemSpacing = .fixed(Self.luft)
        let a = NSCollectionLayoutSection(group: reihe)
        a.interGroupSpacing = Self.luft
        a.contentInsets = .init(top: 24, leading: 80, bottom: 50, trailing: 80 + rand)
        if liste.mitUeberschriften {
            a.boundarySupplementaryItems = [.init(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(50)), elementKind: UICollectionView.elementKindSectionHeader, alignment: .top)]
        }
        let k = UICollectionViewCompositionalLayoutConfiguration()
        if titeltext != nil || wand != nil {
            k.boundarySupplementaryItems = [.init(layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(150)), elementKind: "kopf", alignment: .top)]
        }
        // Der Rand für ältere Fernseher steckt schon in den Abschnitten.
        k.contentInsetsReference = .none
        return UICollectionViewCompositionalLayout(section: a, configuration: k)
    }

    private func geaendert(_ a: Fotoliste.Aenderung) {
        switch a {
        case .alles:
            switch liste.zustand {
            case .laedt: hinweis.zeigen(.laedt)
            case .bereit: hinweis.zeigen(nil)
            case .leer: hinweis.zeigen(leer)
            case .fehler(let t): hinweis.zeigen(.fehler(t) { [weak self] in self?.neu() })
            }
            raster.reloadData()
            leiste?.zeigen(liste.monate)
        case .abschnitt(let s): raster.reconfigureItems(at: raster.indexPathsForVisibleItems.filter { $0.section == s })
        case .eingefuegt(let r): raster.performBatchUpdates { raster.insertItems(at: r.map { IndexPath(item: $0, section: 0) }) }
        case .foto(let p): raster.reconfigureItems(at: raster.indexPathsForVisibleItems.filter { $0 == p })
        }
    }

    private var leer: Hinweis.Art {
        switch liste.bestand {
        case .favoriten: .leer("heart", String(localized: "Noch keine Favoriten. Öffne ein Foto und wähle das Herz."))
        default: .leer("photo.on.rectangle.angled", String(localized: "Hier gibt es keine Fotos."))
        }
    }

    private func springen(_ abschnitt: Int) {
        guard liste.monate.indices.contains(abschnitt) else { return }
        liste.laden(abschnitt)
        raster.scrollToItem(at: IndexPath(item: 0, section: abschnitt), at: .centeredVertically, animated: false)
        ziel = IndexPath(item: 0, section: abschnitt)
    }

    /// Nach einem Sprung landet der Fokus dort statt am zuletzt besuchten Foto.
    private var ziel: IndexPath?
    func indexPathForPreferredFocusedView(in _: UICollectionView) -> IndexPath? { ziel }

    func numberOfSections(in _: UICollectionView) -> Int { liste.monate.count }
    func collectionView(_: UICollectionView, numberOfItemsInSection s: Int) -> Int { liste.monate[s].anzahl }

    func collectionView(_ v: UICollectionView, cellForItemAt p: IndexPath) -> UICollectionViewCell {
        let z = v.dequeueReusableCell(withReuseIdentifier: Zelle.kennung, for: p) as! Zelle, f = liste.foto(p)
        if f == nil { liste.laden(p.section) }
        z.zeigen(f, kachel)
        return z
    }

    func collectionView(_: UICollectionView, willDisplay _: UICollectionViewCell, forItemAt p: IndexPath) { liste.mehr(ab: p.item) }

    func collectionView(_ v: UICollectionView, viewForSupplementaryElementOfKind art: String, at p: IndexPath) -> UICollectionReusableView {
        if art == "kopf" {
            let k = v.dequeueReusableSupplementaryView(ofKind: art, withReuseIdentifier: "k", for: p) as! Kopf
            k.zeigen(titeltext, wand.map { w in { [weak self] in if let self { wandbildZeigen(w, von: self) } } })
            return k
        }
        let u = v.dequeueReusableSupplementaryView(ofKind: art, withReuseIdentifier: "u", for: p) as! Ueberschrift
        u.text.text = liste.monate[p.section].name
        return u
    }

    func collectionView(_: UICollectionView, didSelectItemAt p: IndexPath) {
        guard liste.foto(p) != nil else { return }
        let b = BetrachterController(liste, p)
        b.zuletzt = { [weak self] p in
            guard let self, p.section < self.raster.numberOfSections, p.item < self.raster.numberOfItems(inSection: p.section) else { return }
            self.ziel = p
            self.raster.scrollToItem(at: p, at: .centeredVertically, animated: false)
            self.raster.setNeedsFocusUpdate()
        }
        b.modalPresentationStyle = .fullScreen
        b.modalTransitionStyle = .crossDissolve
        present(b, animated: true)
    }

    func collectionView(_: UICollectionView, didUpdateFocusIn c: UICollectionViewFocusUpdateContext, with _: UIFocusAnimationCoordinator) {
        guard let p = c.nextFocusedIndexPath else { return }
        ziel = p
        leiste?.markieren(liste.monate[p.section])
    }
}

final class Ueberschrift: UICollectionReusableView {
    let text = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        text.font = .preferredFont(forTextStyle: .headline)
        text.frame = bounds
        text.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        text.accessibilityTraits = .header
        addSubview(text)
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }
}

/// Titel einer geöffneten Übersicht und „Als Wandbild zeigen“.
final class Kopf: UICollectionReusableView {
    private let titel = UILabel()
    private let knopf = UIButton(type: .system)
    private var tun: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        titel.font = .preferredFont(forTextStyle: .title2)
        titel.adjustsFontSizeToFitWidth = true
        titel.minimumScaleFactor = 0.6
        var k = UIButton.Configuration.gray()
        k.title = String(localized: "Als Wandbild zeigen")
        k.image = UIImage(systemName: "play.rectangle.fill")
        k.imagePadding = 14
        knopf.configuration = k
        knopf.accessibilityIdentifier = "alsWandbild"
        knopf.addAction(UIAction { [weak self] _ in self?.tun?() }, for: .primaryActionTriggered)
        knopf.setContentCompressionResistancePriority(.required, for: .horizontal)
        for v in [titel, knopf] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            titel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 80), titel.centerYAnchor.constraint(equalTo: centerYAnchor),
            knopf.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -80), knopf.centerYAnchor.constraint(equalTo: centerYAnchor),
            titel.trailingAnchor.constraint(lessThanOrEqualTo: knopf.leadingAnchor, constant: -40),
        ])
        // Der Knopf sitzt rechts außen, von jedem Foto darunter soll „hoch“ ihn treffen.
        let g = UIFocusGuide()
        addLayoutGuide(g)
        g.preferredFocusEnvironments = [knopf]
        NSLayoutConstraint.activate([g.leadingAnchor.constraint(equalTo: leadingAnchor), g.trailingAnchor.constraint(equalTo: knopf.leadingAnchor), g.topAnchor.constraint(equalTo: knopf.topAnchor), g.bottomAnchor.constraint(equalTo: knopf.bottomAnchor)])
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    func zeigen(_ t: String?, _ f: (() -> Void)?) { titel.text = t; tun = f; knopf.isHidden = f == nil }
}

/// Jahre am rechten Rand; ein Klick springt hin und klappt die Monate auf.
final class Jahresleiste: UIView, UITableViewDataSource, UITableViewDelegate {
    private enum Zeile: Equatable { case jahr(Int, Int), monat(String, Int) }
    private let tabelle = UITableView(frame: .zero, style: .plain)
    private let springen: (Int) -> Void
    private var monate: [Monat] = []
    private var zeilen: [Zeile] = []
    private var offen: Int?

    init(_ s: @escaping (Int) -> Void) {
        springen = s
        super.init(frame: .zero)
        tabelle.dataSource = self; tabelle.delegate = self
        tabelle.register(UITableViewCell.self, forCellReuseIdentifier: "z")
        tabelle.remembersLastFocusedIndexPath = true
        tabelle.backgroundColor = .clear
        tabelle.rowHeight = 64
        tabelle.contentInset.bottom = 60
        tabelle.showsVerticalScrollIndicator = false
        tabelle.clipsToBounds = false
        tabelle.accessibilityIdentifier = "jahre"
        tabelle.frame = bounds
        tabelle.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(tabelle)
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    func zeigen(_ m: [Monat]) {
        monate = m
        if offen == nil { offen = m.first?.jahr }
        aufbauen()
        isHidden = m.isEmpty
        tabelle.reloadData()
    }

    private func aufbauen() {
        var letztes: Int?
        zeilen = []
        for (i, m) in monate.enumerated() {
            if m.jahr != letztes { zeilen.append(.jahr(m.jahr, i)); letztes = m.jahr }
            if m.jahr == offen { zeilen.append(.monat(m.kurz, i)) }
        }
    }

    /// Hält die Leiste beim Blättern auf dem Jahr, das gerade zu sehen ist.
    func markieren(_ m: Monat) {
        if m.jahr != offen { aufklappen(m.jahr) }
        guard let i = zeilen.firstIndex(where: { if case .monat(_, let n) = $0 { monate[n] == m } else { false } }) else { return }
        tabelle.scrollToRow(at: IndexPath(row: i, section: 0), at: .middle, animated: false)
        ziel = IndexPath(row: i, section: 0)
    }

    private var ziel: IndexPath?
    func indexPathForPreferredFocusedView(in _: UITableView) -> IndexPath? { ziel }

    private func aufklappen(_ jahr: Int) {
        let alt = zeilen
        offen = jahr
        aufbauen()
        // Nur ein- und ausklappen, damit der Fokus auf dem Jahr bleibt.
        let d = zeilen.map { "\($0)" }.difference(from: alt.map { "\($0)" })
        tabelle.performBatchUpdates {
            for c in d {
                switch c {
                case .remove(let i, _, _): tabelle.deleteRows(at: [IndexPath(row: i, section: 0)], with: .fade)
                case .insert(let i, _, _): tabelle.insertRows(at: [IndexPath(row: i, section: 0)], with: .fade)
                }
            }
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { zeilen.count }

    func tableView(_ t: UITableView, cellForRowAt p: IndexPath) -> UITableViewCell {
        let z = t.dequeueReusableCell(withIdentifier: "z", for: p)
        var k = UIListContentConfiguration.cell()
        k.directionalLayoutMargins = .init(top: 0, leading: 16, bottom: 0, trailing: 0)
        k.textProperties.adjustsFontSizeToFitWidth = true
        k.textProperties.numberOfLines = 1
        k.textProperties.lineBreakMode = .byClipping
        switch zeilen[p.row] {
        case .jahr(let j, _): k.text = String(j); k.textProperties.font = .preferredFont(forTextStyle: .headline)
        case .monat(let n, _): k.text = n; k.textProperties.font = .preferredFont(forTextStyle: .body); k.textProperties.color = .secondaryLabel
        }
        let farbe = k.textProperties.color
        z.configurationUpdateHandler = { z, zustand in
            k.textProperties.color = zustand.isFocused ? .black : farbe
            z.contentConfiguration = k
        }
        z.backgroundColor = .clear
        return z
    }

    func tableView(_: UITableView, didSelectRowAt p: IndexPath) {
        switch zeilen[p.row] {
        case .jahr(let j, let i): if j != offen { aufklappen(j) }; springen(i)
        case .monat(_, let i): springen(i)
        }
    }
}

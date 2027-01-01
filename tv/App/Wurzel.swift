import ImmichWallKern
import SwiftUI
import UIKit

/// Wechselt zwischen Anmeldung und Reitern und öffnet das Wandbild darüber.
final class Wurzel: UIViewController {
    private var inhalt: UIViewController?
    private var reiter: UITabBarController?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        Modell.eins.zugangGeaendert = { [weak self] in self?.aufbauen() }
        aufbauen()
        Waechter.eins.gesperrt = { [weak self] in
            guard let self, self.reiter != nil else { return true }
            return self.kette.contains { $0 is WandbildController || ($0 as? BetrachterController)?.spieltVideo == true }
        }
        Waechter.eins.starten = { [weak self] in
            guard let self else { return }
            let w = WandbildController(Modell.eins.fern.wand)
            Waechter.eins.beenden = { [weak w] in w?.schliessen() }
            self.zeigen(w)
        }
        Waechter.eins.beginnen()
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] { [reiter?.selectedViewController ?? inhalt].compactMap { $0 } }

    private var kette: [UIViewController] { Array(sequence(first: self as UIViewController) { $0.presentedViewController }) }

    private func zeigen(_ c: UIViewController) {
        c.modalPresentationStyle = .fullScreen
        c.modalTransitionStyle = .crossDissolve
        kette.last?.present(c, animated: true)
    }

    func oeffnen(_ ziel: Sprungziel?) {
        guard let ziel, reiter != nil else { return }
        switch ziel {
        case .wandbild:
            guard !kette.contains(where: { $0 is WandbildController }) else { return }
            zeigen(WandbildController(Modell.eins.fern.wand))
        case .foto(let id):
            Waechter.eins.beenden = nil
            let liste = Fotoliste(.einzelne([Foto(id: id)]), Modell.eins.quellen)
            let tun = { [weak self] in
                Task { await liste.starten(); self?.zeigen(BetrachterController(liste, IndexPath(item: 0, section: 0))) }
            }
            if presentedViewController != nil { dismiss(animated: false) { _ = tun() } } else { _ = tun() }
        }
    }

    private func aufbauen() {
        if presentedViewController != nil { dismiss(animated: false) }
        inhalt?.willMove(toParent: nil); inhalt?.view.removeFromSuperview(); inhalt?.removeFromParent()
        let neu: UIViewController
        if Modell.eins.zugang.hatImmich {
            let r = UITabBarController()
            r.viewControllers = seiten()
            // Ohne Vorgabe startet die App auf dem Wandbild, dem ersten Reiter.
            reiter = r; neu = r
        } else {
            reiter = nil; neu = UIHostingController(rootView: AnmeldungAnsicht())
        }
        inhalt = neu
        addChild(neu)
        neu.view.frame = view.bounds
        neu.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(neu.view)
        neu.didMove(toParent: self)
        setNeedsFocusUpdate()
    }

    private func seiten() -> [UIViewController] {
        let q = Modell.eins.quellen
        func seite(_ c: UIViewController, _ titel: String?, _ kennung: String, bild: String? = nil) -> UIViewController {
            let n = UINavigationController(rootViewController: c)
            n.tabBarItem = UITabBarItem(title: titel, image: bild.flatMap { UIImage(systemName: $0) }, selectedImage: nil)
            n.tabBarItem.accessibilityIdentifier = "reiter.\(kennung)"
            // Die Reiter sagen schon, wo man ist; die Leiste kostete nur Platz.
            n.setNavigationBarHidden(true, animated: false)
            return n
        }
        let start = UIHostingController(rootView: WandbildSeite { [weak self] e in self?.zeigen(WandbildController(e ?? Modell.eins.fern.wand)) })
        let suche = UISearchContainerViewController(searchController: SucheController.neu())
        let einstellungen = seite(UIHostingController(rootView: EinstellungenSeite()), nil, "einstellungen", bild: "gearshape")
        einstellungen.tabBarItem.accessibilityLabel = String(localized: "Einstellungen")
        let sucheSeite = seite(suche, nil, "suche", bild: "magnifyingglass")
        sucheSeite.tabBarItem.accessibilityLabel = String(localized: "Suche")
        return [
            seite(start, String(localized: "Wandbild"), "wandbild"),
            seite(FotosController(Fotoliste(.alle, q), titel: nil, wand: nil), String(localized: "Fotos"), "fotos"),
            seite(KachelController(.alben), String(localized: "Alben"), "alben"),
            seite(KachelController(.personen), String(localized: "Personen"), "personen"),
            seite(KachelController(.orte), String(localized: "Orte"), "orte"),
            seite(FotosController(Fotoliste(.favoriten, q), titel: String(localized: "Favoriten"), wand: .favoriten), String(localized: "Favoriten"), "favoriten"),
            sucheSeite, einstellungen,
        ]
    }
}

/// Auswahl, die „Als Wandbild zeigen“ nur für diesmal laufen lässt.
enum Wandwunsch {
    case favoriten, album(AlbumWahl), person(AlbumWahl), ort(String), suche(Suchfrage)

    @MainActor var einstellungen: Einstellungen {
        var e = Modell.eins.fern.wand
        e.motivwahl = .zufall; e.nurFavoriten = false; e.jahrVon = nil; e.jahrBis = nil; e.jahreszeit = .alle; e.ort = nil; e.menschen = .egal; e.helligkeit = .alle
        switch self {
        case .favoriten: e.nurFavoriten = true
        case .album(let a): e.motivwahl = .alben; e.alben = [a]
        case .person(let p): e.motivwahl = .personen; e.personen = [p]; e.personenZusammen = false
        case .ort(let o): e.ort = o
        case .suche(let s):
            if !s.leer { e.motivwahl = .eigene; e.eigeneWoerter = [s.text] }
            e.nurFavoriten = s.favoriten; e.jahrVon = s.jahr; e.jahrBis = s.jahr
        }
        return e
    }
}

@MainActor
func wandbildZeigen(_ w: Wandwunsch, von c: UIViewController) {
    let ziel = WandbildController(w.einstellungen, aufZeit: true)
    ziel.modalPresentationStyle = .fullScreen
    ziel.modalTransitionStyle = .crossDissolve
    c.present(ziel, animated: true)
}

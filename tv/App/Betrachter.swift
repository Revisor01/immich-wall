import AVKit
import ImmichWallKern
import UIKit

/// Ein Foto im Vollbild; links und rechts blättern durch die ganze Übersicht.
final class BetrachterController: VollbildController {
    private let liste: Fotoliste
    private var stelle: IndexPath
    private var foto: Foto?
    private var vorn = UIImageView()
    private let warte = UIActivityIndicatorView(style: .large)
    private let spiel = UIImageView(image: UIImage(systemName: "play.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 130, weight: .regular)))
    private var laden: Task<Void, Never>?
    private var vorher: [Task<Void, Never>] = []
    private(set) var spieltVideo = false
    private var ende: NSObjectProtocol?
    /// Meldet beim Schließen, wo man stehen geblieben ist.
    var zuletzt: (IndexPath) -> Void = { _ in }

    init(_ l: Fotoliste, _ p: IndexPath) { liste = l; stelle = p; super.init(nibName: nil, bundle: nil) }
    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        flaeche.accessibilityIdentifier = "betrachter"
        vorn.frame = flaeche.bounds
        vorn.contentMode = .scaleAspectFit
        flaeche.addSubview(vorn)
        spiel.tintColor = .white
        spiel.layer.shadowOpacity = 0.5; spiel.layer.shadowRadius = 16; spiel.layer.shadowOffset = .zero
        for v in [warte, spiel] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
            NSLayoutConstraint.activate([v.centerXAnchor.constraint(equalTo: view.centerXAnchor), v.centerYAnchor.constraint(equalTo: view.centerYAnchor)])
        }
        spiel.isHidden = true
        zeigen(0)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard isBeingDismissed else { return }
        laden?.cancel(); vorher.forEach { $0.cancel() }
        zuletzt(stelle)
    }

    private var kante: Int { Modell.vierK ? 3840 : 1920 }

    /// Erst die kleine Fassung, dann die scharfe; `richtung` schiebt das neue Foto herein.
    private func zeigen(_ richtung: Int) {
        laden?.cancel()
        let q = Modell.eins.quellen, p = stelle, k = kante, voll = Modell.eins.groesse == "fullsize"
        warte.startAnimating()
        laden = Task { [weak self] in
            guard let self else { return }
            guard let f = await self.liste.holen(p), !Task.isCancelled else { if !Task.isCancelled { self.warte.stopAnimating() }; return }
            self.foto = f
            self.spiel.isHidden = !f.istVideo
            self.flaeche.accessibilityLabel = [f.istVideo ? String(localized: "Video") : String(localized: "Foto"), Quellen.tag(f.zeit), f.ort].compactMap { $0 }.joined(separator: ", ")
            self.flaeche.accessibilityValue = "\(self.nummer) / \(self.liste.anzahl)"
            var gezeigt = false
            @MainActor func setzen(_ b: UIImage) { self.setzen(b, gezeigt ? 0 : richtung, hart: gezeigt); gezeigt = true }
            if Bildlader.eins.vorhanden(f.gross, .ganz(k)) == nil, let b = try? await Bildlader.eins.bild(f.klein, .ganz(480), q), !Task.isCancelled { setzen(b) }
            do {
                let b = try await Bildlader.eins.bild(f.gross, .ganz(k), q)
                guard !Task.isCancelled else { return }
                setzen(b)
            } catch { if !Task.isCancelled, !gezeigt { self.hinweis(klartext(error)) } }
            self.warte.stopAnimating()
            self.nachbarn()
            if self.infoOffen { self.infoZeigen(f.id) }
            if voll, !f.istVideo {
                // Erst wenn jemand stehen bleibt, lohnt die volle Auflösung.
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled, let b = try? await Bildlader.eins.bild("assets/\(f.id)/thumbnail?size=fullsize", .ganz(k), q), !Task.isCancelled else { return }
                setzen(b)
            }
        }
    }

    private var nummer: Int { liste.monate[..<stelle.section].reduce(0) { $0 + $1.anzahl } + stelle.item + 1 }

    private func setzen(_ b: UIImage, _ richtung: Int, hart: Bool) {
        if hart || richtung == 0 { vorn.image = b; return }
        let alt = vorn, neu = UIImageView(image: b), weite = flaeche.bounds.width * 0.25 * CGFloat(richtung), ruhig = UIAccessibility.isReduceMotionEnabled
        neu.contentMode = .scaleAspectFit
        neu.frame = flaeche.bounds
        neu.alpha = 0
        if !ruhig { neu.transform = CGAffineTransform(translationX: weite, y: 0) }
        flaeche.addSubview(neu)
        vorn = neu
        UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            neu.alpha = 1; neu.transform = .identity
            alt.alpha = 0
            if !ruhig { alt.transform = CGAffineTransform(translationX: -weite, y: 0) }
        } completion: { _ in alt.removeFromSuperview() }
    }

    private func nachbarn() {
        vorher.forEach { $0.cancel() }
        let q = Modell.eins.quellen, k = kante
        vorher = [liste.nach(stelle), liste.vor(stelle)].compactMap { $0 }.map { p in
            Task { if let f = await liste.holen(p), !Task.isCancelled { _ = try? await Bildlader.eins.bild(f.gross, .ganz(k), q) } }
        }
        liste.mehr(ab: stelle.item)
    }

    private func blaettern(_ r: Int) {
        guard let p = r > 0 ? liste.nach(stelle) : liste.vor(stelle) else { return }
        stelle = p
        zeigen(r)
    }

    override func druck(_ t: UIPress.PressType) {
        switch t {
        case .leftArrow: blaettern(-1)
        case .rightArrow: blaettern(1)
        case .select where foto?.istVideo == true, .playPause where foto?.istVideo == true: abspielen()
        default: leisteZeigen()
        }
    }

    override var leistentitel: (String, String?) {
        let t = Quellen.tag(foto?.zeit)
        return (foto?.ort ?? t ?? String(localized: "Foto"), foto?.ort == nil ? nil : t)
    }

    override func aktionen() -> [Aktion] {
        guard let f = foto else { return [] }
        var l: [Aktion] = []
        if f.istVideo { l.append(Aktion(id: "abspielen", symbol: "play.fill", titel: String(localized: "Abspielen")) { [weak self] in self?.leisteSchliessen(); self?.abspielen() }) }
        l.append(Aktion(id: "herz", symbol: f.favorit ? "heart.fill" : "heart", titel: f.favorit ? String(localized: "Favorit") : String(localized: "Merken")) { [weak self] in
            self?.herz(f.id, !f.favorit) { if self?.foto?.id == f.id { self?.foto?.favorit = !f.favorit }; self?.liste.favorit(f.id, !f.favorit) }
        })
        l.append(Aktion(id: "infos", symbol: "info.circle", titel: String(localized: "Infos")) { [weak self] in self?.infoZeigen(f.id) })
        if !f.istVideo { l.append(Aktion(id: "aehnlich", symbol: "square.stack.3d.up", titel: String(localized: "Ähnliche")) { [weak self] in self?.uebersicht(.aehnlich(f.id), titel: String(localized: "Ähnliche Fotos"), wand: nil) }) }
        return l
    }

    // MARK: Video

    private func abspielen() {
        guard let f = foto, f.istVideo, let r = Modell.eins.quellen.anfrage("assets/\(f.id)/video/playback"), let url = r.url else { return }
        // Der Schlüssel gehört in den Kopf; in der Adresse stünde er in Serverprotokollen.
        let a = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": r.allHTTPHeaderFields ?? [:]])
        let s = AVPlayerViewController()
        s.player = AVPlayer(playerItem: AVPlayerItem(asset: a))
        spieltVideo = true
        ende = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: s.player?.currentItem, queue: .main) { [weak s] _ in
            MainActor.assumeIsolated { s?.dismiss(animated: true) }
        }
        present(s, animated: true) { s.player?.play() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        spieltVideo = false
        ende.map(NotificationCenter.default.removeObserver)
        ende = nil
    }
}

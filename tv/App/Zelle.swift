import ImmichWallKern
import UIKit

/// Kachel mit Bild, auf Wunsch mit Titel darunter; hebt sich im Fokus wie bei Apple.
final class Zelle: UICollectionViewCell {
    static let kennung = "zelle"
    private let bild = UIImageView()
    private let titel = UILabel()
    private let zeile = UILabel()
    private let marke = UILabel()
    private let herz = UIImageView(image: UIImage(systemName: "heart.fill"))
    private var hoehe: NSLayoutConstraint!
    private var laden: Task<Void, Never>?
    private var pfad: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = false; contentView.clipsToBounds = false
        bild.adjustsImageWhenAncestorFocused = true
        bild.masksFocusEffectToContents = true
        bild.contentMode = .scaleAspectFill
        titel.font = .preferredFont(forTextStyle: .callout)
        zeile.font = .preferredFont(forTextStyle: .caption1)
        titel.adjustsFontSizeToFitWidth = true; titel.minimumScaleFactor = 0.7
        titel.textColor = .secondaryLabel; zeile.textColor = .secondaryLabel
        for l in [titel, zeile] { l.textAlignment = .center }
        marke.font = .monospacedDigitSystemFont(ofSize: 24, weight: .semibold)
        marke.textColor = .white
        herz.tintColor = .white
        herz.preferredSymbolConfiguration = .init(pointSize: 24, weight: .bold)
        for v in [marke, herz] { v.layer.shadowOpacity = 0.8; v.layer.shadowRadius = 5; v.layer.shadowOffset = .zero }
        for v in [bild, titel, zeile] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; contentView.addSubview(v) }
        // Auf dem Bild, damit die Marken im Fokus mitwandern.
        for v in [marke, herz] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; bild.overlayContentView.addSubview(v) }
        hoehe = bild.heightAnchor.constraint(equalToConstant: 100)
        let o = bild.overlayContentView
        NSLayoutConstraint.activate([
            bild.topAnchor.constraint(equalTo: contentView.topAnchor), bild.leadingAnchor.constraint(equalTo: contentView.leadingAnchor), bild.trailingAnchor.constraint(equalTo: contentView.trailingAnchor), hoehe,
            titel.topAnchor.constraint(equalTo: bild.bottomAnchor, constant: 26), titel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor), titel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            zeile.topAnchor.constraint(equalTo: titel.bottomAnchor, constant: 2), zeile.leadingAnchor.constraint(equalTo: titel.leadingAnchor), zeile.trailingAnchor.constraint(equalTo: titel.trailingAnchor),
            marke.trailingAnchor.constraint(equalTo: o.trailingAnchor, constant: -14), marke.bottomAnchor.constraint(equalTo: o.bottomAnchor, constant: -10),
            herz.leadingAnchor.constraint(equalTo: o.leadingAnchor, constant: 14), herz.bottomAnchor.constraint(equalTo: o.bottomAnchor, constant: -12),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    override func prepareForReuse() {
        super.prepareForReuse()
        laden?.cancel(); laden = nil
        pfad = nil
        bild.image = nil
    }

    func zeigen(_ f: Foto?, _ groesse: CGSize) {
        titel.text = nil; zeile.text = nil
        herz.isHidden = f?.favorit != true
        marke.isHidden = f?.istVideo != true
        marke.text = f?.istVideo == true ? "▶ " + (f?.dauer.map(Foto.dauertext) ?? "") : nil
        accessibilityLabel = f.map { [$0.istVideo ? String(localized: "Video") : String(localized: "Foto"), Quellen.tag($0.zeit), $0.ort, $0.favorit ? String(localized: "Favorit") : nil].compactMap { $0 }.joined(separator: ", ") }
        bildSetzen(f?.klein, groesse, kreis: false)
    }

    func zeigen(_ k: Kachel, _ groesse: CGSize) {
        titel.text = k.titel; zeile.text = k.zeile
        herz.isHidden = true; marke.isHidden = true
        accessibilityLabel = [k.titel, k.zeile].compactMap { $0 }.joined(separator: ", ")
        bildSetzen(k.bild, groesse, kreis: k.rund)
    }

    private func bildSetzen(_ p: String?, _ g: CGSize, kreis: Bool) {
        hoehe.constant = g.height
        let s = traitCollection.displayScale, form = kreis ? Bildlader.Form.kreis(Int(g.width * s)) : .kachel(CGSize(width: (g.width * s).rounded(), height: (g.height * s).rounded()), Int(14 * s))
        if let p, p == pfad, bild.image != nil { return }
        pfad = p
        laden?.cancel()
        if let p, let fertig = Bildlader.eins.vorhanden(p, form) { bild.image = fertig; return }
        bild.image = Self.leer(form)
        guard let p else { return }
        let q = Modell.eins.quellen
        laden = Task { [weak self] in
            guard let b = try? await Bildlader.eins.bild(p, form, q), !Task.isCancelled, let self, self.pfad == p else { return }
            self.bild.image = b
        }
    }

    private static var leere: [Bildlader.Form: UIImage] = [:]

    /// Grauer Platzhalter in derselben Form, sonst fehlte dem Fokus die Fläche.
    private static func leer(_ f: Bildlader.Form) -> UIImage? {
        if let b = leere[f] { return b }
        let g: CGSize, r: CGFloat
        switch f {
        case .kachel(let s, let n): g = s; r = CGFloat(n)
        case .kreis(let n): g = CGSize(width: n, height: n); r = CGFloat(n) / 2
        case .ganz: return nil
        }
        let b = Bildlader.malen(g, radius: r) { c in
            c.setFillColor(red: 0.17, green: 0.17, blue: 0.17, alpha: 1)
            c.fill(CGRect(origin: .zero, size: g))
        }
        leere[f] = b
        return b
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with c: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: c)
        let an = isFocused
        c.addCoordinatedAnimations { self.titel.textColor = an ? .label : .secondaryLabel; self.layer.zPosition = an ? 1 : 0 }
    }
}

/// Album, Person oder Ort.
struct Kachel: Equatable, Sendable {
    let id: String
    let titel: String
    var zeile: String?
    let bild: String?
    var rund = false
}

/// Hinweis statt leerer Fläche, auf Wunsch mit Knopf.
final class Hinweis: UIView {
    private let stapel = UIStackView()
    private let warte = UIActivityIndicatorView(style: .large)
    private let symbol = UIImageView()
    private let text = UILabel()
    private let knopf = UIButton(type: .system)
    private var tun: (() -> Void)?

    init() {
        super.init(frame: .zero)
        stapel.axis = .vertical; stapel.alignment = .center; stapel.spacing = 34
        symbol.tintColor = .secondaryLabel
        symbol.preferredSymbolConfiguration = .init(pointSize: 90, weight: .regular)
        text.font = .preferredFont(forTextStyle: .headline); text.textColor = .secondaryLabel
        text.numberOfLines = 0; text.textAlignment = .center
        knopf.setTitle(String(localized: "Noch einmal versuchen"), for: .normal)
        knopf.addAction(UIAction { [weak self] _ in self?.tun?() }, for: .primaryActionTriggered)
        for v in [warte, symbol, text, knopf] as [UIView] { stapel.addArrangedSubview(v) }
        stapel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stapel)
        NSLayoutConstraint.activate([stapel.centerXAnchor.constraint(equalTo: centerXAnchor), stapel.centerYAnchor.constraint(equalTo: centerYAnchor), stapel.widthAnchor.constraint(lessThanOrEqualToConstant: 1000)])
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    enum Art { case laedt, leer(String, String), fehler(String, () -> Void) }

    func zeigen(_ a: Art?) {
        isHidden = a == nil
        tun = nil
        warte.stopAnimating()
        symbol.isHidden = true; text.isHidden = true; knopf.isHidden = true
        switch a {
        case nil: break
        case .laedt: warte.startAnimating()
        case .leer(let s, let t): symbol.image = UIImage(systemName: s); text.text = t; symbol.isHidden = false; text.isHidden = false
        case .fehler(let t, let f):
            symbol.image = UIImage(systemName: "wifi.exclamationmark"); text.text = t; tun = f
            symbol.isHidden = false; text.isHidden = false; knopf.isHidden = false
        }
    }
}

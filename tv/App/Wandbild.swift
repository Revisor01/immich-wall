import ImmichWallKern
import SwiftUI
import UIKit

/// Ein Bild, fertig für den Bildschirm gerechnet.
struct Auftritt: Sendable {
    let bild: Bild
    let fertig: CGImage
    let weich: CGImage?
    let dunkleSchrift: Bool

    /// Rechnet abseits des Hauptthreads; nil, wenn das System die Datei inzwischen weggeräumt hat.
    static func bauen(_ b: Bild, flaeche: CGSize, fugen: Bool, ecke: Beschriftung.Ecke, weich: Bool) async -> Auftritt? {
        await Task.detached(priority: .userInitiated) {
            guard let f = b.alle.count > 1 ? Raster.bild(b.alle.map(\.datei), schirm: flaeche, fugen: fugen) : Rahmen.bild(b.datei, schirm: flaeche) else { return nil }
            let hell = Pruefung.helligkeitEcke(f, rechts: ecke.rechts, oben: ecke.oben, schirm: flaeche)
            return Auftritt(bild: b, fertig: f, weich: weich ? klein(f).flatMap(Rahmen.weichgezeichnet) : nil, dunkleSchrift: hell > 0.52)
        }.value
    }

    private static func klein(_ b: CGImage) -> CGImage? {
        let w = 640, h = max(1, 640 * b.height / max(1, b.width))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.draw(b, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage()
    }
}

/// Folge der Bilder: Verlauf, Vorrat für den nächsten Wechsel und der Takt.
@MainActor
final class Wandlauf {
    var zeigen: (Auftritt) -> Void = { _ in }
    var melden: (String?) -> Void = { _ in }
    private(set) var einstellungen: Einstellungen
    private(set) var pause = false
    private(set) var jetzt: Auftritt?
    private var verlauf: [Bild] = []
    private var stelle = -1
    private var vorrat: Auftritt?
    private var holt: Task<Void, Never>?
    private var takt: Task<Void, Never>?
    private var wechsel: Task<Void, Never>?
    private let flaeche: CGSize
    private static let hoechstens = 20

    init(_ e: Einstellungen, flaeche: CGSize) { einstellungen = e; self.flaeche = flaeche }

    func starten() {
        // Reste früherer Läufe; jeder Lauf lädt frisch.
        try? FileManager.default.removeItem(at: Modell.ablage)
        weiter()
    }

    func beenden() { holt?.cancel(); takt?.cancel(); wechsel?.cancel() }

    /// Unter einer geöffneten Übersicht steht der Takt still.
    var verdeckt = false { didSet { if verdeckt { takt?.cancel() } else if oldValue, jetzt != nil { taktStellen() } } }

    func pauseUmschalten() { pause.toggle(); if pause { takt?.cancel() } else { taktStellen() } }

    func weiter() {
        takt?.cancel()
        guard wechsel == nil else { return }
        wechsel = Task {
            defer { wechsel = nil }
            while stelle + 1 < verlauf.count {
                stelle += 1
                if let a = await bauen(verlauf[stelle]) { auftreten(a); return }
            }
            if vorrat == nil { nachladen() }
            await holt?.value
            guard !Task.isCancelled else { return }
            guard let a = vorrat else {
                // Später noch einmal, vielleicht war nur kurz das Netz weg.
                taktStellen(nach: 30)
                return
            }
            vorrat = nil
            verlauf.append(a.bild)
            while verlauf.count > Self.hoechstens { entfernen(verlauf.removeFirst()) }
            stelle = verlauf.count - 1
            Modell.eins.merken(a.bild)
            auftreten(a)
        }
    }

    func zurueck() {
        guard stelle > 0, wechsel == nil else { return }
        takt?.cancel()
        wechsel = Task {
            defer { wechsel = nil }
            while stelle > 0 {
                stelle -= 1
                if let a = await bauen(verlauf[stelle]) { auftreten(a); return }
            }
            taktStellen()
        }
    }

    func uebernehmen(_ e: Einstellungen) { einstellungen = e }

    private func auftreten(_ a: Auftritt) {
        jetzt = a
        melden(nil)
        zeigen(a)
        taktStellen()
        if vorrat == nil { nachladen() }
    }

    private func bauen(_ b: Bild) async -> Auftritt? {
        await Auftritt.bauen(b, flaeche: flaeche, fugen: einstellungen.rasterFugen, ecke: einstellungen.beschriftung.ecke, weich: [.scharfstellen, .zufaellig].contains(einstellungen.uebergang))
    }

    private func taktStellen(nach s: Int? = nil) {
        takt?.cancel()
        guard !verdeckt, !pause || s != nil else { return }
        takt = Task {
            try? await Task.sleep(for: .seconds(s ?? Modell.eins.fern.sekunden))
            if !Task.isCancelled { weiter() }
        }
    }

    /// Hält immer ein fertiges Bild bereit, damit „weiter“ sofort wirkt.
    private func nachladen() {
        guard holt == nil else { return }
        let m = Modell.eins, e = einstellungen
        holt = Task {
            defer { holt = nil }
            do {
                let neue = try await m.quellen.neue(m.auswahl(e), anzahl: e.bilderJeSchirm)
                guard var b = neue.first else { return }
                if neue.count > 1 { b.teile = Array(neue.dropFirst()) }
                vorrat = await bauen(b)
            } catch { if !(error is CancellationError), jetzt == nil { melden(klartext(error)) } }
        }
    }

    private func entfernen(_ b: Bild) {
        let noch = Set(verlauf.flatMap(\.alle).map(\.datei))
        for d in b.alle.map(\.datei) where !noch.contains(d) { try? FileManager.default.removeItem(at: d) }
    }
}

final class WandbildController: VollbildController {
    private let lauf: Wandlauf
    private let aufZeit: Bool
    private var behalten = false
    private var huelle: CALayer?
    private var schild: UIHostingController<SchildFlaeche>?
    private let warte = UIActivityIndicatorView(style: .large)
    private let text = UILabel()
    private var nummer = 0
    private var ruhten = false
    private var herzen: [String: Bool] = [:]

    init(_ e: Einstellungen, aufZeit: Bool = false) {
        let s = UIScreen.main.nativeBounds.size
        // Mehr als 4K zeigt kein Fernseher.
        lauf = Wandlauf(e, flaeche: CGSize(width: min(s.width, 3840), height: min(s.height, 2160)))
        self.aufZeit = aufZeit
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder _: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        flaeche.accessibilityIdentifier = "wandbild"
        flaeche.accessibilityLabel = String(localized: "Wandbild")
        let s = UIHostingController(rootView: SchildFlaeche())
        s.view.backgroundColor = .clear
        s.view.frame = view.bounds
        s.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        s.view.isUserInteractionEnabled = false
        addChild(s); view.addSubview(s.view); s.didMove(toParent: self)
        schild = s
        text.font = .preferredFont(forTextStyle: .headline)
        text.textColor = .white
        text.textAlignment = .center
        text.numberOfLines = 0
        for v in [warte, text] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        NSLayoutConstraint.activate([
            warte.centerXAnchor.constraint(equalTo: view.centerXAnchor), warte.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            text.centerXAnchor.constraint(equalTo: view.centerXAnchor), text.centerYAnchor.constraint(equalTo: view.centerYAnchor), text.widthAnchor.constraint(lessThanOrEqualToConstant: 1100),
        ])
        warte.startAnimating()
        lauf.zeigen = { [weak self] in self?.auftreten($0) }
        lauf.melden = { [weak self] t in
            guard let self else { return }
            self.text.text = t
            if t != nil { self.warte.stopAnimating() }
        }
        lauf.starten()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        lauf.verdeckt = false
        ruhten = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = ruhten
        if isBeingDismissed { Waechter.eins.beenden = nil; lauf.beenden() } else { lauf.verdeckt = true }
    }

    func schliessen() { presentingViewController?.dismiss(animated: true) }

    private func auftreten(_ a: Auftritt) {
        warte.stopAnimating()
        nummer += 1
        let e = lauf.einstellungen, ruhig = UIAccessibility.isReduceMotionEnabled, alt = huelle
        let art = e.uebergang.gewaehlt(saat: "\(a.bild.id)\(nummer)", bewegungReduzieren: ruhig)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bild = CALayer(), h = CALayer()
        bild.frame = flaeche.bounds
        bild.contents = a.fertig
        bild.contentsGravity = .resizeAspectFill
        h.frame = flaeche.bounds
        h.masksToBounds = true
        h.addSublayer(bild)
        flaeche.layer.addSublayer(h)
        // Im Raster liefe sonst jede Fuge mit.
        if !ruhig, e.bewegung != .aus, a.bild.teile == nil {
            bild.add(Einblendung.fahrt(a.bild.datei.lastPathComponent, zoom: e.bewegung.zoom, flaeche: flaeche.bounds.size, schwenk: true, dauer: max(24, Double(Modell.eins.fern.sekunden) * 1.1), beginn: CACurrentMediaTime()), forKey: "fahrt")
        }
        CATransaction.commit()
        huelle = h
        Einblendung.zeigen(h, art, weich: a.weich) { alt?.removeFromSuperlayer() }
        schildZeigen(a)
        if infoOffen, let id = einzeln?.immichId { infoZeigen(id) }
        leisteErneuern()
    }

    private func schildZeigen(_ a: Auftritt) {
        let b = a.bild, w = lauf.einstellungen.beschriftung
        var angaben = w.auswahl(b.fuersSchild)
        // Am Jahrestag zählt „Vor 6 Jahren“ mehr als der Name des Albums.
        if w.an, w.album, lauf.einstellungen.motivwahl == .rueckblick, let m = b.motiv, b.alle.allSatisfy({ $0.motiv == m }) { angaben = Angaben(album: m, tag: angaben?.tag, ort: angaben?.ort) }
        schild?.rootView = SchildFlaeche(angaben: angaben, wahl: w, dunkel: a.dunkleSchrift, uhr: Modell.eins.fern.uhr, versatz: Wandern.versatz(nummer))
        flaeche.accessibilityValue = [angaben?.album, angaben?.tag, angaben?.ort].compactMap { $0 }.joined(separator: ", ")
    }

    private var einzeln: Bild? { lauf.jetzt?.bild.teile == nil ? lauf.jetzt?.bild : nil }

    /// Zweimal derselbe Text übereinander wäre unlesbar.
    override func leisteGeaendert(_ offen: Bool) { UIView.animate(withDuration: 0.25) { self.schild?.view.alpha = offen ? 0 : 1 } }

    // MARK: Fernbedienung

    override func druck(_ t: UIPress.PressType) {
        switch t {
        case .leftArrow: lauf.zurueck()
        case .rightArrow: lauf.weiter()
        case .playPause: lauf.pauseUmschalten(); zeichen(lauf.pause ? "pause.fill" : "play.fill")
        default: leisteZeigen()
        }
    }

    override var leistentitel: (String, String?) {
        guard let b = lauf.jetzt?.bild else { return (String(localized: "Wandbild"), nil) }
        let a = b.gemeinsameAngaben
        let zeile = [a?.tag, a?.ort].compactMap { $0 }.joined(separator: "  ·  ")
        return (a?.album ?? a?.ort ?? a?.tag ?? String(localized: "Wandbild"), zeile.isEmpty ? nil : zeile)
    }

    override func aktionen() -> [Aktion] {
        var l = [Aktion(id: "pause", symbol: lauf.pause ? "play.fill" : "pause.fill", titel: lauf.pause ? String(localized: "Weiter") : String(localized: "Anhalten")) { [weak self] in self?.lauf.pauseUmschalten(); self?.leisteErneuern() }]
        if let b = einzeln, let id = b.immichId {
            let an = herzen[id] ?? false
            l.append(Aktion(id: "herz", symbol: an ? "heart.fill" : "heart", titel: an ? String(localized: "Favorit") : String(localized: "Merken")) { [weak self] in self?.herz(id, !an) { self?.herzen[id] = !an } })
            l.append(Aktion(id: "infos", symbol: "info.circle", titel: String(localized: "Infos")) { [weak self] in self?.infoZeigen(id) })
            l.append(Aktion(id: "album", symbol: "rectangle.stack", titel: String(localized: "Album öffnen")) { [weak self] in self?.albumOeffnen(id) })
            l.append(Aktion(id: "aehnlich", symbol: "square.stack.3d.up", titel: String(localized: "Ähnliche")) { [weak self] in self?.uebersicht(.aehnlich(id), titel: String(localized: "Ähnliche Fotos"), wand: nil) })
        } else if let b = lauf.jetzt?.bild {
            l.append(Aktion(id: "einzeln", symbol: "square.grid.2x2", titel: String(localized: "Einzeln ansehen")) { [weak self] in
                self?.uebersicht(.einzelne(b.alle.map { Foto(id: $0.id) }), titel: String(localized: "Bilder im Raster"), wand: nil)
            })
        }
        if aufZeit, !behalten {
            l.append(Aktion(id: "behalten", symbol: "pin", titel: String(localized: "Immer zeigen")) { [weak self] in
                guard let self else { return }
                Modell.eins.fern.wand = self.lauf.einstellungen
                self.behalten = true
                self.leisteSchliessen()
            })
        }
        return l
    }

    override func leisteZeigen() {
        super.leisteZeigen()
        guard let id = einzeln?.immichId, herzen[id] == nil else { return }
        Task { [weak self] in
            guard let d = try? await Modell.eins.quellen.details(id) else { return }
            self?.herzen[id] = d.favorit
            self?.leisteErneuern()
        }
    }

    private func albumOeffnen(_ id: String) {
        Task { [weak self] in
            guard let self else { return }
            do {
                guard let a = try await Modell.eins.quellen.details(id).alben.first else { self.hinweis(String(localized: "Dieses Foto liegt in keinem Album.")); return }
                self.uebersicht(.album(a.id), titel: a.albumName, wand: .album(AlbumWahl(id: a.id, name: a.albumName)))
            } catch { self.hinweis(klartext(error)) }
        }
    }

    /// Kurze Rückmeldung in der Mitte.
    private func zeichen(_ name: String) {
        let v = UIImageView(image: UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 120, weight: .semibold)))
        v.tintColor = .white
        v.layer.shadowOpacity = 0.5; v.layer.shadowRadius = 20; v.layer.shadowOffset = .zero
        v.center = view.center
        view.addSubview(v)
        UIView.animate(withDuration: 0.5, delay: 0.5, animations: { v.alpha = 0 }, completion: { _ in v.removeFromSuperview() })
    }
}

/// Beschriftung und Uhr über dem Bild, mit Abstand zum Rand älterer Fernseher.
struct SchildFlaeche: View {
    var angaben: Angaben?
    var wahl = Beschriftung()
    var dunkel = false
    var uhr = false
    var versatz = CGSize.zero

    private struct Kennung: Equatable { let a: Angaben?; let w: Beschriftung; let d: Bool }

    var body: some View {
        GeometryReader { g in
            let e = g.size.height / 1000 * wahl.groesse, rand = wahl.styling.rand * e
            ZStack {
                if let angaben {
                    SchildAnsicht(angaben: angaben, wahl: wahl, dunkleSchrift: dunkel, e: e)
                        .frame(maxWidth: g.size.width * 0.75, maxHeight: .infinity)
                        .frame(maxWidth: .infinity, alignment: wahl.ecke.rechts ? .trailing : .leading)
                        .padding(.horizontal, max(0, 90 - rand)).padding(.vertical, max(0, 60 - rand))
                        .id("\(angaben)\(dunkel)")
                        .transition(.opacity)
                }
                if uhr {
                    TimelineView(.everyMinute) { t in
                        Text(t.date, format: .dateTime.hour().minute())
                            .font(.system(size: g.size.height * 0.07 * wahl.groesse, weight: .light, design: .rounded)).monospacedDigit()
                            .foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 14)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: wahl.ecke.uhr.rechts ? .topTrailing : .topLeading)
                            .padding(.horizontal, 90).padding(.vertical, 60)
                    }
                }
            }
            .offset(versatz)
            .animation(.easeInOut(duration: 1.2), value: Kennung(a: angaben, w: wahl, d: dunkel))
        }
        .ignoresSafeArea()
    }
}

import ImmichWallKern
import SwiftUI
import UIKit

/// Knopf in der eingeblendeten Leiste.
struct Aktion: Identifiable {
    let id: String
    let symbol: String
    let titel: String
    let tun: @MainActor () -> Void
}

/// Nimmt den Fokus, solange keine Leiste offen ist; sonst kämen die Tasten nirgends an.
final class Flaeche: UIView {
    var fokussierbar = true
    override var canBecomeFocused: Bool { fokussierbar }
}

/// Gemeinsames Verhalten von Wandbild und Betrachter: Tasten, Leiste und Infos.
class VollbildController: UIViewController {
    let flaeche = Flaeche()
    private(set) var leiste: UIHostingController<LeisteAnsicht>?
    private var info: UIHostingController<InfoAnsicht>?
    private var uhr: Timer?
    private var infoId: String?
    private let inhalt = Leisteninhalt()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        flaeche.frame = view.bounds
        flaeche.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        flaeche.clipsToBounds = true
        flaeche.isAccessibilityElement = true
        flaeche.accessibilityIdentifier = "vollbild"
        view.addSubview(flaeche)
        for t in [UIPress.PressType.select, .playPause, .menu, .leftArrow, .rightArrow, .upArrow, .downArrow] {
            let g = UITapGestureRecognizer(target: self, action: #selector(getippt))
            g.allowedPressTypes = [NSNumber(value: t.rawValue)]
            g.delegate = self
            view.addGestureRecognizer(g)
        }
        for r in [UISwipeGestureRecognizer.Direction.left, .right, .up, .down] {
            let g = UISwipeGestureRecognizer(target: self, action: #selector(gewischt))
            g.direction = r
            g.delegate = self
            view.addGestureRecognizer(g)
        }
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] { leiste.map { [$0] } ?? [flaeche] }

    // MARK: Für die Unterklassen

    func druck(_: UIPress.PressType) {}
    func aktionen() -> [Aktion] { [] }
    var leistentitel: (String, String?) { ("", nil) }
    /// Über die Vorgängerin: schließt sich darüber noch etwas, träfe ein eigenes dismiss nur das.
    func beenden() { presentingViewController?.dismiss(animated: true) }
    func leisteGeaendert(_: Bool) {}

    // MARK: Tasten

    @objc private func getippt(_ g: UITapGestureRecognizer) {
        guard let roh = g.allowedPressTypes.first?.intValue, let t = UIPress.PressType(rawValue: roh) else { return }
        if t == .menu {
            if info != nil { infoSchliessen() } else if leiste != nil { leisteSchliessen() } else { beenden() }
            return
        }
        guard leiste == nil else { return }
        // Infos bleiben beim Blättern stehen, die übrigen Tasten schließen sie.
        if info != nil, t != .leftArrow, t != .rightArrow { infoSchliessen(); return }
        druck(t)
    }

    @objc private func gewischt(_ g: UISwipeGestureRecognizer) {
        guard leiste == nil else { return }
        // Nach links wischen blättert weiter, wie auf dem Telefon.
        switch g.direction {
        case .left: druck(.rightArrow)
        case .right: druck(.leftArrow)
        case .up: druck(.upArrow)
        default: druck(.downArrow)
        }
    }

    // MARK: Leiste

    func leisteZeigen() {
        guard leiste == nil else { leisteErneuern(); return }
        infoSchliessen()
        leisteErneuern()
        let h = UIHostingController(rootView: LeisteAnsicht(inhalt: inhalt))
        h.view.backgroundColor = .clear
        h.view.frame = view.bounds
        h.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addChild(h); view.addSubview(h.view); h.didMove(toParent: self)
        leiste = h
        flaeche.fokussierbar = false
        h.view.layoutIfNeeded()
        h.view.alpha = 0
        UIView.animate(withDuration: 0.25) { h.view.alpha = 1 }
        leisteGeaendert(true)
        fokusAufLeiste(3)
        Waechter.eins.eingabe()
        uhr = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if Date().timeIntervalSince(Waechter.eins.letzteEingabe) > 12 { self?.leisteSchliessen() } }
        }
    }

    /// SwiftUI legt seine Knöpfe erst einen Durchlauf später an, bis dahin fände der Fokus nichts.
    private func fokusAufLeiste(_ mal: Int) {
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
        guard mal > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.leiste != nil, UIFocusSystem.focusSystem(for: self.view)?.focusedItem == nil || self.flaeche.isFocused else { return }
            self.fokusAufLeiste(mal - 1)
        }
    }

    func leisteErneuern() { (inhalt.titel, inhalt.zeile) = leistentitel; inhalt.aktionen = aktionen() }

    func leisteSchliessen() {
        uhr?.invalidate(); uhr = nil
        guard let h = leiste else { return }
        leiste = nil
        leisteGeaendert(false)
        flaeche.fokussierbar = true
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
        h.willMove(toParent: nil)
        UIView.animate(withDuration: 0.25, animations: { h.view.alpha = 0 }, completion: { _ in h.view.removeFromSuperview(); h.removeFromParent() })
    }

    // MARK: Infos

    var infoOffen: Bool { info != nil }

    func infoZeigen(_ id: String) {
        leisteSchliessen()
        infoId = id
        let h: UIHostingController<InfoAnsicht>
        if let info { h = info } else {
            h = UIHostingController(rootView: InfoAnsicht(details: nil, meldung: nil))
            h.view.backgroundColor = .clear
            h.view.frame = view.bounds
            h.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            h.view.isUserInteractionEnabled = false
            addChild(h); view.addSubview(h.view); h.didMove(toParent: self)
            info = h
        }
        Task { [weak self] in
            let a: InfoAnsicht
            do { a = InfoAnsicht(details: try await Modell.eins.quellen.details(id), meldung: nil) } catch { a = InfoAnsicht(details: nil, meldung: klartext(error)) }
            guard let self, self.infoId == id else { return }
            self.info?.rootView = a
        }
    }

    func infoSchliessen() {
        guard let h = info else { return }
        info = nil; infoId = nil
        h.willMove(toParent: nil); h.view.removeFromSuperview(); h.removeFromParent()
    }

    /// Öffnet eine Übersicht über dem Vollbild; die Menütaste führt hierher zurück.
    func uebersicht(_ b: Bestand, titel: String, wand: Wandwunsch?) {
        leisteSchliessen()
        let n = UINavigationController(rootViewController: FotosController(Fotoliste(b, Modell.eins.quellen), titel: titel, wand: wand))
        n.modalPresentationStyle = .fullScreen
        n.setNavigationBarHidden(true, animated: false)
        n.view.backgroundColor = .black
        present(n, animated: true)
    }

    func herz(_ id: String, _ an: Bool, fertig: @escaping @MainActor () -> Void) {
        Task { [weak self] in
            do { try await Modell.eins.quellen.favorit(id, an); fertig(); self?.leisteErneuern() } catch { self?.hinweis(klartext(error)) }
        }
    }

    func hinweis(_ text: String) {
        let a = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: String(localized: "OK"), style: .default))
        (presentedViewController ?? self).present(a, animated: true)
    }
}

extension VollbildController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool { press.type == .menu || leiste == nil }
    func gestureRecognizer(_: UIGestureRecognizer, shouldReceive _: UITouch) -> Bool { leiste == nil }
}

@MainActor
@Observable
final class Leisteninhalt {
    var titel = ""
    var zeile: String?
    var aktionen: [Aktion] = []
}

struct LeisteAnsicht: View {
    let inhalt: Leisteninhalt
    private var titel: String { inhalt.titel }
    private var zeile: String? { inhalt.zeile }
    private var aktionen: [Aktion] { inhalt.aktionen }
    @FocusState private var fokus: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 6) {
                Text(titel).font(.title2.weight(.semibold)).lineLimit(1)
                if let zeile { Text(zeile).font(.headline).foregroundStyle(.secondary).lineLimit(1) }
            }
            HStack(spacing: 24) {
                ForEach(aktionen) { a in
                    Button(action: a.tun) { Label(a.titel, systemImage: a.symbol).font(.callout.weight(.medium)) }
                        .focused($fokus, equals: a.id)
                        .accessibilityIdentifier("leiste.\(a.id)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 90).padding(.bottom, 70).padding(.top, 220)
        .background(LinearGradient(colors: [.clear, .black.opacity(0.55), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom))
        .frame(maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea()
        .defaultFocus($fokus, aktionen.first?.id)
    }
}

struct InfoAnsicht: View {
    let details: Fotodetails?
    let meldung: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            if let d = details {
                if let t = Quellen.tag(d.zeit) { zeile("calendar", t, d.zeit.flatMap(Self.uhrzeit)) }
                if let o = d.ort { zeile("mappin.and.ellipse", o) }
                if !d.personen.isEmpty { zeile("person.2", d.personen.formatted(.list(type: .and).locale(Locale(identifier: Sprache.kuerzel)))) }
                if !d.alben.isEmpty { zeile("rectangle.stack", d.alben.prefix(4).map(\.albumName).joined(separator: "\n")) }
                if let b = d.beschreibung { zeile("text.alignleft", b) }
                if d.kamera != nil || d.aufnahme != nil { zeile("camera", d.kamera ?? "", d.aufnahme) }
                if d.datei != nil || d.masse != nil { zeile("photo", d.datei ?? "", d.masse) }
            } else if let meldung { zeile("exclamationmark.triangle", meldung) } else { ProgressView() }
        }
        .padding(44)
        .frame(width: 660, alignment: .leading)
        .background(Color(white: 0.13).opacity(0.94), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .padding(.trailing, 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .accessibilityIdentifier("infos")
    }

    /// „14:32“ aus der Aufnahmezeit in Ortszeit.
    static func uhrzeit(_ iso: String) -> String? { iso.count >= 16 ? String(iso.dropFirst(11).prefix(5)) : nil }

    private func zeile(_ symbol: String, _ text: String, _ zweite: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 22) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 44)
            VStack(alignment: .leading, spacing: 4) {
                if !text.isEmpty { Text(text).font(.callout).lineLimit(5) }
                if let zweite { Text(zweite).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

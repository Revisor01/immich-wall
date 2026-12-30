import SwiftUI
import ImmichWallKern

extension Color {
    init(hex: String) {
        let (r, g, b) = Styling.rgb(hex) ?? (1, 1, 1)
        self.init(.sRGB, red: r, green: g, blue: b)
    }

    var hex: String {
        let f = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return String(format: "#%02X%02X%02X", Int((f.redComponent * 255).rounded()), Int((f.greenComponent * 255).rounded()), Int((f.blueComponent * 255).rounded()))
    }
}

/// Die Beschriftung; `e` ist ein Tausendstel der Bildschirmhöhe, mal gewählte Größe.
struct SchildAnsicht: View {
    let angaben: Angaben
    let wahl: Beschriftung
    let dunkleSchrift: Bool
    let e: CGFloat

    private var s: Styling { wahl.styling }
    private var kante: HorizontalAlignment { wahl.ecke.rechts ? .trailing : .leading }
    private var farbe: Color {
        if !s.farbeAutomatisch { return Color(hex: s.farbe) }
        // Auf einem Kasten zählt dessen Helligkeit, nicht die des Fotos.
        return dunkel ? Color(red: 0.09, green: 0.10, blue: 0.16) : Color(red: 1, green: 0.985, blue: 0.95)
    }

    private var dunkel: Bool {
        guard s.kasten, s.kastenDeckkraft > 0.4, let (r, g, b) = Styling.rgb(s.kastenFarbe) else { return dunkleSchrift }
        return 0.3 * r + 0.59 * g + 0.11 * b > 0.55
    }

    var body: some View {
        let z = s.zeilen(angaben)
        let schein: Color = (s.farbeAutomatisch ? dunkel : hell(s.farbe) < 0.5) ? .white : .black
        let staerke = s.schatten * (schein == .white ? 1.5 : 1)
        HStack(alignment: .lastTextBaseline, spacing: 16 * e) {
            if !wahl.ecke.rechts { zahl(z.zahl) }
            VStack(alignment: kante, spacing: s.abstand * e) {
                if let o = z.oben { text(o) }
                gesperrt(s.titelVersalien ? z.titel.uppercased() : z.titel, s.titelSchrift, s.titelGroesse, s.titelSperrung).lineLimit(2).minimumScaleFactor(0.5)
                if let u = z.unten {
                    if s.linie { Rectangle().frame(width: 90 * e, height: max(1, 2 * e)) }
                    text(u)
                }
            }
            if wahl.ecke.rechts { zahl(z.zahl) }
        }
        .multilineTextAlignment(wahl.ecke.rechts ? .trailing : .leading)
        .foregroundStyle(farbe)
        .shadow(color: schein.opacity(min(1, staerke)), radius: 2 * e, y: schein == .black ? e : 0)
        .shadow(color: schein.opacity(min(1, staerke * 0.9)), radius: 26 * e)
        .padding(s.kasten ? 26 * e : 0)
        .background { if s.kasten { RoundedRectangle(cornerRadius: s.kastenRundung * e, style: .continuous).fill(Color(hex: s.kastenFarbe).opacity(s.kastenDeckkraft)) } }
        .rotationEffect(.degrees(s.drehung), anchor: UnitPoint(x: wahl.ecke.rechts ? 1 : 0, y: wahl.ecke.oben ? 0 : 1))
        .opacity(s.deckkraft)
        .padding(s.rand * e)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: kante, vertical: wahl.ecke.oben ? .top : .bottom))
        .accessibilityElement(children: .combine)
    }

    private func hell(_ hex: String) -> Double { Styling.rgb(hex).map { 0.3 * $0 + 0.59 * $1 + 0.11 * $2 } ?? 1 }

    private func text(_ t: String) -> some View {
        gesperrt(s.textVersalien ? t.uppercased() : t, s.textSchrift, s.textGroesse, s.textSperrung).lineLimit(1).minimumScaleFactor(0.5)
    }

    @ViewBuilder private func zahl(_ t: String?) -> some View {
        if let t { gesperrt(t, s.titelSchrift, s.tagGroesse, -0.037 * s.tagGroesse, luft: "").lineLimit(1).fixedSize().padding(.vertical, -0.23 * s.tagGroesse * e) }
    }

    /// Laufweite nicht hinter dem letzten Zeichen, sonst schneidet eine enge es an; der Haarraum lässt Kursiven Platz.
    private func gesperrt(_ t: String, _ schrift: String, _ groesse: Double, _ sperrung: Double, luft: String = "\u{200A}") -> Text {
        let f = Font.custom(schrift, fixedSize: groesse * e)
        return Text(t.dropLast()).font(f).tracking(sperrung * e) + Text(t.suffix(1) + luft).font(f)
    }
}

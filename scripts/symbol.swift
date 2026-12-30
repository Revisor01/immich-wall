// Macht aus Resources/symbol-*.svg die App-Symbole. Aufruf: swift scripts/symbol.swift
import AppKit

for art in ["dunkel"] {
    let svg = NSImage(contentsOfFile: "Resources/symbol-\(art).svg")!
    let satz = FileManager.default.temporaryDirectory.appendingPathComponent("ImmichWall.iconset")
    try? FileManager.default.removeItem(at: satz)
    try FileManager.default.createDirectory(at: satz, withIntermediateDirectories: true)
    for (punkte, faktor) in [16, 32, 128, 256, 512].flatMap({ [($0, 1), ($0, 2)] }) {
        let n = punkte * faktor
        let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
        svg.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
        try r.representation(using: .png, properties: [:])!.write(to: satz.appendingPathComponent("icon_\(punkte)x\(punkte)\(faktor == 2 ? "@2x" : "").png"))
    }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    p.arguments = ["-c", "icns", satz.path, "-o", "Resources/symbol-\(art).icns"]
    try p.run(); p.waitUntilExit()
    try FileManager.default.removeItem(at: satz)
}

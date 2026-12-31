import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Misst Bilder auf dem Mac; nichts davon verlässt das Gerät.
public enum Pruefung {
    public static func bild(_ daten: Data, kante: Int = 1024) -> CGImage? {
        guard let q = CGImageSourceCreateWithData(daten as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(q, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: kante,
        ] as CFDictionary)
    }

    /// Breite und Höhe, wie das Bild angezeigt wird.
    public static func masse(_ url: URL) -> (Int, Int)? {
        guard let q = CGImageSourceCreateWithURL(url as CFURL, nil),
              let e = CGImageSourceCopyPropertiesAtIndex(q, 0, nil) as? [CFString: Any],
              let b = e[kCGImagePropertyPixelWidth] as? Int, let h = e[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let gedreht = (e[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        return gedreht ? (h, b) : (b, h)
    }

    public static func helligkeit(_ bild: CGImage) -> Double {
        let n = 32
        var punkte = [UInt8](repeating: 0, count: n * n)
        punkte.withUnsafeMutableBytes { p in
            let c = CGContext(data: p.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            c?.interpolationQuality = .medium
            c?.draw(bild, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        return Double(punkte.reduce(0) { $0 + Int($1) }) / Double(n * n * 255)
    }

    /// Helligkeit der Ecke, auf der die Beschriftung liegt; Bild füllt den Schirm und wird mittig beschnitten.
    public static func helligkeitEcke(_ bild: CGImage, rechts: Bool, oben: Bool = false, schirm: CGSize) -> Double {
        let b = Double(bild.width), h = Double(bild.height)
        let f = min(b / schirm.width, h / schirm.height)
        let sicht = CGRect(x: (b - schirm.width * f) / 2, y: (h - schirm.height * f) / 2, width: schirm.width * f, height: schirm.height * f)
        let ecke = CGRect(x: rechts ? sicht.maxX - sicht.width * 0.35 : sicht.minX, y: oben ? sicht.minY : sicht.maxY - sicht.height * 0.2, width: sicht.width * 0.35, height: sicht.height * 0.2)
        return bild.cropping(to: ecke).map(helligkeit) ?? 0
    }

    /// Findet auch Menschen von hinten, die eine Gesichtserkennung übersieht. Im Zweifel: ja.
    public static func zeigtMenschen(_ bild: CGImage) -> Bool {
        let koerper = VNDetectHumanRectanglesRequest()
        koerper.upperBodyOnly = false
        let oberkoerper = VNDetectHumanRectanglesRequest()
        let gesichter = VNDetectFaceRectanglesRequest()
        do { try VNImageRequestHandler(cgImage: bild).perform([koerper, oberkoerper, gesichter]) } catch { return true }
        if [koerper.results?.count, oberkoerper.results?.count, gesichter.results?.count].contains(where: { ($0 ?? 0) > 0 }) { return true }
        return personenanteil(bild) > 0.003
    }

    /// Anteil der Bildfläche, die zu Menschen gehört; findet auch angeschnittene Rücken und Köpfe.
    static func personenanteil(_ bild: CGImage) -> Double {
        let anfrage = VNGeneratePersonSegmentationRequest()
        anfrage.qualityLevel = .accurate
        anfrage.outputPixelFormat = kCVPixelFormatType_OneComponent8
        do { try VNImageRequestHandler(cgImage: bild).perform([anfrage]) } catch { return 1 }
        guard let puffer = anfrage.results?.first?.pixelBuffer else { return 1 }
        CVPixelBufferLockBaseAddress(puffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(puffer, .readOnly) }
        let b = CVPixelBufferGetWidth(puffer), h = CVPixelBufferGetHeight(puffer), zeile = CVPixelBufferGetBytesPerRow(puffer)
        guard let p = CVPixelBufferGetBaseAddress(puffer)?.assumingMemoryBound(to: UInt8.self) else { return 1 }
        var n = 0
        for y in 0..<h { for x in 0..<b where p[y * zeile + x] > 128 { n += 1 } }
        return Double(n) / Double(b * h)
    }

    /// Bildgüte von -1 bis 1; Belege, Bildschirmfotos und Ähnliches gelten als ungeeignet; nil, wenn der Mac nicht bewerten kann.
    public static func guete(_ bild: CGImage) -> Double? {
        let anfrage = VNCalculateImageAestheticsScoresRequest()
        try? VNImageRequestHandler(cgImage: bild).perform([anfrage])
        guard let e = anfrage.results?.first else { return nil }
        return e.isUtility ? -1 : Double(e.overallScore)
    }
}

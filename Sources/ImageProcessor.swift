// mSIGNS — Traitement d'images natif CoreGraphics / CoreImage / ImageIO (zéro dépendance externe,
// mémoire bornée par autoreleasepool, export PNG Retina 2× < 40 Ko et GIF animé < 50 Ko avec Image 1 complète).
import AppKit
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Vision

enum ImageProcessor {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false, .cacheIntermediates: false])

    private static let socialIconLock = NSLock()
    private static var socialIconCache: [String: String] = [:]

    /// Génère une icône sociale PNG Retina 2× (44×44 px affichée en 22×22 px) mise en cache.
    /// Contrairement aux <svg> / CSS background:#ffffff, un PNG n'est JAMAIS inversé en noir par Apple Mail Mode Sombre et s'affiche dans 100 % des clients mail (Apple Mail, Gmail, Outlook).
    static func socialIconPNGDataURI(network: SocialNetwork, bgHex: String, fgHex: String, shape: SocialIconShape, tintAlpha: CGFloat = 1.0) -> String {
        let key = "\(network.rawValue)|\(bgHex)|\(fgHex)|\(shape.rawValue)|\(Int((tintAlpha * 100).rounded()))"
        socialIconLock.lock()
        if let hit = socialIconCache[key] {
            socialIconLock.unlock()
            return hit
        }
        socialIconLock.unlock()

        let uri: String = autoreleasepool {
            let s = 44
            let rect = CGRect(x: 0, y: 0, width: s, height: s)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "" }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.clear(rect)

            let radius: CGFloat = {
                switch shape {
                case .circle: return CGFloat(s) * 0.5
                case .square: return 4
                case .rounded, .outline: return 11
                }
            }()
            let bgColor = cgColor(hex: bgHex)
            let fgColor = cgColor(hex: fgHex)

            if shape == .outline {
                let insetRect = rect.insetBy(dx: 1.5, dy: 1.5)
                ctx.addPath(CGPath(roundedRect: insetRect, cornerWidth: max(2, radius - 1), cornerHeight: max(2, radius - 1), transform: nil))
                ctx.setStrokeColor(bgColor)
                ctx.setLineWidth(2.6)
                ctx.strokePath()
            } else {
                ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
                ctx.setFillColor(bgColor.copy(alpha: tintAlpha) ?? bgColor)
                ctx.fillPath()
            }

            let iconColor = (shape == .outline) ? bgColor : fgColor
            drawSocialGlyph(network, in: ctx, size: CGFloat(s), color: iconColor)

            guard let cg = ctx.makeImage(), let png = encodePNG(cg) else { return "" }
            return "data:image/png;base64," + png.base64EncodedString()
        }

        socialIconLock.lock()
        socialIconCache[key] = uri
        socialIconLock.unlock()
        return uri
    }

    private static func drawSocialGlyph(_ net: SocialNetwork, in ctx: CGContext, size s: CGFloat, color: CGColor) {
        ctx.saveGState()
        ctx.setStrokeColor(color)
        ctx.setFillColor(color)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(2.6)

        let drawCenteredText: (String, CGFloat, NSFont.Weight, Bool) -> Void = { txt, pt, weight, italic in
            var font = NSFont.systemFont(ofSize: pt, weight: weight)
            if italic {
                let desc = font.fontDescriptor.withSymbolicTraits(.italic)
                font = NSFont(descriptor: desc, size: pt) ?? font
            }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor(cgColor: color) ?? NSColor.white
            ]
            let attr = NSAttributedString(string: txt, attributes: attrs)
            let sz = attr.size()
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            attr.draw(at: NSPoint(x: (s - sz.width) * 0.5, y: (s - sz.height) * 0.5 - 0.5))
            NSGraphicsContext.restoreGraphicsState()
        }

        switch net {
        case .linkedin:
            drawCenteredText("in", 22, .bold, false)
        case .vimeo:
            drawCenteredText("v", 25, .heavy, true)
        case .x:
            ctx.setLineWidth(3.2)
            ctx.move(to: CGPoint(x: 13, y: 13))
            ctx.addLine(to: CGPoint(x: 31, y: 31))
            ctx.move(to: CGPoint(x: 31, y: 13))
            ctx.addLine(to: CGPoint(x: 13, y: 31))
            ctx.strokePath()
        case .flickr:
            ctx.fillEllipse(in: CGRect(x: 10.5, y: 16.5, width: 10.5, height: 10.5))
            ctx.setFillColor(color.copy(alpha: 0.58) ?? color)
            ctx.fillEllipse(in: CGRect(x: 23.0, y: 16.5, width: 10.5, height: 10.5))
        case .instagram:
            let box = CGRect(x: 11.5, y: 11.5, width: 21, height: 21)
            ctx.addPath(CGPath(roundedRect: box, cornerWidth: 6, cornerHeight: 6, transform: nil))
            ctx.strokePath()
            ctx.strokeEllipse(in: CGRect(x: 17, y: 17, width: 10, height: 10))
            ctx.fillEllipse(in: CGRect(x: 26.8, y: 26.8, width: 2.6, height: 2.6))
        case .youtube:
            let box = CGRect(x: 9.5, y: 13.5, width: 25, height: 17)
            ctx.addPath(CGPath(roundedRect: box, cornerWidth: 5, cornerHeight: 5, transform: nil))
            ctx.strokePath()
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 19.5, y: 18))
            ctx.addLine(to: CGPoint(x: 27, y: 22))
            ctx.addLine(to: CGPoint(x: 19.5, y: 26))
            ctx.closePath()
            ctx.fillPath()
        case .github:
            // Symbole code </> propre et universellement lisible en 22 px
            ctx.setLineWidth(2.6)
            ctx.move(to: CGPoint(x: 17, y: 15))
            ctx.addLine(to: CGPoint(x: 11, y: 22))
            ctx.addLine(to: CGPoint(x: 17, y: 29))
            ctx.move(to: CGPoint(x: 27, y: 15))
            ctx.addLine(to: CGPoint(x: 33, y: 22))
            ctx.addLine(to: CGPoint(x: 27, y: 29))
            ctx.move(to: CGPoint(x: 23.5, y: 14))
            ctx.addLine(to: CGPoint(x: 20.5, y: 30))
            ctx.strokePath()
        case .whatsapp:
            ctx.setLineWidth(2.5)
            ctx.strokeEllipse(in: CGRect(x: 11.5, y: 12, width: 21, height: 21))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 14, y: 15))
            ctx.addLine(to: CGPoint(x: 11, y: 10.5))
            ctx.addLine(to: CGPoint(x: 17.5, y: 12.5))
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: 19.5, y: 20, width: 5, height: 5))
        case .portfolio:
            ctx.setLineWidth(2.3)
            ctx.strokeEllipse(in: CGRect(x: 11, y: 11, width: 22, height: 22))
            ctx.strokeEllipse(in: CGRect(x: 16.5, y: 11, width: 11, height: 22))
            ctx.move(to: CGPoint(x: 11, y: 22))
            ctx.addLine(to: CGPoint(x: 33, y: 22))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    /// PNG natif 540×16 px des rayures diagonales du Clap cinéma (hauteur verrouillée 16 px, jamais inversé ni bloqué par Apple Mail).
    static let clapStripesPNGDataURI: String = {
        let w = 540, h = 16
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "" }
        ctx.setFillColor(CGColor(srgbRed: 0.094, green: 0.098, blue: 0.114, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 1))
        for i in 0..<11 {
            let x = CGFloat(i * 56)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x + 22, y: 0))
            ctx.addLine(to: CGPoint(x: x + 36, y: CGFloat(h)))
            ctx.addLine(to: CGPoint(x: x + 14, y: CGFloat(h)))
            ctx.closePath()
            ctx.fillPath()
        }
        guard let img = ctx.makeImage(), let png = encodePNG(img) else { return "" }
        return "data:image/png;base64," + png.base64EncodedString()
    }()

    /// PNG natif 540×14 px des perforations 35 mm de la Pellicule (hauteur verrouillée 14 px, 100 % compatible Apple Mail).
    static let filmSprocketsPNGDataURI: String = {
        let w = 540, h = 14
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "" }
        ctx.setFillColor(CGColor(srgbRed: 0.067, green: 0.067, blue: 0.075, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(srgbRed: 0.91, green: 0.91, blue: 0.92, alpha: 1))
        for i in 0..<26 {
            let rect = CGRect(x: 8 + i * 20, y: 3, width: 10, height: 8)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
            ctx.fillPath()
        }
        guard let img = ctx.makeImage(), let png = encodePNG(img) else { return "" }
        return "data:image/png;base64," + png.base64EncodedString()
    }()

    /// PNG natif 176×68 px du code-barres blanc transparent pour le modèle Billet.
    static let ticketBarcodePNGDataURI: String = {
        let widths = [3, 1, 2, 1, 4, 2, 1, 3, 1, 2, 3, 1, 2, 1, 4, 1, 2, 3, 1, 2]
        let h = 68
        let totalUnits = widths.reduce(0) { $0 + $1 * 2 + 2 } + 4
        let w = max(120, totalUnits * 2)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "" }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.92))
        var x = 4
        for (idx, bw) in widths.enumerated() {
            if idx % 2 == 0 {
                ctx.fill(CGRect(x: x, y: 0, width: bw * 4, height: h))
            }
            x += (bw * 2 + 2) * 2
        }
        guard let img = ctx.makeImage(), let png = encodePNG(img) else { return "" }
        return "data:image/png;base64," + png.base64EncodedString()
    }()

    /// Convertit une image en data-URI ultra-légère pour aperçu WKWebView et export mail :
    /// JPEG 0.85 (max 260 px, ~14 Ko) si l'image est opaque, PNG si elle contient de la transparence (logo détouré).
    static func compactWebDataURI(from imageData: Data) -> String {
        guard let cg = makeCGImage(from: imageData) else {
            return "data:image/png;base64," + imageData.base64EncodedString()
        }
        return autoreleasepool {
            let maxSide: CGFloat = 260
            let w = CGFloat(cg.width), h = CGFloat(cg.height)
            let scale = min(1.0, maxSide / max(1, max(w, h)))
            let dstW = max(1, Int((w * scale).rounded()))
            let dstH = max(1, Int((h * scale).rounded()))
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: dstW, height: dstH, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return "data:image/png;base64," + imageData.base64EncodedString()
            }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: dstW, height: dstH))
            guard let scaledCG = ctx.makeImage() else {
                return "data:image/png;base64," + imageData.base64EncodedString()
            }
            let opaque = isImageOpaque(scaledCG)
            if opaque, let jpg = encodeJPEG(scaledCG, quality: 0.85) {
                return "data:image/jpeg;base64," + jpg.base64EncodedString()
            }
            if let png = encodePNG(scaledCG) {
                return "data:image/png;base64," + png.base64EncodedString()
            }
            return "data:image/png;base64," + imageData.base64EncodedString()
        }
    }

    private static func isImageOpaque(_ cg: CGImage) -> Bool {
        let info = cg.alphaInfo
        if info == .none || info == .noneSkipFirst || info == .noneSkipLast { return true }
        // Échantillonner les 4 coins + bords (zéro coût CPU) pour détecter un logo transparent
        let w = cg.width, h = cg.height
        guard w >= 4, h >= 4, let data = cg.dataProvider?.data, let ptr = CFDataGetBytePtr(data) else { return false }
        let bpp = cg.bitsPerPixel / 8
        let bpr = cg.bytesPerRow
        guard bpp == 4 else { return false }
        let samples = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w / 2, 0), (w / 2, h - 1)]
        for (sx, sy) in samples {
            let alpha = ptr[sy * bpr + sx * 4 + 3]
            if alpha < 250 { return false }
        }
        return true
    }

    private static func encodeJPEG(_ image: CGImage, quality: CGFloat) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(dest, image, opts as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func decodeCGImage(from data: Data) -> CGImage? {
        makeCGImage(from: data)
    }

    /// Charge une image locale en sécurité (limite de taille 16 Mo, redimensionnée à 300 px max pour garder la signature légère).
    static func importAndNormalizeImage(from url: URL) throws -> Data {
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        guard size > 0, size <= 16 * 1024 * 1024 else {
            throw NSError(domain: "mSIGNS.Image", code: 1, userInfo: [NSLocalizedDescriptionKey: L.t("toast.img.err")])
        }
        guard let nsImage = NSImage(contentsOf: url) else {
            throw NSError(domain: "mSIGNS.Image", code: 2, userInfo: [NSLocalizedDescriptionKey: L.t("toast.img.err")])
        }
        return try autoreleasepool {
            let maxSide: CGFloat = 300
            let srcSize = nsImage.size
            guard srcSize.width > 0, srcSize.height > 0 else {
                throw NSError(domain: "mSIGNS.Image", code: 3, userInfo: [NSLocalizedDescriptionKey: L.t("toast.img.err")])
            }
            let scale = min(1.0, maxSide / max(srcSize.width, srcSize.height))
            let dstW = max(1, Int((srcSize.width * scale).rounded()))
            let dstH = max(1, Int((srcSize.height * scale).rounded()))
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: dstW, height: dstH, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw NSError(domain: "mSIGNS.Image", code: 4, userInfo: nil)
            }
            ctx.interpolationQuality = .high
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            nsImage.draw(in: NSRect(x: 0, y: 0, width: dstW, height: dstH), from: .zero, operation: .copy, fraction: 1.0)
            NSGraphicsContext.restoreGraphicsState()
            guard let cg = ctx.makeImage(), let png = encodePNG(cg) else {
                throw NSError(domain: "mSIGNS.Image", code: 5, userInfo: nil)
            }
            return png
        }
    }

    /// Auto-centrage intelligent sur le visage et les yeux (framework Apple Vision 100 % local, hors ligne).
    /// Calcule les décalages X/Y en % pour centrer horizontalement le milieu des yeux et placer la ligne des yeux au tiers supérieur (42 %).
    static func detectFaceCenterOffset(imageData: Data) -> (offsetX: Double, offsetY: Double, suggestedZoom: Double)? {
        guard let cg = makeCGImage(from: imageData) else { return nil }
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        guard let faces = request.results, !faces.isEmpty else { return nil }
        // Sélectionner le visage principal (le plus grand)
        guard let face = faces.max(by: { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) }) else {
            return nil
        }

        let bbox = face.boundingBox // Coordonnées normalisées 0..1, origine en BAS à gauche
        var anchorX = Double(bbox.midX)
        var anchorYTop = 1.0 - Double(bbox.origin.y + bbox.height * 0.62)

        if let lm = face.landmarks,
           let leftEye = lm.leftEye, !leftEye.normalizedPoints.isEmpty,
           let rightEye = lm.rightEye, !rightEye.normalizedPoints.isEmpty {
            let lAvg = averagePoint(leftEye.normalizedPoints)
            let rAvg = averagePoint(rightEye.normalizedPoints)
            let midLocalX = (lAvg.x + rAvg.x) * 0.5
            let midLocalY = (lAvg.y + rAvg.y) * 0.5
            anchorX = Double(bbox.origin.x + midLocalX * bbox.width)
            let eyeYBottom = Double(bbox.origin.y + midLocalY * bbox.height)
            anchorYTop = 1.0 - eyeYBottom
        }

        // Cible portrait : milieu des yeux centré à X = 50 %, ligne des yeux au tiers supérieur Y = 42 %
        let rawOffX = (0.50 - anchorX) * 100.0
        let rawOffY = (0.42 - anchorYTop) * 100.0
        let offX = max(-45.0, min(45.0, (rawOffX * 2).rounded() / 2))
        let offY = max(-45.0, min(45.0, (rawOffY * 2).rounded() / 2))

        // Zoom doux uniquement si le visage est très petit dans l'image (< 35 % de la largeur) ; zéro zoom forcé autrement
        let faceW = Double(bbox.width)
        let zoom = faceW < 0.35 ? min(145.0, max(100.0, (0.44 / max(0.12, faceW)) * 100.0)).rounded() : 100.0

        return (offX, offY, zoom)
    }

    private static func averagePoint(_ pts: [CGPoint]) -> CGPoint {
        guard !pts.isEmpty else { return CGPoint(x: 0.5, y: 0.5) }
        var sx: CGFloat = 0, sy: CGFloat = 0
        for p in pts { sx += p.x; sy += p.y }
        return CGPoint(x: sx / CGFloat(pts.count), y: sy / CGFloat(pts.count))
    }

    /// Rendu Retina 2× d'une photo ou d'un logo avec forme, arrondi, zoom, contour et filtre cuits dans un CGImage (zéro ré-encodage PNG pour la vignette UI).
    static func bakeStyledVisualCGImage(
        cachedSourceCG: CGImage?,
        sourceImageData: Data?,
        visual: VisualConfig,
        accentHex: String,
        initials: String,
        isDarkMail: Bool
    ) -> CGImage? {
        autoreleasepool {
            let scale: CGFloat = 2.0
            let wPt = CGFloat(max(36, min(120, visual.size)))
            let hPt = visual.shape == .portrait ? (wPt * 1.24).rounded() : wPt
            let w = Int(wPt * scale)
            let h = Int(hPt * scale)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.interpolationQuality = .high
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))

            let fullRect = CGRect(x: 0, y: 0, width: w, height: h)
            let borderWidthPx: CGFloat = {
                switch visual.border {
                case .none: return 0
                case .thin: return 1.5 * scale
                case .thick: return 3.0 * scale
                case .doubleRing: return 2.0 * scale
                }
            }()
            let innerInset = visual.border == .doubleRing ? borderWidthPx + 3.0 * scale : borderWidthPx
            let clipRect = fullRect.insetBy(dx: innerInset, dy: innerInset)

            // Chemin de découpe (cercle, squircle, arrondi, carré, portrait, hexagone)
            let outerPath = makeShapePath(rect: fullRect.insetBy(dx: borderWidthPx / 2, dy: borderWidthPx / 2), shape: visual.shape, radiusPercent: visual.radiusPercent)
            let innerPath = makeShapePath(rect: clipRect, shape: visual.shape, radiusPercent: visual.radiusPercent)

            ctx.saveGState()
            ctx.addPath(innerPath)
            ctx.clip()

            let accentCG = cgColor(hex: accentHex)
            if visual.type == .mono {
                ctx.setFillColor(accentCG)
                ctx.fill(clipRect)
                drawCenteredInitials(initials, in: clipRect, ctx: ctx)
            } else if visual.type == .logo && cachedSourceCG == nil && sourceImageData == nil {
                ctx.setFillColor(logoBackdropCG(visual.logoBg, accentHex: accentHex, isDarkMail: isDarkMail))
                ctx.fill(clipRect)
                let strokeCol = visual.logoBg == .accent ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1) : accentCG
                drawDemoLogoMark(in: clipRect.insetBy(dx: clipRect.width * 0.16, dy: clipRect.height * 0.16), color: strokeCol, ctx: ctx)
            } else if let rawCG = cachedSourceCG ?? (sourceImageData.flatMap { makeCGImage(from: $0) }) ?? (visual.type == .photo ? demoPortraitCG : nil) {
                let isLogo = visual.type == .logo
                if isLogo {
                    ctx.setFillColor(logoBackdropCG(visual.logoBg, accentHex: accentHex, isDarkMail: isDarkMail))
                    ctx.fill(clipRect)
                }
                let processed = applyFilter(rawCG, filter: visual.filter) ?? rawCG
                // Le zoom est exclusivement contrôlé par visual.zoomPercent (zéro redimensionnement lors du déplacement X/Y)
                let zoom = CGFloat(max(100, min(180, visual.zoomPercent))) / 100.0
                let targetRect = isLogo ? clipRect.insetBy(dx: clipRect.width * 0.1, dy: clipRect.height * 0.1) : clipRect
                var drawRect = aspectRect(imageWidth: CGFloat(processed.width), imageHeight: CGFloat(processed.height), in: targetRect, fill: !isLogo, zoom: zoom)
                drawRect.origin.x += CGFloat(visual.offsetX / 100.0) * targetRect.width
                drawRect.origin.y -= CGFloat(visual.offsetY / 100.0) * targetRect.height
                ctx.draw(processed, in: drawRect)
            } else {
                ctx.setFillColor(accentCG)
                ctx.fill(clipRect)
                drawCenteredInitials(initials, in: clipRect, ctx: ctx)
            }
            ctx.restoreGState()

            if borderWidthPx > 0 {
                let strokeColor = borderCGColor(visual.borderColor, accentHex: accentHex, isDarkMail: isDarkMail)
                ctx.saveGState()
                ctx.addPath(outerPath)
                ctx.setStrokeColor(strokeColor)
                ctx.setLineWidth(borderWidthPx)
                ctx.strokePath()
                ctx.restoreGState()
            }

            return ctx.makeImage()
        }
    }

    /// Rendu Retina 2× en Data PNG (export dossier).
    static func bakeStyledVisualPNG(
        sourceImageData: Data?,
        visual: VisualConfig,
        accentHex: String,
        initials: String,
        isDarkMail: Bool
    ) -> Data? {
        guard let cg = bakeStyledVisualCGImage(
            cachedSourceCG: nil,
            sourceImageData: sourceImageData,
            visual: visual,
            accentHex: accentHex,
            initials: initials,
            isDarkMail: isDarkMail
        ) else { return nil }
        return encodePNG(cg)
    }

    /// Génère un véritable GIF animé calligraphique < 50 Ko dont l'IMAGE 1 est complète et statique (règle Outlook Desktop !).
    static func generateCalligraphyGIF(
        accentHex: String,
        brushStyle: CalligraphyStyle,
        duration: Double,
        loopInfinite: Bool
    ) -> Data? {
        autoreleasepool {
            let width = 320
            let height = 74
            let frameCount = 16
            let accent = cgColor(hex: accentHex)
            let strokeW: CGFloat = brushStyle == .pinceau ? 5.6 : 3.2

            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frameCount, nil) else { return nil }
            let gifProps: [String: Any] = [
                kCGImagePropertyGIFDictionary as String: [
                    kCGImagePropertyGIFLoopCount as String: loopInfinite ? 0 : 1
                ]
            ]
            CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

            let stepDelay = max(0.05, min(0.22, duration / Double(frameCount)))
            let points = sampleCalligraphyCurve(width: CGFloat(width), height: CGFloat(height))

            for idx in 0..<frameCount {
                autoreleasepool {
                    // Frame 0 = signature COMPLÈTE (fallback Outlook Desktop), puis tracé progressif de 1 à frameCount-1
                    let progress: CGFloat = (idx == 0 || idx >= frameCount - 3)
                        ? 1.0
                        : CGFloat(idx) / CGFloat(frameCount - 3)
                    let delay: Double = (idx == 0) ? 0.55 : (idx == frameCount - 1 ? 0.7 : stepDelay)
                    guard let frameCG = renderCalligraphyFrame(
                        width: width, height: height, points: points,
                        progress: progress, strokeColor: accent, strokeWidth: strokeW
                    ) else { return }
                    let fProps: [String: Any] = [
                        kCGImagePropertyGIFDictionary as String: [
                            kCGImagePropertyGIFDelayTime as String: delay,
                            kCGImagePropertyGIFUnclampedDelayTime as String: delay
                        ]
                    ]
                    CGImageDestinationAddImage(dest, frameCG, fProps as CFDictionary)
                }
            }
            guard CGImageDestinationFinalize(dest) else { return nil }
            return data as Data
        }
    }

    // MARK: - Helpers CoreGraphics

    private static func sampleCalligraphyCurve(width: CGFloat, height: CGFloat) -> [CGPoint] {
        let ctrl: [(CGPoint, CGPoint, CGPoint, CGPoint)] = [
            (CGPoint(x: 14, y: 20), CGPoint(x: 44, y: 66), CGPoint(x: 70, y: 12), CGPoint(x: 102, y: 48)),
            (CGPoint(x: 102, y: 48), CGPoint(x: 124, y: 68), CGPoint(x: 140, y: 16), CGPoint(x: 170, y: 38)),
            (CGPoint(x: 170, y: 38), CGPoint(x: 198, y: 58), CGPoint(x: 222, y: 18), CGPoint(x: 262, y: 46)),
            (CGPoint(x: 262, y: 46), CGPoint(x: 280, y: 58), CGPoint(x: 294, y: 36), CGPoint(x: 308, y: 54))
        ]
        var pts: [CGPoint] = []
        let steps = 28
        for (p0, p1, p2, p3) in ctrl {
            for s in 0...steps {
                let t = CGFloat(s) / CGFloat(steps)
                let mt = 1 - t
                let x = mt*mt*mt*p0.x + 3*mt*mt*t*p1.x + 3*mt*t*t*p2.x + t*t*t*p3.x
                let y = mt*mt*mt*p0.y + 3*mt*mt*t*p1.y + 3*mt*t*t*p2.y + t*t*t*p3.y
                pts.append(CGPoint(x: x * (width / 320), y: y * (height / 74)))
            }
        }
        return pts
    }

    private static func renderCalligraphyFrame(width: Int, height: Int, points: [CGPoint], progress: CGFloat, strokeColor: CGColor, strokeWidth: CGFloat) -> CGImage? {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let count = max(2, Int(CGFloat(points.count) * progress))
        ctx.beginPath()
        ctx.move(to: points[0])
        for idx in 1..<count { ctx.addLine(to: points[idx]) }
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(strokeWidth)
        ctx.strokePath()

        // Trait d'assise léger à la fin
        if progress > 0.72 {
            let baseProg = min(1.0, (progress - 0.72) / 0.28)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 30, y: 11))
            ctx.addLine(to: CGPoint(x: 30 + 260 * baseProg, y: 14))
            ctx.setStrokeColor(strokeColor.copy(alpha: 0.5) ?? strokeColor)
            ctx.setLineWidth(1.8)
            ctx.strokePath()
        }
        return ctx.makeImage()
    }

    private static func makeShapePath(rect: CGRect, shape: VisualShape, radiusPercent: Double) -> CGPath {
        switch shape {
        case .circle:
            return CGPath(ellipseIn: rect, transform: nil)
        case .squircle:
            let r = min(rect.width, rect.height) * 0.28
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        case .rounded, .portrait:
            let r = min(rect.width, rect.height) * CGFloat(max(0, min(50, radiusPercent))) / 100.0
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        case .square:
            return CGPath(roundedRect: rect, cornerWidth: 4, cornerHeight: 4, transform: nil)
        case .hex:
            let p = CGMutablePath()
            let w = rect.width, h = rect.height, x = rect.minX, y = rect.minY
            p.move(to: CGPoint(x: x + w * 0.5, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.95, y: y + h * 0.75))
            p.addLine(to: CGPoint(x: x + w * 0.95, y: y + h * 0.25))
            p.addLine(to: CGPoint(x: x + w * 0.5, y: y))
            p.addLine(to: CGPoint(x: x + w * 0.05, y: y + h * 0.25))
            p.addLine(to: CGPoint(x: x + w * 0.05, y: y + h * 0.75))
            p.closeSubpath()
            return p
        }
    }

    private static func makeCGImage(from data: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    private static func applyFilter(_ image: CGImage, filter: VisualFilter) -> CGImage? {
        guard filter != .none else { return image }
        let ci = CIImage(cgImage: image)
        let out: CIImage?
        switch filter {
        case .none:
            return image
        case .bw:
            out = ci.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.0, kCIInputContrastKey: 1.08])
        case .warm:
            out = ci.applyingFilter("CISepiaTone", parameters: [kCIInputIntensityKey: 0.30])
        case .crisp:
            out = ci.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.18, kCIInputSaturationKey: 1.10])
        }
        guard let rendered = out else { return image }
        return ciContext.createCGImage(rendered, from: rendered.extent)
    }

    private static func aspectRect(imageWidth: CGFloat, imageHeight: CGFloat, in target: CGRect, fill: Bool, zoom: CGFloat) -> CGRect {
        let sx = target.width / max(1, imageWidth)
        let sy = target.height / max(1, imageHeight)
        let s = (fill ? max(sx, sy) : min(sx, sy)) * zoom
        let w = imageWidth * s
        let h = imageHeight * s
        return CGRect(x: target.midX - w / 2, y: target.midY - h / 2, width: w, height: h)
    }

    private static func drawCenteredInitials(_ text: String, in rect: CGRect, ctx: CGContext) {
        let fontSize = rect.width * 0.38
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let sz = str.size()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        str.draw(at: NSPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2))
        NSGraphicsContext.restoreGraphicsState()
    }

    private static let demoPortraitCG: CGImage? = {
        let w = 200, h = 240
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Coordonnées CoreGraphics (origine en bas à gauche) : fond studio sombre
        let bgColors = [cgColor(hex: "#171a21"), cgColor(hex: "#2b303a")] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 200, y: 0), end: CGPoint(x: 0, y: 240), options: [])
        }
        // Épaules / veste
        ctx.setFillColor(cgColor(hex: "#282d38"))
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 24, y: 0))
        ctx.addCurve(to: CGPoint(x: 100, y: 74), control1: CGPoint(x: 30, y: 58), control2: CGPoint(x: 60, y: 74))
        ctx.addCurve(to: CGPoint(x: 176, y: 0), control1: CGPoint(x: 140, y: 74), control2: CGPoint(x: 170, y: 58))
        ctx.closePath()
        ctx.fillPath()
        // Col clair
        ctx.setFillColor(cgColor(hex: "#f2efe9"))
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 84, y: 76))
        ctx.addLine(to: CGPoint(x: 100, y: 42))
        ctx.addLine(to: CGPoint(x: 116, y: 76))
        ctx.closePath()
        ctx.fillPath()
        // Cou
        ctx.setFillColor(cgColor(hex: "#c99a7b"))
        ctx.fill(CGRect(x: 84, y: 64, width: 32, height: 30))
        // Visage
        ctx.setFillColor(cgColor(hex: "#e4be9f"))
        ctx.fillEllipse(in: CGRect(x: 66, y: 90, width: 68, height: 84))
        // Cheveux
        ctx.setFillColor(cgColor(hex: "#23252c"))
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 64, y: 138))
        ctx.addCurve(to: CGPoint(x: 102, y: 186), control1: CGPoint(x: 63, y: 172), control2: CGPoint(x: 82, y: 186))
        ctx.addCurve(to: CGPoint(x: 136, y: 138), control1: CGPoint(x: 124, y: 186), control2: CGPoint(x: 138, y: 171))
        ctx.addCurve(to: CGPoint(x: 100, y: 163), control1: CGPoint(x: 131, y: 154), control2: CGPoint(x: 121, y: 163))
        ctx.addCurve(to: CGPoint(x: 64, y: 138), control1: CGPoint(x: 81, y: 163), control2: CGPoint(x: 71, y: 154))
        ctx.closePath()
        ctx.fillPath()
        // Yeux & lunettes fines
        ctx.setFillColor(cgColor(hex: "#23252c"))
        ctx.fillEllipse(in: CGRect(x: 83, y: 125, width: 6, height: 6))
        ctx.fillEllipse(in: CGRect(x: 111, y: 125, width: 6, height: 6))
        ctx.setStrokeColor(cgColor(hex: "#18191d"))
        ctx.setLineWidth(2.2)
        ctx.addPath(CGPath(roundedRect: CGRect(x: 75, y: 121, width: 21, height: 13), cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.addPath(CGPath(roundedRect: CGRect(x: 104, y: 121, width: 21, height: 13), cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.move(to: CGPoint(x: 96, y: 128))
        ctx.addLine(to: CGPoint(x: 104, y: 128))
        ctx.strokePath()
        // Sourire discret
        ctx.setStrokeColor(cgColor(hex: "#8a5a44"))
        ctx.setLineWidth(2.2)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 90, y: 108))
        ctx.addQuadCurve(to: CGPoint(x: 110, y: 108), control: CGPoint(x: 100, y: 101))
        ctx.strokePath()
        return ctx.makeImage()
    }()

    private static func drawDemoLogoMark(in rect: CGRect, color: CGColor, ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(color)
        ctx.setLineWidth(max(2.5, rect.width * 0.085))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let frame = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.18, cornerHeight: rect.height * 0.18, transform: nil)
        ctx.addPath(frame)
        ctx.strokePath()
        let inner = rect.insetBy(dx: rect.width * 0.22, dy: rect.height * 0.24)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: inner.minX, y: inner.minY))
        ctx.addLine(to: CGPoint(x: inner.minX, y: inner.maxY))
        ctx.addLine(to: CGPoint(x: inner.midX, y: inner.minY + inner.height * 0.36))
        ctx.addLine(to: CGPoint(x: inner.maxX, y: inner.maxY))
        ctx.addLine(to: CGPoint(x: inner.maxX, y: inner.minY))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func encodePNG(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private static func cgColor(hex: String) -> CGColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var val: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&val)
        return CGColor(
            srgbRed: CGFloat((val >> 16) & 0xff) / 255.0,
            green: CGFloat((val >> 8) & 0xff) / 255.0,
            blue: CGFloat(val & 0xff) / 255.0,
            alpha: 1.0
        )
    }

    private static func borderCGColor(_ mode: VisualBorderColor, accentHex: String, isDarkMail: Bool) -> CGColor {
        switch mode {
        case .accent: return cgColor(hex: accentHex)
        case .neutral: return cgColor(hex: "#9ca3af")
        case .gold: return cgColor(hex: "#b08a4f")
        case .contrast: return cgColor(hex: isDarkMail ? "#f3f4f6" : "#18181b")
        }
    }

    private static func logoBackdropCG(_ mode: LogoBackground, accentHex: String, isDarkMail: Bool) -> CGColor {
        switch mode {
        case .auto: return cgColor(hex: isDarkMail ? "#22242c" : "#f7f5f0")
        case .light: return cgColor(hex: "#ffffff")
        case .dark: return cgColor(hex: "#16171b")
        case .accent: return cgColor(hex: accentHex)
        }
    }
}

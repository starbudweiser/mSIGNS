// mSIGNS — Moteur natif Calligraphie (6 polices OFL via CoreText), SVG vectoriel, Photologo HD,
// GIF animé < 50 Ko (Image 1 Outlook) et Générateur IA Gemini (clé dans le Trousseau macOS + détourage alpha local).
import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Security
import UniformTypeIdentifiers

// MARK: - Stockage chiffré Trousseau macOS (zéro secret sur disque)

enum KeychainHelper {
    private static let service = "fr.stephan.msigns.ai"
    private static let account = "gemini_api_key"

    static func saveAPIKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        deleteAPIKey()
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func loadAPIKey() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &ref)
        guard status == errSecSuccess, let data = ref as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func deleteAPIKey() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

// MARK: - Moteur Calligraphique, Photologo & IA

enum CalligraphyEngine {
    private static var fontsRegistered = false
    private static var loadedDescriptors: [CalligraphyFontChoice: CTFontDescriptor] = [:]

    /// Enregistre les 6 polices OFL embarquées dans Contents/Resources/Fonts (ou ./Resources/Fonts en CLI/test).
    static func registerBundledFontsIfNeeded() {
        guard !fontsRegistered else { return }
        fontsRegistered = true

        var searchDirs: [URL] = []
        if let res = Bundle.main.resourceURL {
            searchDirs.append(res.appendingPathComponent("Fonts", isDirectory: true))
        }
        let cwdFonts = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/Fonts", isDirectory: true)
        searchDirs.append(cwdFonts)

        for choice in CalligraphyFontChoice.allCases {
            for dir in searchDirs {
                let url = dir.appendingPathComponent(choice.fileName)
                if FileManager.default.fileExists(atPath: url.path) {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                    if let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
                       let first = descs.first {
                        loadedDescriptors[choice] = first
                    }
                    break
                }
            }
        }
    }

    static func makeCTFont(_ choice: CalligraphyFontChoice, size: CGFloat) -> CTFont {
        registerBundledFontsIfNeeded()
        let scaled = max(14, size * choice.sizeMultiplier)
        if let desc = loadedDescriptors[choice] {
            return CTFontCreateWithFontDescriptor(desc, scaled, nil)
        }
        if let ns = NSFont(name: choice.postScriptName, size: scaled) {
            return ns as CTFont
        }
        return CTFontCreateWithName("SnellRoundhand" as CFString, scaled, nil)
    }

    static func makeNSFont(_ choice: CalligraphyFontChoice, size: CGFloat) -> NSFont {
        makeCTFont(choice, size: size) as NSFont
    }

    // MARK: - Rendu PNG transparent (Retina 2× pour mail ou 2400 px HD pour Photologo)

    static func renderCalligraphyPNG(
        text: String,
        font choice: CalligraphyFontChoice,
        flourish: CalligraphyFlourish,
        sizePx: Double,
        angleDeg: Double,
        inkHex: String,
        scale: CGFloat = 2.0,
        progress: CGFloat = 1.0
    ) -> Data? {
        autoreleasepool {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let display = trimmed.isEmpty ? "mSIGNS" : trimmed
            let ctFont = makeCTFont(choice, size: CGFloat(sizePx))
            let inkColor = cgColor(hex: inkHex)

            let attrs: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): inkColor
            ]
            let attrStr = NSAttributedString(string: display, attributes: attrs)
            let line = CTLineCreateWithAttributedString(attrStr)

            var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
            let typoW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
            let flourishExtraH: CGFloat = flourish == .none ? 4 : 18
            let padX: CGFloat = max(18, CGFloat(sizePx) * 0.45)
            let padY: CGFloat = max(12, CGFloat(sizePx) * 0.28)
            let wPt = max(120, typoW + padX * 2)
            let hPt = max(44, ascent + descent + flourishExtraH + padY * 2)

            let wPx = max(2, Int((wPt * scale).rounded()))
            let hPx = max(2, Int((hPt * scale).rounded()))
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: wPx, height: hPx, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }

            ctx.scaleBy(x: scale, y: scale)
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.setAllowsFontSmoothing(true)
            ctx.clear(CGRect(x: 0, y: 0, width: wPt, height: hPt))

            ctx.saveGState()
            let rad = CGFloat(-angleDeg) * .pi / 180.0
            ctx.translateBy(x: wPt * 0.5, y: hPt * 0.5)
            ctx.rotate(by: rad)
            ctx.translateBy(x: -wPt * 0.5, y: -hPt * 0.5)

            // Révélation progressive gauche → droite (0..78 % pour le nom, 70..100 % pour le paraphe)
            let textProg = min(1.0, max(0.0, progress / 0.78))
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: 0, width: padX + typoW * textProg + 6, height: hPt))
            ctx.textMatrix = .identity
            let baselineY = padY + flourishExtraH + descent
            ctx.textPosition = CGPoint(x: padX, y: baselineY)
            CTLineDraw(line, ctx)
            ctx.restoreGState()

            if flourish != .none {
                let fp = min(1.0, max(0.0, (progress - 0.70) / 0.30))
                if fp > 0.01 {
                    drawFlourish(flourish, in: ctx, x0: padX + 4, x1: padX + typoW + 8, y: padY + 9, color: inkColor, progress: fp)
                }
            }
            ctx.restoreGState()

            guard let cg = ctx.makeImage() else { return nil }
            return encodePNG(cg)
        }
    }

    // MARK: - Export SVG vectoriel pur (polygones de glyphes via CTFontCreatePathForGlyph — zéro police requise !)

    static func renderCalligraphySVG(
        text: String,
        font choice: CalligraphyFontChoice,
        flourish: CalligraphyFlourish,
        sizePx: Double,
        angleDeg: Double,
        inkHex: String,
        subtitle: String? = nil,
        ornament: PhotologoOrnament = .none
    ) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let display = trimmed.isEmpty ? "mSIGNS" : trimmed
        let ctFont = makeCTFont(choice, size: CGFloat(sizePx))
        let attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): ctFont]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: display, attributes: attrs))

        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let typoW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let padX: CGFloat = 24
        let topPad: CGFloat = ornament == .aperture ? 36 : 16
        let flourishH: CGFloat = flourish == .none ? 8 : 20
        let subH: CGFloat = (subtitle?.trimmingCharacters(in: .whitespaces).isEmpty == false) ? 24 : 0
        let w = max(180, typoW + padX * 2)
        let h = max(60, topPad + ascent + descent + flourishH + subH + 14)
        let baselineSVG = topPad + ascent

        let combined = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as NSArray
        for case let run as CTRun in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            let runDict = CTRunGetAttributes(run) as NSDictionary
            let runFont = (runDict[kCTFontAttributeName as String] as! CTFont?) ?? ctFont
            for i in 0..<count {
                if let gp = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                    // Inversion Y CoreGraphics → SVG
                    var t = CGAffineTransform(translationX: padX + positions[i].x, y: baselineSVG - positions[i].y)
                    t = t.scaledBy(x: 1, y: -1)
                    combined.addPath(gp, transform: t)
                }
            }
        }

        let glyphPathD = svgPathString(from: combined)
        let safeColor = SignatureRenderer.sanitizeHex(inkHex)
        let fy = baselineSVG + descent + 4
        var extra = ""

        if flourish == .sweep {
            extra += "<path d=\"M \(Int(padX)) \(Int(fy+6)) C \(Int(padX + typoW*0.35)) \(Int(fy)), \(Int(padX + typoW*0.72)) \(Int(fy)), \(Int(padX + typoW)) \(Int(fy+4))\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1.6\" stroke-linecap=\"round\" opacity=\"0.85\"/>"
        } else if flourish == .tail {
            extra += "<path d=\"M \(Int(padX + 12)) \(Int(fy+7)) C \(Int(padX + typoW*0.4)) \(Int(fy+10)), \(Int(padX + typoW*0.75)) \(Int(fy+4)), \(Int(padX + typoW)) \(Int(fy+1))\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1.4\" stroke-linecap=\"round\" opacity=\"0.8\"/>"
        } else if flourish == .doubleLine {
            extra += "<path d=\"M \(Int(padX + 4)) \(Int(fy+3)) C \(Int(padX + typoW*0.4)) \(Int(fy)), \(Int(padX + typoW*0.75)) \(Int(fy)), \(Int(padX + typoW)) \(Int(fy+3))\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1.5\" stroke-linecap=\"round\"/>"
            extra += "<path d=\"M \(Int(padX + typoW*0.16)) \(Int(fy+8)) C \(Int(padX + typoW*0.48)) \(Int(fy+6)), \(Int(padX + typoW*0.7)) \(Int(fy+6)), \(Int(padX + typoW*0.86)) \(Int(fy+8))\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1\" stroke-linecap=\"round\" opacity=\"0.55\"/>"
        }

        if ornament == .aperture {
            let cx = w * 0.5
            extra += "<g transform=\"translate(\(Int(cx - 11)), 6)\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1.4\" opacity=\"0.85\"><circle cx=\"11\" cy=\"11\" r=\"8.5\"/><path d=\"M13 7.5l5 8.8M9 7.5h10M7 11l5-8.8M9 14.5L4 5.7M13 14.5H3M15 11l-5 8.8\"/></g>"
        } else if ornament == .line {
            let cx = w * 0.5
            extra += "<line x1=\"\(Int(cx - 42))\" y1=\"10\" x2=\"\(Int(cx + 42))\" y2=\"10\" stroke=\"\(safeColor)\" stroke-width=\"1\" opacity=\"0.55\"/>"
        } else if ornament == .frame {
            extra += "<rect x=\"4\" y=\"4\" width=\"\(Int(w - 8))\" height=\"\(Int(h - 8))\" rx=\"4\" fill=\"none\" stroke=\"\(safeColor)\" stroke-width=\"1.2\" opacity=\"0.5\"/>"
        }

        if let sub = subtitle?.trimmingCharacters(in: .whitespacesAndNewlines), !sub.isEmpty {
            let escSub = SignatureRenderer.escapeHTML(sub.uppercased())
            extra += "<text x=\"\(Int(w * 0.5))\" y=\"\(Int(h - 10))\" text-anchor=\"middle\" font-family=\"-apple-system, Helvetica Neue, Arial, sans-serif\" font-size=\"10\" font-weight=\"600\" letter-spacing=\"3.2\" fill=\"\(safeColor)\" opacity=\"0.85\">\(escSub)</text>"
        }

        return """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(Int(w.rounded())) \(Int(h.rounded()))" width="\(Int(w.rounded()))" height="\(Int(h.rounded()))">
          <g transform="rotate(\(String(format: "%.1f", angleDeg)) \(Int(w * 0.5)) \(Int(h * 0.5)))">
            <path d="\(glyphPathD)" fill="\(safeColor)"/>
            \(extra)
          </g>
        </svg>
        """
    }

    // MARK: - Photologo HD (PNG 2400 px transparent Noir / Blanc / Or + sous-titre + ornement)

    static func renderPhotologoPNG(
        signaturePNG: Data,
        subtitle: String,
        ornament: PhotologoOrnament,
        inkHex: String,
        opacity: Double = 100,
        targetWidthPx: Int = 2400
    ) -> Data? {
        autoreleasepool {
            guard let tintedData = tintTransparentPNG(signaturePNG, toHex: inkHex),
                  let src = CGImageSourceCreateWithData(tintedData as CFData, nil),
                  let sigCG = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }

            let w = max(600, min(2800, targetWidthPx))
            let pad = CGFloat(w) * 0.08
            let innerW = CGFloat(w) - pad * 2
            let sigAspect = CGFloat(sigCG.height) / max(1, CGFloat(sigCG.width))
            let sigH = min(CGFloat(w) * 0.34, innerW * sigAspect)
            let sigW = sigH / max(0.05, sigAspect)

            let ornH: CGFloat = ornament == .aperture ? CGFloat(w) * 0.075 : (ornament == .line ? CGFloat(w) * 0.035 : 0)
            let hasSub = !subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let subH: CGFloat = hasSub ? CGFloat(w) * 0.065 : 0
            let h = Int((pad * 2 + ornH + sigH + subH).rounded())

            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.interpolationQuality = .high
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.setAlpha(CGFloat(max(0.2, min(1.0, opacity / 100.0))))

            let ink = cgColor(hex: inkHex)
            if ornament == .frame {
                let inset = pad * 0.35
                ctx.setStrokeColor(ink.copy(alpha: 0.45) ?? ink)
                ctx.setLineWidth(max(2, CGFloat(w) * 0.0025))
                ctx.stroke(CGRect(x: inset, y: inset, width: CGFloat(w) - inset * 2, height: CGFloat(h) - inset * 2))
            }

            // Ornement en haut (coordonnées CoreGraphics : y=0 en bas)
            if ornament == .line {
                let y = CGFloat(h) - pad - ornH * 0.5
                let half = CGFloat(w) * 0.14
                ctx.setStrokeColor(ink.copy(alpha: 0.55) ?? ink)
                ctx.setLineWidth(max(2, CGFloat(w) * 0.0018))
                ctx.move(to: CGPoint(x: CGFloat(w) * 0.5 - half, y: y))
                ctx.addLine(to: CGPoint(x: CGFloat(w) * 0.5 + half, y: y))
                ctx.strokePath()
            } else if ornament == .aperture {
                let r = ornH * 0.36
                let cx = CGFloat(w) * 0.5
                let cy = CGFloat(h) - pad - ornH * 0.5
                ctx.setStrokeColor(ink.copy(alpha: 0.85) ?? ink)
                ctx.setLineWidth(max(2, CGFloat(w) * 0.0024))
                ctx.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
                for k in 0..<6 {
                    let a = CGFloat(k) * (.pi / 3.0)
                    let a2 = a + 1.05
                    ctx.move(to: CGPoint(x: cx + cos(a) * r * 0.42, y: cy + sin(a) * r * 0.42))
                    ctx.addLine(to: CGPoint(x: cx + cos(a2) * r * 0.96, y: cy + sin(a2) * r * 0.96))
                }
                ctx.strokePath()
            }

            // Signature centrée
            let sigRect = CGRect(x: (CGFloat(w) - sigW) * 0.5, y: pad + subH, width: sigW, height: sigH)
            ctx.draw(sigCG, in: sigRect)

            // Sous-titre en petites capitales espacées
            if hasSub {
                let subFontSize = max(14, CGFloat(w) * 0.022)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: subFontSize, weight: .semibold),
                    .foregroundColor: NSColor(cgColor: ink) ?? NSColor.white,
                    .kern: subFontSize * 0.34
                ]
                let str = NSAttributedString(string: subtitle.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), attributes: attrs)
                let sz = str.size()
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                str.draw(at: NSPoint(x: (CGFloat(w) - sz.width) * 0.5, y: pad + (subH - sz.height) * 0.35))
                NSGraphicsContext.restoreGraphicsState()
            }

            guard let finalImg = ctx.makeImage() else { return nil }
            return encodePNG(finalImg)
        }
    }

    // MARK: - GIF Animé sur la VRAIE signature (< 50 Ko + Image 1 complète pour Outlook Desktop)

    static func generateAnimatedSignatureGIF(
        signaturePNG: Data,
        duration: Double,
        loopInfinite: Bool
    ) -> Data? {
        autoreleasepool {
            guard let src = CGImageSourceCreateWithData(signaturePNG as CFData, nil),
                  let baseCG = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }

            // Redimensionner proprement à max 360 px de large pour rester largement sous 50 Ko
            let maxW: CGFloat = 360
            let scale = min(1.0, maxW / max(1, CGFloat(baseCG.width)))
            let w = max(64, Int((CGFloat(baseCG.width) * scale).rounded()))
            let h = max(32, Int((CGFloat(baseCG.height) * scale).rounded()))
            let frameCount = 16

            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frameCount, nil) else { return nil }
            let gifProps: [String: Any] = [
                kCGImagePropertyGIFDictionary as String: [
                    kCGImagePropertyGIFLoopCount as String: loopInfinite ? 0 : 1
                ]
            ]
            CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

            let stepDelay = max(0.06, min(0.22, duration / Double(frameCount - 2)))
            let cs = CGColorSpaceCreateDeviceRGB()

            for idx in 0..<frameCount {
                autoreleasepool {
                    // Frame 0 = signature COMPLÈTE (fallback Outlook Desktop), puis révélation fluide de 1 à frameCount-1
                    let rawProgress: CGFloat = (idx == 0 || idx >= frameCount - 3)
                        ? 1.0
                        : CGFloat(idx) / CGFloat(frameCount - 3)
                    // Accélération douce ease-in-out
                    let progress = rawProgress < 0.5 ? 2 * rawProgress * rawProgress : 1 - pow(-2 * rawProgress + 2, 2) / 2
                    let delay: Double = (idx == 0) ? 0.55 : (idx == frameCount - 1 ? 0.85 : stepDelay)

                    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
                    ctx.interpolationQuality = .high
                    ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
                    ctx.clip(to: CGRect(x: 0, y: 0, width: CGFloat(w) * progress, height: CGFloat(h)))
                    ctx.draw(baseCG, in: CGRect(x: 0, y: 0, width: w, height: h))

                    guard let frameCG = ctx.makeImage() else { return }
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

    // MARK: - Générateur IA Gemini (Image → détourage transparent local)

    static func generateAISignaturePNG(
        name: String,
        style: AISignatureStyle,
        profession: AIProfessionChoice = .general,
        inkHex: String,
        apiKey: String
    ) async throws -> Data {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            throw NSError(domain: "mSIGNS.AI", code: 1, userInfo: [NSLocalizedDescriptionKey: L.t("cal.ai.err.nokey")])
        }

        let stylePrompt: String = {
            switch style {
            case .artlogo:
                return "luxury bespoke handwritten calligraphy signature in the style of Artlogo, sweeping monumental capital initials, elegant tapered pointed-nib fountain pen strokes, refined minimal underline flourish"
            case .photologo:
                return "minimalist photographer signature logo in the style of Photologo, clean fine-line continuous cursive penmanship, airy proportions, ultra legible, modern editorial aesthetic"
            case .minimalist:
                return "architectural minimalist handwritten signature, crisp refined thin ink stroke, modern gallery aesthetic, high legibility"
            case .executive:
                return "confident executive handwritten signature, dynamic slanted fountain pen strokes, decisive underline swoosh, prestigious and legible"
            }
        }()

        let profDirective = profession.aiPromptDirective
        let profSentence = profDirective.isEmpty ? "" : "\nArtistic direction: \(profDirective)."

        let prompt = """
        Create a \(stylePrompt) spelling the exact name "\(cleanName)".\(profSentence)
        Pure jet-black ink strokes ONLY on a 100% solid flat pure white #FFFFFF background.
        Centered horizontally with generous white margins. No paper texture, no shadows, no gradients, no extra words, no icons, no watermark, no frame, exact spelling "\(cleanName)".
        """

        // Appel officiel Gemini Image Generation (HTTPS strict, clé en en-tête x-goog-api-key)
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image:generateContent") else {
            throw NSError(domain: "mSIGNS.AI", code: 2, userInfo: nil)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let payload: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "responseModalities": ["IMAGE"]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let errText = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? [String: Any]
            let msg = (errText?["message"] as? String) ?? "HTTP \(status)"
            throw NSError(domain: "mSIGNS.AI", code: status, userInfo: [NSLocalizedDescriptionKey: msg])
        }

        // Extraire l'image base64 (inlineData.data)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw NSError(domain: "mSIGNS.AI", code: 3, userInfo: [NSLocalizedDescriptionKey: "Réponse IA sans image"])
        }

        var rawImgData: Data?
        for p in parts {
            if let inline = p["inlineData"] as? [String: Any],
               let b64 = inline["data"] as? String,
               let decoded = Data(base64Encoded: b64) {
                rawImgData = decoded
                break
            }
        }
        guard let imgData = rawImgData,
              let transparent = cutoutWhiteBackgroundAndTint(imageData: imgData, inkHex: inkHex) else {
            throw NSError(domain: "mSIGNS.AI", code: 4, userInfo: [NSLocalizedDescriptionKey: "Impossible de détourer l'image IA"])
        }
        return transparent
    }

    /// Détourage alpha local haute précision : convertit un dessin d'encre sur fond blanc en PNG transparent recadré + teinté.
    static func cutoutWhiteBackgroundAndTint(imageData: Data, inkHex: String) -> Data? {
        autoreleasepool {
            guard let src = CGImageSourceCreateWithData(imageData as CFData, nil),
                  let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
            let w = cg.width, h = cg.height
            guard w > 0, h > 0, w * h <= 4096 * 4096 else { return nil }

            let bytesPerRow = w * 4
            var buf = [UInt8](repeating: 0, count: h * bytesPerRow)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

            let (tr, tg, tb) = rgbComponents(hex: inkHex)
            var minX = w, minY = h, maxX = 0, maxY = 0

            for y in 0..<h {
                for x in 0..<w {
                    let i = y * bytesPerRow + x * 4
                    let r = Double(buf[i]) / 255.0
                    let g = Double(buf[i + 1]) / 255.0
                    let b = Double(buf[i + 2]) / 255.0
                    let lum = 0.299 * r + 0.587 * g + 0.114 * b
                    // Fond blanc (>= 0.90) -> alpha 0 ; encre sombre -> alpha progressif anti-aliasé
                    let rawAlpha = max(0.0, min(1.0, (0.90 - lum) / 0.55))
                    let a = UInt8((rawAlpha * 255.0).rounded())
                    if a > 12 {
                        if x < minX { minX = x }
                        if x > maxX { maxX = x }
                        if y < minY { minY = y }
                        if y > maxY { maxY = y }
                    }
                    // Premultiplied RGBA avec teinte choisie
                    let af = Double(a) / 255.0
                    buf[i]     = UInt8((tr * af * 255.0).rounded())
                    buf[i + 1] = UInt8((tg * af * 255.0).rounded())
                    buf[i + 2] = UInt8((tb * af * 255.0).rounded())
                    buf[i + 3] = a
                }
            }

            guard let fullCG = ctx.makeImage() else { return nil }
            if maxX > minX, maxY > minY {
                let pad = max(8, min(w, h) / 40)
                let crop = CGRect(
                    x: max(0, minX - pad),
                    y: max(0, minY - pad),
                    width: min(w - max(0, minX - pad), (maxX - minX) + pad * 2),
                    height: min(h - max(0, minY - pad), (maxY - minY) + pad * 2)
                )
                if let cropped = fullCG.cropping(to: crop) {
                    return encodePNG(cropped)
                }
            }
            return encodePNG(fullCG)
        }
    }

    /// Recolore n'importe quel PNG transparent (dessin trackpad, calligraphie, IA) vers une encre unie (Noir, Blanc, Or, Accent).
    static func tintTransparentPNG(_ pngData: Data, toHex hex: String) -> Data? {
        autoreleasepool {
            guard let src = CGImageSourceCreateWithData(pngData as CFData, nil),
                  let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
            let w = cg.width, h = cg.height
            guard w > 0, h > 0 else { return nil }
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            let rect = CGRect(x: 0, y: 0, width: w, height: h)
            ctx.clear(rect)
            ctx.clip(to: rect, mask: cg)
            ctx.setFillColor(cgColor(hex: hex))
            ctx.fill(rect)
            guard let out = ctx.makeImage() else { return nil }
            return encodePNG(out)
        }
    }

    // MARK: - Helpers internes

    private static func drawFlourish(_ kind: CalligraphyFlourish, in ctx: CGContext, x0: CGFloat, x1: CGFloat, y: CGFloat, color: CGColor, progress: CGFloat) {
        let len = max(40, x1 - x0)
        let ex = x0 + len * progress
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        switch kind {
        case .sweep:
            ctx.setStrokeColor(color.copy(alpha: 0.82) ?? color)
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: x0, y: y - 3))
            ctx.addCurve(to: CGPoint(x: ex, y: y), control1: CGPoint(x: x0 + len * 0.35 * progress, y: y + 4), control2: CGPoint(x: x0 + len * 0.72 * progress, y: y + 4))
            ctx.strokePath()
        case .tail:
            ctx.setStrokeColor(color.copy(alpha: 0.78) ?? color)
            ctx.setLineWidth(1.35)
            ctx.move(to: CGPoint(x: x0 + 8, y: y - 4))
            ctx.addCurve(to: CGPoint(x: ex, y: y + 3), control1: CGPoint(x: x0 + len * 0.42 * progress, y: y - 6), control2: CGPoint(x: x0 + len * 0.75 * progress, y: y))
            ctx.strokePath()
        case .doubleLine:
            ctx.setStrokeColor(color.copy(alpha: 0.85) ?? color)
            ctx.setLineWidth(1.45)
            ctx.move(to: CGPoint(x: x0, y: y))
            ctx.addCurve(to: CGPoint(x: ex, y: y), control1: CGPoint(x: x0 + len * 0.4 * progress, y: y + 3), control2: CGPoint(x: x0 + len * 0.75 * progress, y: y + 3))
            ctx.strokePath()
            let s2x0 = x0 + len * 0.16
            let s2ex = s2x0 + (len * 0.68) * progress
            ctx.setStrokeColor(color.copy(alpha: 0.52) ?? color)
            ctx.setLineWidth(0.95)
            ctx.move(to: CGPoint(x: s2x0, y: y - 4.5))
            ctx.addQuadCurve(to: CGPoint(x: s2ex, y: y - 4.5), control: CGPoint(x: (s2x0 + s2ex) * 0.5, y: y - 2.5))
            ctx.strokePath()
        case .none:
            break
        }
        ctx.restoreGState()
    }

    private static func svgPathString(from path: CGPath) -> String {
        var out = ""
        path.applyWithBlock { elemPtr in
            let el = elemPtr.pointee
            let pts = el.points
            switch el.type {
            case .moveToPoint:
                out += String(format: "M%.1f %.1f", pts[0].x, pts[0].y)
            case .addLineToPoint:
                out += String(format: "L%.1f %.1f", pts[0].x, pts[0].y)
            case .addQuadCurveToPoint:
                out += String(format: "Q%.1f %.1f %.1f %.1f", pts[0].x, pts[0].y, pts[1].x, pts[1].y)
            case .addCurveToPoint:
                out += String(format: "C%.1f %.1f %.1f %.1f %.1f %.1f", pts[0].x, pts[0].y, pts[1].x, pts[1].y, pts[2].x, pts[2].y)
            case .closeSubpath:
                out += "Z"
            @unknown default:
                break
            }
        }
        return out
    }

    private static func encodePNG(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private static func rgbComponents(hex: String) -> (Double, Double, Double) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var val: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&val)
        return (Double((val >> 16) & 0xff) / 255.0, Double((val >> 8) & 0xff) / 255.0, Double(val & 0xff) / 255.0)
    }

    private static func cgColor(hex: String) -> CGColor {
        let (r, g, b) = rgbComponents(hex: hex)
        return CGColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}

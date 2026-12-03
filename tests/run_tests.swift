// mSIGNS — Suite de tests unitaires, sécurité XSS/URL, rendu 22 modèles, GIF animé < 50 Ko, import et performance.
import AppKit
import Foundation
import ImageIO

@main
struct MSignsTests {
    static var passed = 0
    static var failed = 0

    static func check(_ condition: Bool, _ label: String) {
        if condition {
            passed += 1
        } else {
            failed += 1
            fputs("FAIL: \(label)\n", stderr)
        }
    }

    static func main() {
        testL10nParity()
        testCatalogAndTemplates()
        testSecurityXSSAndURLs()
        testVisualDesignerBaking()
        testAnimatedCalligraphyGIF()
        testSourceImporter()
        testExclaimerHealthChecks()
        testCalligraphyPhotologoAndAddons()
        testMultiClientExporters()
        testRenderPerformance()

        print("mSIGNS tests: \(passed) passed, \(failed) failed")
        if failed > 0 { exit(1) }
    }

    // 1. Parité 4 langues (fr, en, es, it) + Flickr présent
    static func testL10nParity() {
        let issues = L.allKeysMatch()
        check(issues.isEmpty, "L10n 4-language parity (\(issues.joined(separator: ", ")))")
        check(L.fr.count >= 180, "L10n rich key count (\(L.fr.count))")
        for (lang, dict) in [("fr", L.fr), ("en", L.en), ("es", L.es), ("it", L.it)] {
            let emptyKeys = dict.filter { $0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            check(emptyKeys.isEmpty, "L10n no empty values in \(lang)")
        }
        check(SocialNetwork.allCases.contains(.flickr), "SocialNetwork includes .flickr")
        check(SocialNetwork.flickr.displayName == "Flickr", "Flickr displayName")
    }

    // 2. Catalogue 30 modèles (10 Classiques + 12 Design d'Auteur + 8 Métiers) + taille image 100 % dynamique + 32 métiers IA
    static func testCatalogAndTemplates() {
        let all = TemplateCatalog.all
        check(all.count == 30, "Catalog has 30 templates (got \(all.count))")
        let corp = all.filter { $0.category == .corporate }
        let art = all.filter { $0.category == .artistic }
        let trades = all.filter { $0.category == .trades }
        check(corp.count == 10, "10 corporate templates (got \(corp.count))")
        check(art.count == 12, "12 Design d'Auteur templates (got \(art.count))")
        check(trades.count == 8, "8 Trades templates (got \(trades.count))")
        check(Set(all.map(\.id)).count == 30, "All 30 template IDs unique")

        // Vérification rétro-compatibilité des anciens IDs
        check(TemplateCatalog.byId("color-spine-card").id == "design-ticket", "Legacy color-spine-card resolves cleanly")
        check(TemplateCatalog.byId("swiss-dark-brut").id == "design-swiss-poster", "Legacy swiss-dark-brut resolves cleanly")

        // Vérification picklist IA (8 domaines × 4 métiers + libre = 33)
        check(AIProfessionDomain.allCases.count == 8, "8 AI profession domains")
        check(AIProfessionChoice.allCases.count == 33, "33 AI profession choices (general + 32)")
        for dom in AIProfessionDomain.allCases {
            check(L.fr["ai.dom.\(dom.rawValue)"] != nil, "AI domain L10n key exists for \(dom.rawValue)")
            check(dom.professions.count == 4, "Domain \(dom.rawValue) has 4 professions")
        }
        for prof in AIProfessionChoice.allCases {
            check(L.fr["ai.prof.\(prof.rawValue)"] != nil, "AI profession L10n key exists for \(prof.rawValue)")
            if prof != .general {
                check(!prof.aiPromptDirective.isEmpty, "AI prompt directive non-empty for \(prof.rawValue)")
            }
        }

        let info = SignatureInfo()
        var visualSmall = VisualConfig()
        visualSmall.size = 44
        var visualLarge = VisualConfig()
        visualLarge.size = 112
        var motion = MotionConfig()
        let style = StyleConfig()

        for tpl in all {
            motion.enabled = tpl.animated
            let htmlSmall = SignatureRenderer.renderSignatureFragment(
                templateId: tpl.id,
                info: info,
                visual: visualSmall,
                motion: motion,
                style: style,
                customImageDataURI: nil,
                isDarkMail: false,
                outlookFrame1: false
            )
            let htmlLarge = SignatureRenderer.renderSignatureFragment(
                templateId: tpl.id,
                info: info,
                visual: visualLarge,
                motion: motion,
                style: style,
                customImageDataURI: nil,
                isDarkMail: false,
                outlookFrame1: false
            )
            check(htmlLarge.contains("<table"), "Template \(tpl.id) uses HTML table layout")
            check(htmlLarge.contains("Stéphan") && htmlLarge.contains("Laurent"), "Template \(tpl.id) renders full name")
            check(!htmlLarge.contains("<script"), "Template \(tpl.id) has zero <script>")
            check(htmlLarge.utf8.count < 48_000, "Template \(tpl.id) compact HTML (\(htmlLarge.utf8.count) B)")
            // Garantie : 100 % des modèles répondent au curseur Taille d'image (44 px vs 112 px)
            let respectsSmall = htmlSmall.contains("width:44px") || htmlSmall.contains("width=\"44\"")
            let respectsLarge = htmlLarge.contains("width:112px") || htmlLarge.contains("width=\"112\"")
            check(respectsSmall && respectsLarge, "Template \(tpl.id) dynamically respects image size (44 px & 112 px)")

            // Garantie : 100 % des modèles répondent à la forme (Hexagone), la police (Georgia) et au séparateur (dashed)
            var vHex = visualLarge
            vHex.shape = .hex
            var sCustom = style
            sCustom.font = .editorial
            sCustom.sep = .dashed
            let htmlCustom = SignatureRenderer.renderSignatureFragment(
                templateId: tpl.id, info: info, visual: vHex, motion: motion, style: sCustom,
                customImageDataURI: nil, isDarkMail: false, outlookFrame1: false
            )
            check(htmlCustom.contains("clip-path:polygon("), "Template \(tpl.id) respects custom frame shape (hex)")
            check(htmlCustom.contains("Georgia"), "Template \(tpl.id) respects mail-safe font selection")
        }
    }

    // 3. Sécurité XSS & blocage schémas dangereux (javascript:, data:, vbscript:, file:)
    static func testSecurityXSSAndURLs() {
        var info = SignatureInfo()
        info.name = "<script>alert('xss')</script>\" onmouseover=\"evil()"
        info.role = "<img src=x onerror=alert(1)>"
        info.company = "Corp & <Co>"
        info.email = "test@example.com\" onclick=\"x"
        info.web = "javascript:alert(1)"
        info.ctaURL = "data:text/html,<script>alert(1)</script>"
        info.cta = "Book <script>bad</script>"

        var style = StyleConfig()
        style.activeSocials = [.linkedin, .flickr, .github]
        style.socialURLs[SocialNetwork.linkedin.rawValue] = "javascript:alert(2)"
        style.socialURLs[SocialNetwork.flickr.rawValue] = "vbscript:msgbox(1)"
        style.socialURLs[SocialNetwork.github.rawValue] = "https://github.com/safe"

        let visual = VisualConfig()
        let motion = MotionConfig()

        for tpl in TemplateCatalog.all {
            let html = SignatureRenderer.renderSignatureFragment(
                templateId: tpl.id,
                info: info,
                visual: visual,
                motion: motion,
                style: style,
                customImageDataURI: nil,
                isDarkMail: false
            )
            check(!html.contains("<script>"), "XSS <script> escaped in \(tpl.id)")
            check(!html.contains("<img src=x"), "XSS <img> tag escaped in \(tpl.id)")
            check(!html.lowercased().contains("href=\"javascript:"), "javascript: href blocked in \(tpl.id)")
            check(!html.lowercased().contains("href=\"data:"), "data: href blocked in \(tpl.id)")
            check(!html.lowercased().contains("href=\"vbscript:"), "vbscript: href blocked in \(tpl.id)")
        }

        check(SignatureRenderer.sanitizeURL("https://flickr.com/photos/demo") == "https://flickr.com/photos/demo", "Safe https URL preserved")
        check(SignatureRenderer.sanitizeURL("flickr.com/photos/demo") == "https://flickr.com/photos/demo", "Bare domain promoted to https")
        check(SignatureRenderer.sanitizeURL("javascript:void(0)") == "#", "javascript: rejected")
        check(SignatureRenderer.sanitizeURL("file:///etc/passwd") == "#", "file: rejected")
        check(SignatureRenderer.sanitizeHex("#zz1234") == "#c6362f", "Invalid hex fallback")

        let previewDoc = SignatureRenderer.renderPreviewDocument(
            signatureHTML: "<table></table>",
            info: info,
            isDarkMail: false,
            isMobile: false,
            outlookFrame1: false,
            stageBgHex: "#0c0c0e"
        )
        check(previewDoc.contains("Content-Security-Policy"), "Preview document sets CSP")
        check(previewDoc.contains("default-src 'none'"), "Preview CSP blocks external network")
    }

    // 4. Designer Photo / Logo (6 formes, 4 filtres, démo portrait + image custom)
    static func testVisualDesignerBaking() {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 160, pixelsHigh: 160,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.systemRed.setFill()
        NSRect(x: 0, y: 0, width: 160, height: 160).fill()
        NSGraphicsContext.restoreGraphicsState()
        let srcPNG = rep.representation(using: .png, properties: [:])!

        for shape in VisualShape.allCases {
            for filter in VisualFilter.allCases {
                var cfg = VisualConfig()
                cfg.type = .photo
                cfg.shape = shape
                cfg.filter = filter
                cfg.border = (shape == .hex) ? .thick : .doubleRing
                let out = ImageProcessor.bakeStyledVisualPNG(
                    sourceImageData: srcPNG,
                    visual: cfg,
                    accentHex: "#f25c54",
                    initials: "SL",
                    isDarkMail: false
                )
                check(out != nil, "Bake custom PNG for \(shape.rawValue)/\(filter.rawValue)")
                if let d = out {
                    check(d.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]), "Valid PNG magic bytes")
                    check(d.count < 60_000, "Compact baked PNG (\(d.count) B)")
                }
            }
        }

        // Vérifier le rendu démo (photo + logo + initiales sans image importée) + repositionnement offsetX/offsetY
        for kind in [VisualType.photo, .logo, .mono] {
            var cfg = VisualConfig()
            cfg.type = kind
            cfg.offsetX = 12
            cfg.offsetY = -8
            let out = ImageProcessor.bakeStyledVisualPNG(
                sourceImageData: nil, visual: cfg, accentHex: "#0a84ff", initials: "SL", isDarkMail: true
            )
            check(out != nil && (out?.count ?? 0) > 200, "Demo visual PNG generated with offset for \(kind.rawValue)")
        }
        var shiftedVisual = VisualConfig()
        shiftedVisual.offsetX = 14
        shiftedVisual.offsetY = -9
        let shiftedHTML = SignatureRenderer.renderSignatureFragment(
            templateId: "design-clapperboard", info: SignatureInfo(), visual: shiftedVisual,
            motion: MotionConfig(), style: StyleConfig(), customImageDataURI: nil, isDarkMail: false
        )
        check(shiftedHTML.contains("translate(14.0%,-9.0%) scale(1.00)"), "Photo offsetX/offsetY translates without involuntary zoom")
        let compactURI = ImageProcessor.compactWebDataURI(from: srcPNG)
        check(compactURI.hasPrefix("data:image/jpeg;base64,") && compactURI.count < 25_000, "Opaque photo compacted to fast JPEG data-URI (\(compactURI.count) chars)")
        // Vérifier que detectFaceCenterOffset retourne nil proprement sur image sans visage (pas de crash)
        check(ImageProcessor.detectFaceCenterOffset(imageData: srcPNG) == nil, "Vision face detector handles non-face image cleanly")
    }

    // 5. Générateur GIF animé (< 50 Ko + Frame 1 complet Outlook)
    static func testAnimatedCalligraphyGIF() {
        for brush in [CalligraphyStyle.plume, .pinceau] {
            let gif = ImageProcessor.generateCalligraphyGIF(
                accentHex: "#f25c54",
                brushStyle: brush,
                duration: 2.6,
                loopInfinite: true
            )
            check(gif != nil, "Calligraphy GIF generated (\(brush.rawValue))")
            guard let data = gif else { continue }

            let header = String(data: data.prefix(6), encoding: .ascii)
            check(header == "GIF89a" || header == "GIF87a", "Valid GIF header (got \(header ?? "nil"))")
            print("Calligraphy GIF (\(brush.rawValue)): \(data.count) bytes, header=\(header ?? "nil")")
            check(data.count < 50 * 1024, "GIF under 50 KB budget (\(data.count) B)")

            if let src = CGImageSourceCreateWithData(data as CFData, nil) {
                let count = CGImageSourceGetCount(src)
                check(count == 16, "GIF has 16 frames (got \(count))")
                if let f0 = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                    check(f0.width == 320 && f0.height == 74, "Frame 0 valid dimensions (\(f0.width)x\(f0.height))")
                } else {
                    check(false, "Frame 0 decodable")
                }
            } else {
                check(false, "GIF decodable by ImageIO")
            }
        }
    }

    // 6. Importateur multi-sources (offline, lecture seule, anti-symlink)
    static func testSourceImporter() {
        // Test vCard avec Flickr
        let vcf = """
        BEGIN:VCARD
        VERSION:3.0
        FN:Stéphan Test
        TITLE:Directeur Créatif
        ORG:Studio Nova
        EMAIL;TYPE=WORK:stephan@studionova.fr
        TEL;TYPE=CELL:+33 6 11 22 33 44
        URL:https://studionova.fr
        URL:https://flickr.com/photos/stephan
        END:VCARD
        """
        let vcfItem = SourceImporter.parseVCardString(vcf, titleFallback: "test.vcf")
        check(vcfItem != nil, "vCard parsed")
        if let first = vcfItem {
            check(first.extracted.name == "Stéphan Test", "vCard name extracted")
            check(first.extracted.email == "stephan@studionova.fr", "vCard email extracted")
            check(first.extracted.web == "studionova.fr", "vCard website extracted")
            check(first.detectedSocials[.flickr] == "https://flickr.com/photos/stephan", "vCard Flickr detected")
        }

        // Test HTML / Presse-papiers avec Flickr
        let htmlSig = """
        <table><tr><td><strong>Elena Rossi</strong><br>Product Designer · Atelier Milan<br>
        <a href="mailto:elena@atelier.it">elena@atelier.it</a> · +39 02 1234 5678<br>
        <a href="https://linkedin.com/in/elenarossi">LinkedIn</a>
        <a href="https://www.flickr.com/photos/elenarossi">Flickr</a>
        </td></tr></table>
        """
        let (parsedInfo, parsedSocials, parsedCount) = SourceImporter.extractInfo(fromHTMLOrText: htmlSig, origin: "Clipboard")
        check(parsedCount >= 3, "HTML fields extracted (\(parsedCount))")
        check(parsedInfo.email == "elena@atelier.it", "HTML email extracted")
        check(parsedSocials[.linkedin] != nil, "HTML LinkedIn detected")
        check(parsedSocials[.flickr] != nil, "HTML Flickr detected")

        // Test .mailsignature avec Quoted-Printable + rejet de symlink
        let mimeSig = """
        Content-Transfer-Encoding: quoted-printable
        Content-Type: text/html; charset=utf-8
        Mime-Version: 1.0

        <p><strong>Marc Dupont</strong><br>Architecte r=C3=A9seau<br><a href=3D"mailto:marc@dupont.io">marc@dupont.io</a></p>
        """
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("msigns_test_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let sigFile = tmpDir.appendingPathComponent("demo.mailsignature")
        try? mimeSig.write(to: sigFile, atomically: true, encoding: .utf8)
        let parsedMime = SourceImporter.parseMailSignatureFile(url: sigFile)
        check(parsedMime != nil, ".mailsignature MIME parsed")
        check(parsedMime?.extracted.email == "marc@dupont.io", ".mailsignature email decoded")
        check(parsedMime?.extracted.role.contains("réseau") == true, ".mailsignature UTF-8 QP decoded")

        let symFile = tmpDir.appendingPathComponent("link.mailsignature")
        try? FileManager.default.createSymbolicLink(at: symFile, withDestinationURL: sigFile)
        check(SourceImporter.parseMailSignatureFile(url: symFile) == nil, "Symlink rejected by safeReadText")

        // Test .emlx avec en-tête From: + taille numérique en première ligne
        let emlxSample = """
        420
        From: "Camille Bernard" <camille@studio-nord.fr>
        Subject: =?UTF-8?Q?Projet_identit=C3=A9?=
        Content-Type: text/plain; charset=utf-8

        Bonjour,

        Cordialement,
        Camille Bernard
        Directrice artistique — Studio Nord
        +33 6 99 88 77 66
        """
        let emlxParsed = SourceImporter.parseEmailMessageString(emlxSample, fallbackTitle: "1234.emlx")
        check(emlxParsed != nil, ".emlx parsed")
        check(emlxParsed?.extracted.email == "camille@studio-nord.fr", ".emlx email extracted from From header")
        check(emlxParsed?.extracted.phone == "+33 6 99 88 77 66", ".emlx phone extracted")

        // Test collage direct texte brut
        let pasted = SourceImporter.parsePastedText("Lucas Moreau\nArchitecte — Atelier Sud\nlucas@atelier-sud.fr\nhttps://flickr.com/photos/lucas")
        check(pasted != nil, "Pasted plain signature parsed")
        check(pasted?.extracted.email == "lucas@atelier-sud.fr", "Pasted email extracted")
        check(pasted?.detectedSocials[.flickr] != nil, "Pasted Flickr extracted")

        // Test classification sémantique complète (Nom|Poste, Adresse, CP+Ville, URL image ignorée, libellés sociaux ignorés)
        let richAppleSig = """
        <table><tr><td>
        <img src="https://example-studio.com/signature/banner.png">
        <div>Jean Dupont | Vidéographiste &amp; Photographe</div>
        <div>101 Corniche Fleurie | Bat 113</div>
        <div>06200 Nice France</div>
        <div><a href="mailto:jean@example-studio.com">jean@example-studio.com</a></div>
        <div>+33 (0)6 11 22 33 44</div>
        <div><a href="https://example-studio.com">example-studio.com</a></div>
        <div><a href="https://vimeo.com/jeandupont">Vimeo</a> | <a href="https://flickr.com/photos/jeandupont">Flickr</a> | <a href="https://linkedin.com/in/jeandupont">LinkedIn</a></div>
        </td></tr></table>
        """
        let (semInfo, semSoc, _) = SourceImporter.extractInfo(fromHTMLOrText: richAppleSig, origin: "Apple Mail")
        check(semInfo.name == "Jean Dupont", "Semantic split name (got '\(semInfo.name)')")
        check(semInfo.role == "Vidéographiste & Photographe", "Semantic split role (got '\(semInfo.role)')")
        check(semInfo.address == "101 Corniche Fleurie | Bat 113", "Semantic street address (got '\(semInfo.address)')")
        check(semInfo.city == "06200 Nice France", "Semantic postal+city (got '\(semInfo.city)')")
        check(semInfo.web == "example-studio.com", "Semantic web ignores image asset URL (got '\(semInfo.web)')")
        check(semSoc[.flickr] != nil && semSoc[.linkedin] != nil && semSoc[.vimeo] != nil, "Semantic socials detected (Flickr+LinkedIn+Vimeo)")

        // Test dossier Signatures via parseAnyURL
        let folderItems = SourceImporter.parseAnyURL(url: tmpDir)
        check(folderItems.count == 1, "Directory scan parsed valid .mailsignature and ignored symlink")
    }

    // 7. Contrôles qualité Exclaimer
    static func testExclaimerHealthChecks() {
        let info = SignatureInfo()
        var style = StyleConfig()
        let html = SignatureRenderer.renderSignatureFragment(
            templateId: "swiss-minimal", info: info, visual: VisualConfig(),
            motion: MotionConfig(), style: style, customImageDataURI: nil, isDarkMail: false
        )
        let h1 = SignatureRenderer.evaluateHealth(info: info, style: style, signatureHTML: html)
        check(h1.passedCount == h1.totalCount, "Default demo passes 5/5 Exclaimer checks (\(h1.passedCount)/\(h1.totalCount))")

        // Trop de réseaux sociaux (> 4)
        style.activeSocials = [.linkedin, .github, .instagram, .flickr, .youtube, .x]
        let h2 = SignatureRenderer.evaluateHealth(info: info, style: style, signatureHTML: html)
        check(h2.passedCount < h2.totalCount, "More than 4 socials flagged by Exclaimer")

        // Largeur > 600 px
        style.activeSocials = [.linkedin, .flickr]
        style.maxWidth = 640
        let h3 = SignatureRenderer.evaluateHealth(info: info, style: style, signatureHTML: html)
        check(h3.passedCount < h3.totalCount, "Width > 600 px flagged by Exclaimer")
    }

    // 7b. Studio Calligraphie (6 polices OFL), SVG vectoriel, Photologo HD, GIF réel, détourage IA, Modules & CSV
    static func testCalligraphyPhotologoAndAddons() {
        CalligraphyEngine.registerBundledFontsIfNeeded()
        check(CalligraphyFontChoice.allCases.count == 6, "6 user-selected calligraphy fonts")

        var sampleSigPNG: Data?
        for f in CalligraphyFontChoice.allCases {
            let png = CalligraphyEngine.renderCalligraphyPNG(
                text: "Stéphan Le Gac", font: f, flourish: .sweep,
                sizePx: 46, angleDeg: -1.5, inkHex: "#c6362f", scale: 2.0, progress: 1.0
            )
            check(png != nil && (png?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47])), "Calligraphy PNG valid for \(f.displayName)")
            if sampleSigPNG == nil { sampleSigPNG = png }

            let svg = CalligraphyEngine.renderCalligraphySVG(
                text: "Stéphan Le Gac", font: f, flourish: .sweep,
                sizePx: 46, angleDeg: -1.5, inkHex: "#141418", subtitle: "PHOTOGRAPHY", ornament: .aperture
            )
            check(svg.contains("<svg") && svg.contains("<path d=\"M"), "Pure vector SVG paths generated for \(f.displayName)")
        }

        if let sigPNG = sampleSigPNG {
            // Photologo 1200 px HD
            let pl = CalligraphyEngine.renderPhotologoPNG(
                signaturePNG: sigPNG, subtitle: "PHOTOGRAPHY & DESIGN",
                ornament: .aperture, inkHex: "#ffffff", opacity: 88, targetWidthPx: 1200
            )
            check(pl != nil && (pl?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47])), "Photologo HD PNG generated")

            // GIF animé sur la vraie signature (< 50 Ko)
            let realGIF = CalligraphyEngine.generateAnimatedSignatureGIF(signaturePNG: sigPNG, duration: 2.2, loopInfinite: true)
            check(realGIF != nil, "Animated GIF from real calligraphy generated")
            if let g = realGIF {
                print("Real signature GIF size: \(g.count) bytes")
                check(g.count < 50 * 1024, "Real signature GIF under 50 KB (\(g.count) B)")
                if let src = CGImageSourceCreateWithData(g as CFData, nil) {
                    check(CGImageSourceGetCount(src) == 16, "Real signature GIF has 16 frames")
                }
            }
        }

        // Test détourage local (encre noire sur fond blanc -> PNG transparent teinté)
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 100, pixelsHigh: 40,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: 100, height: 40).fill()
        NSColor.black.setFill()
        NSRect(x: 20, y: 12, width: 60, height: 14).fill()
        NSGraphicsContext.restoreGraphicsState()
        let whiteBgPNG = rep.representation(using: .png, properties: [:])!
        let cutout = CalligraphyEngine.cutoutWhiteBackgroundAndTint(imageData: whiteBgPNG, inkHex: "#c6362f")
        check(cutout != nil && (cutout?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47])), "Local AI white-bg alpha cutout succeeded")

        // Test Modules MySignature + Signature Hound + XSS dans champs personnalisés
        var addons = AddonsConfig()
        addons.signoffEnabled = true
        addons.signoffText = "Bien cordialement,"
        addons.customFields = [CustomFieldItem(label: "SIRET", value: "123 <script>x</script>")]
        addons.videoEnabled = true
        addons.videoText = "Visio Meet"
        addons.videoURL = "javascript:alert(1)"
        addons.badgesEnabled = true
        addons.greenEnabled = true
        let html = SignatureRenderer.renderSignatureFragment(
            templateId: "swiss-minimal", info: SignatureInfo(), visual: VisualConfig(),
            motion: MotionConfig(), style: StyleConfig(), customImageDataURI: nil,
            isDarkMail: false, outlookFrame1: false, calligraphyDataURI: "data:image/png;base64,AAAA",
            calligraphyHeightPx: 48, addons: addons
        )
        check(html.contains("Bien cordialement,"), "Handwritten sign-off rendered")
        check(html.contains("SIRET :"), "Custom field rendered")
        check(!html.contains("<script>"), "Custom field XSS escaped")
        check(!html.lowercased().contains("href=\"javascript:"), "Video link javascript: blocked")
        check(html.contains("App Store"), "Platform badges rendered")

        // Test parseur CSV équipe
        let csv = "name;role;email;phone\nAlice Martin;Designer;alice@studio.fr;+33 6 00 11 22 33\nBob Roy;CTO;bob@studio.fr;+33 6 44 55 66 77"
        let rows = MailInstaller.parseCSVRows(csv)
        check(rows.count == 2, "Team CSV parsed 2 members")
        check(rows.first?["name"] == "Alice Martin", "Team CSV first member name")
    }

    // 7c. Module d'export multi-clients (Gmail, Outlook MSO, Thunderbird, Spark, Webmails, iOS, texte brut)
    static func testMultiClientExporters() {
        check(InstallClientGuide.allCases.count == 8, "8 multi-client export targets")
        for client in InstallClientGuide.allCases {
            check(L.fr["inst.guide.\(client.rawValue)"] != nil, "Guide title exists for \(client.rawValue)")
            check(L.fr["inst.badge.\(client.rawValue)"] != nil, "Guide badge exists for \(client.rawValue)")
            check(L.fr["inst.guide.\(client.rawValue).steps"] != nil, "Guide steps exist for \(client.rawValue)")
        }

        let sampleFrag = "<style>.anim { opacity: 1; }</style>\n  <table role=\"presentation\">  <tr><td><strong>Stéphan</strong></td></tr>  </table>"
        let gmailHTML = MailInstaller.buildGmailOptimizedHTML(sampleFrag)
        check(!gmailHTML.lowercased().contains("<style"), "Gmail optimizer strips <style> blocks")
        check(gmailHTML.contains("<table role=\"presentation\"><tr>"), "Gmail optimizer compacts inter-tag whitespace")
        check(gmailHTML.count < 10_000, "Gmail HTML under 10,000 char budget")

        let outlookMSO = MailInstaller.buildOutlookMSOHTML(htmlFragment: sampleFrag, maxWidth: 540, title: "Stéphan <Test>")
        check(outlookMSO.contains("xmlns:o=\"urn:schemas-microsoft-com:office:office\""), "Outlook MSO Office namespace")
        check(outlookMSO.contains("xmlns:v=\"urn:schemas-microsoft-com:vml\""), "Outlook MSO VML namespace")
        check(outlookMSO.contains("<!--[if mso]><table role=\"presentation\" width=\"540\""), "Outlook MSO conditional wrapper with width")
        check(outlookMSO.contains("mso-table-lspace:0pt"), "Outlook MSO table spacing reset")
        check(!outlookMSO.contains("<Test>"), "Outlook MSO escapes title HTML")

        var info = SignatureInfo()
        info.name = "Stéphan Le Gac"
        info.role = "Réalisateur"
        info.company = "Studio Nova"
        info.address = "101 Corniche Fleurie"
        info.city = "06200 Nice"
        info.email = "stephan@studionova.fr"
        info.phone = "+33 6 11 22 33 44"
        info.web = "studionova.fr"
        var addons = AddonsConfig()
        addons.signoffEnabled = true
        addons.signoffText = "Bien cordialement,"
        addons.customFields = [CustomFieldItem(label: "SIRET", value: "123 456 789")]
        addons.greenEnabled = true
        var style = StyleConfig()
        style.activeSocials = [.linkedin, .flickr]
        let plain = MailInstaller.buildPlainTextSignature(info: info, addons: addons, style: style)
        check(plain.contains("Bien cordialement,"), "Plain text includes sign-off")
        check(plain.contains("Stéphan Le Gac"), "Plain text includes name")
        check(plain.contains("101 Corniche Fleurie · 06200 Nice"), "Plain text includes address + city")
        check(plain.contains("SIRET : 123 456 789"), "Plain text includes custom field")
        check(plain.contains("Flickr :"), "Plain text includes active socials")
        check(!plain.contains("<table"), "Plain text contains zero HTML tags")

        // Test enregistrement natif Apple Mail (AllSignatures.plist + format MIME Mac OS X Mail)
        let mimeData = MailInstaller.buildAppleMailSignatureData(htmlFragment: "<table><tr><td>Test</td></tr></table>", messageIdUUID: "11111111-2222-3333-4444-555555555555")
        let mimeStr = String(data: mimeData, encoding: .utf8) ?? ""
        check(mimeStr.contains("Mime-Version: 1.0 (Mac OS X Mail)"), "Apple Mail MIME version header")
        check(mimeStr.contains("Message-Id: <11111111-2222-3333-4444-555555555555>"), "Apple Mail Message-Id header")
        check(mimeStr.contains("Content-Type: text/html;\n\tcharset=utf-8"), "Apple Mail Content-Type header")
        check(mimeStr.contains("color-scheme\" content=\"light dark\""), "Apple Mail declares color-scheme meta to prevent dark-mode inversion")
        check(mimeStr.contains("-apple-color-filter:none !important"), "Apple Mail injects body-level -apple-color-filter lock")

        for darkTpl in ["design-clapperboard", "design-filmstrip", "design-terminal", "pro-automotive", "pro-audio"] {
            let h = SignatureRenderer.renderSignatureFragment(
                templateId: darkTpl, info: info, visual: VisualConfig(), motion: MotionConfig(),
                style: style, customImageDataURI: nil, isDarkMail: false
            )
            check(h.contains("class=\"msigns-lock\"") && h.contains("-apple-color-filter:none"), "\(darkTpl) locks dark background against Apple Mail Dark Mode inversion")
        }
        check(ImageProcessor.clapStripesPNGDataURI.hasPrefix("data:image/png;base64,"), "Clap stripes rendered as native 16px PNG")
        check(ImageProcessor.filmSprocketsPNGDataURI.hasPrefix("data:image/png;base64,"), "Film sprockets rendered as native 14px PNG")
        check(ImageProcessor.ticketBarcodePNGDataURI.hasPrefix("data:image/png;base64,"), "Ticket barcode rendered as native PNG")
        for net in SocialNetwork.allCases {
            let ico = ImageProcessor.socialIconPNGDataURI(network: net, bgHex: "#ffffff", fgHex: "#c2410c", shape: .rounded)
            check(ico.hasPrefix("data:image/png;base64,") && ico.count < 3_000, "Social icon \(net.rawValue) rendered as compact Retina PNG (\(ico.count) chars)")
        }

        let tmpMailDir = FileManager.default.temporaryDirectory.appendingPathComponent("msigns_mailplist_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tmpMailDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpMailDir) }
        let plistURL = tmpMailDir.appendingPathComponent("AllSignatures.plist")

        // Pré-existant utilisateur
        let existing: [[String: Any]] = [["SignatureIsRich": true, "SignatureName": "Signature Perso", "SignatureUniqueId": "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"]]
        let seedData = try! PropertyListSerialization.data(fromPropertyList: existing, format: .xml, options: 0)
        try! seedData.write(to: plistURL)

        let ok1 = MailInstaller.registerSignatureInPlist(plistURL: plistURL, uniqueId: "11111111-2222-3333-4444-555555555555", displayName: "mSIGNS — Viseur")
        check(ok1, "registerSignatureInPlist first insert succeeded")
        let ok2 = MailInstaller.registerSignatureInPlist(plistURL: plistURL, uniqueId: "99999999-8888-7777-6666-555555555555", displayName: "mSIGNS — Viseur")
        check(ok2, "registerSignatureInPlist idempotent update succeeded")

        if let rawPlist = try? Data(contentsOf: plistURL),
           let parsed = try? PropertyListSerialization.propertyList(from: rawPlist, options: [], format: nil) as? [[String: Any]] {
            check(parsed.count == 2, "AllSignatures.plist preserved existing signature & avoided duplicate (\(parsed.count))")
            check((parsed[0]["SignatureName"] as? String) == "Signature Perso", "Existing user signature untouched")
            check((parsed[1]["SignatureUniqueId"] as? String) == "99999999-8888-7777-6666-555555555555", "Updated mSIGNS UUID stored")
            check((parsed[1]["SignatureIsRich"] as? Bool) == true, "SignatureIsRich true")
        } else {
            check(false, "AllSignatures.plist readable as XML plist")
        }

        // Détection du client mail par défaut (mailto:)
        let detectedMail = MailInstaller.detectDefaultMailClient()
        check(!detectedMail.displayName.isEmpty, "Default mail client detected (\(detectedMail.displayName))")
        let prevLabel = L.t("prev.install.default", detectedMail.displayName)
        check(prevLabel.contains(detectedMail.displayName), "Localized install button includes detected client name")
    }

    // 8. Performance du moteur de rendu (1100 rendus complets)
    static func testRenderPerformance() {
        let info = SignatureInfo()
        let visual = VisualConfig()
        let motion = MotionConfig()
        let style = StyleConfig()
        let start = CFAbsoluteTimeGetCurrent()
        for _ in 0..<50 {
            for tpl in TemplateCatalog.all {
                _ = SignatureRenderer.renderSignatureFragment(
                    templateId: tpl.id, info: info, visual: visual,
                    motion: motion, style: style, customImageDataURI: nil, isDarkMail: false
                )
            }
        }
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        print(String(format: "Render benchmark (1100 full renders): %.1f ms", elapsedMs))
        check(elapsedMs < 250.0, "1100 template renders under 250 ms (\(String(format: "%.1f", elapsedMs)) ms)")
    }
}

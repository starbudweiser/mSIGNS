// mSIGNS — Export presse-papiers riche, HTML inline, paquet Apple Mail (.mailsignature) et dossier HTML + GIF.
import AppKit
import Foundation
import UniformTypeIdentifiers

enum MailInstaller {
    /// Copie la signature dans le presse-papiers en format riche (HTML + RTF + texte brut) pour coller dans Mail/Gmail/Outlook.
    static func copyRichSignature(htmlFragment: String, plainFallback: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        let fullHTML = "<!doctype html><html><head><meta charset=\"utf-8\"></head><body>\(htmlFragment)</body></html>"
        pb.setString(fullHTML, forType: .html)
        if let data = fullHTML.data(using: .utf8),
           let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
                documentAttributes: nil
           ),
           let rtf = try? attr.data(from: NSRange(location: 0, length: attr.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]) {
            pb.setData(rtf, forType: .rtf)
        }
        pb.setString(plainFallback, forType: .string)
    }

    static func copyRawHTML(_ htmlFragment: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(htmlFragment, forType: .string)
    }

    static func copyPlainText(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    /// Nettoie le fragment HTML pour Gmail (suppression des balises <style> filtrées par Gmail et minification légère sous 10 000 car.).
    static func buildGmailOptimizedHTML(_ htmlFragment: String) -> String {
        var cleaned = htmlFragment
        if let styleRegex = try? NSRegularExpression(pattern: "<style[\\s\\S]*?</style>", options: [.caseInsensitive]) {
            let range = NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)
            cleaned = styleRegex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "")
        }
        if let wsRegex = try? NSRegularExpression(pattern: ">\\s+<", options: []) {
            let range = NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)
            cleaned = wsRegex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "><")
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Construit un document HTML autonome compatible Microsoft Outlook (Word/MSO conditional comments + namespaces Office/VML).
    static func buildOutlookMSOHTML(htmlFragment: String, maxWidth: Int, title: String) -> String {
        let w = max(320, min(680, maxWidth))
        let safeTitle = SignatureRenderer.escapeHTML(title.isEmpty ? "mSIGNS Signature" : title)
        let cleaned = buildGmailOptimizedHTML(htmlFragment)
        return """
        <!doctype html>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:v="urn:schemas-microsoft-com:vml">
        <head>
        <meta charset="utf-8">
        <meta name="ProgId" content="Word.Document">
        <title>\(safeTitle)</title>
        <!--[if gte mso 9]><xml><o:OfficeDocumentSettings><o:AllowPNG/><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml><![endif]-->
        <style type="text/css">table{border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt;}img{-ms-interpolation-mode:bicubic;border:0;outline:none;text-decoration:none;}</style>
        </head>
        <body style="margin:0;padding:0;background:transparent;">
        <!--[if mso]><table role="presentation" width="\(w)" cellpadding="0" cellspacing="0" border="0" style="width:\(w)px;border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt;"><tr><td style="padding:0;"><![endif]-->
        \(cleaned)
        <!--[if mso]></td></tr></table><![endif]-->
        </body>
        </html>
        """
    }

    /// Génère une version texte brut propre et structurée (.txt) pour clients texte ou fallback Outlook/iOS.
    static func buildPlainTextSignature(info: SignatureInfo, addons: AddonsConfig, style: StyleConfig) -> String {
        var lines: [String] = []
        if addons.signoffEnabled {
            let so = addons.signoffText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !so.isEmpty { lines.append(so) }
        }
        let name = info.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { lines.append(name) }

        let roleCompany = [info.role, info.company]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " — ")
        if !roleCompany.isEmpty { lines.append(roleCompany) }

        let loc = [info.address, info.city]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        if !loc.isEmpty { lines.append(loc) }

        let contact = [info.email, info.phone, info.web]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        if !contact.isEmpty { lines.append(contact) }

        for field in addons.customFields {
            let lbl = field.label.trimmingCharacters(in: .whitespacesAndNewlines)
            let val = field.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !lbl.isEmpty && !val.isEmpty {
                lines.append("\(lbl) : \(val)")
            }
        }

        let orderedSocials = SocialNetwork.allCases.filter { style.activeSocials.contains($0) }
        if !orderedSocials.isEmpty {
            let socLines = orderedSocials.compactMap { net -> String? in
                let raw = (style.socialURLs[net.rawValue] ?? net.defaultURL).trimmingCharacters(in: .whitespacesAndNewlines)
                return raw.isEmpty ? nil : "\(net.displayName) : \(raw)"
            }
            if !socLines.isEmpty { lines.append(socLines.joined(separator: " | ")) }
        }

        if addons.greenEnabled {
            let g = addons.greenText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !g.isEmpty { lines.append(""); lines.append(g) }
        }
        return lines.joined(separator: "\n")
    }

    /// Copie une signature nettoyée pour Gmail (format riche HTML+RTF+texte brut) et retourne le nombre de caractères HTML.
    @discardableResult
    static func copyForGmail(htmlFragment: String, plainFallback: String) -> Int {
        let optimized = buildGmailOptimizedHTML(htmlFragment)
        copyRichSignature(htmlFragment: optimized, plainFallback: plainFallback)
        return optimized.count
    }

    /// Exporte un paquet complet Microsoft Outlook : .htm (Word/MSO), .rtf et .txt dans un dossier dédié.
    @MainActor
    static func exportOutlookPack(htmlFragment: String, plainFallback: String, info: SignatureInfo, maxWidth: Int) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = L.t("top.save")
        guard panel.runModal() == .OK, let parent = panel.url else { return nil }

        let safeName = info.name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        let base = safeName.isEmpty ? "Signature" : safeName
        let folder = parent.appendingPathComponent("mSIGNS_Outlook_\(base)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let msoHTML = buildOutlookMSOHTML(htmlFragment: htmlFragment, maxWidth: maxWidth, title: info.name)
        try? Data(msoHTML.utf8).write(to: folder.appendingPathComponent("signature-outlook.htm"), options: .atomic)
        try? Data(plainFallback.utf8).write(to: folder.appendingPathComponent("signature-outlook.txt"), options: .atomic)

        if let htmlData = msoHTML.data(using: .utf8),
           let attr = try? NSAttributedString(
                data: htmlData,
                options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
                documentAttributes: nil
           ),
           let rtf = try? attr.data(from: NSRange(location: 0, length: attr.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]) {
            try? rtf.write(to: folder.appendingPathComponent("signature-outlook.rtf"), options: .atomic)
        }

        NSWorkspace.shared.activateFileViewerSelecting([folder])
        return folder
    }

    /// Exporte un fichier .html UTF-8 autonome (Thunderbird, Spark Mail, Webmails, Gmail).
    @MainActor
    static func exportStandaloneHTML(clientTag: String, htmlFragment: String, info: SignatureInfo) -> URL? {
        let safeTag = clientTag.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "", options: .regularExpression)
        let safeName = info.name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        let suffix = safeName.isEmpty ? "mSIGNS" : safeName

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "signature-\(safeTag.isEmpty ? "mail" : safeTag)-\(suffix).html"
        panel.allowedContentTypes = [.html]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let dest = panel.url else { return nil }

        let cleaned = buildGmailOptimizedHTML(htmlFragment)
        let fullDoc = "<!doctype html><html><head><meta charset=\"utf-8\"><title>\(SignatureRenderer.escapeHTML(info.name))</title></head><body style=\"margin:0;padding:0;\">\(cleaned)</body></html>"
        try? Data(fullDoc.utf8).write(to: dest, options: .atomic)
        NSWorkspace.shared.activateFileViewerSelecting([dest])
        return dest
    }

    /// Construit le contenu MIME d'un fichier .mailsignature au format natif Apple Mail macOS.
    /// Inclut les règles <style> dans le <body> (Apple Mail supprime <head> lors de l'insertion) afin de bloquer l'inversion Dark Mode sur les cartes sombres.
    static func buildAppleMailSignatureData(htmlFragment: String, messageIdUUID: String = UUID().uuidString) -> Data {
        let appleStyle = "<style type=\"text/css\">:root{color-scheme:light dark;supported-color-schemes:light dark;}.msigns-lock,.msigns-lock *{color-scheme:only light !important;-apple-color-filter:none !important;}</style>"
        let mime = "Content-Transfer-Encoding: 8bit\n"
            + "Content-Type: text/html;\n"
            + "\tcharset=utf-8\n"
            + "Message-Id: <\(messageIdUUID)>\n"
            + "Mime-Version: 1.0 (Mac OS X Mail)\n"
            + "\n"
            + "<html><head><meta charset=\"utf-8\"><meta name=\"color-scheme\" content=\"light dark\"><meta name=\"supported-color-schemes\" content=\"light dark\"></head>"
            + "<body style=\"margin:0;padding:0;\">\(appleStyle)\(htmlFragment)</body></html>\n"
        return Data(mime.utf8)
    }

    /// Enregistre ou met à jour une entrée dans AllSignatures.plist (sans jamais toucher aux autres signatures existantes).
    @discardableResult
    static func registerSignatureInPlist(plistURL: URL, uniqueId: String, displayName: String) -> Bool {
        var entries: [[String: Any]] = []
        if let existingData = try? Data(contentsOf: plistURL),
           let parsed = try? PropertyListSerialization.propertyList(from: existingData, options: [], format: nil) as? [[String: Any]] {
            entries = parsed
        }

        let newEntry: [String: Any] = [
            "SignatureIsRich": true,
            "SignatureName": displayName,
            "SignatureUniqueId": uniqueId
        ]

        // Si une signature mSIGNS porte déjà ce nom, on réutilise sa position (pas de doublon dans la liste).
        if let idx = entries.firstIndex(where: { ($0["SignatureName"] as? String) == displayName }) {
            let oldUUID = entries[idx]["SignatureUniqueId"] as? String
            entries[idx] = newEntry
            if let old = oldUUID, old != uniqueId {
                let oldFile = plistURL.deletingLastPathComponent().appendingPathComponent("\(old).mailsignature")
                try? FileManager.default.removeItem(at: oldFile)
            }
        } else {
            entries.append(newEntry)
        }

        guard let outData = try? PropertyListSerialization.data(fromPropertyList: entries, format: .xml, options: 0) else {
            return false
        }
        do {
            try outData.write(to: plistURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Découvre tous les dossiers Signatures actifs d'Apple Mail (iCloud Drive Mail + Local V*, tri numérique V10 > V9).
    static func discoverWritableAppleMailSignatureDirs() -> [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var dirs: [URL] = []

        // 1. Dossier iCloud Mail (prioritaire quand iCloud Drive synchronise les signatures Mail)
        let icloudData = home.appendingPathComponent("Library/Mobile Documents/com~apple~mail/Data")
        if let versions = try? fm.contentsOfDirectory(at: icloudData, includingPropertiesForKeys: nil) {
            let latest = versions
                .filter { $0.lastPathComponent.hasPrefix("V") }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedDescending }
                .first
            if let sigDir = latest?.appendingPathComponent("Signatures"), fm.isWritableFile(atPath: sigDir.path) {
                dirs.append(sigDir)
            }
        }

        // 2. Dossier local Apple Mail (~/Library/Mail/V*/MailData/Signatures)
        let mailRoot = home.appendingPathComponent("Library/Mail")
        if let versions = try? fm.contentsOfDirectory(at: mailRoot, includingPropertiesForKeys: nil) {
            let latest = versions
                .filter { $0.lastPathComponent.hasPrefix("V") }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedDescending }
                .first
            if let sigDir = latest?.appendingPathComponent("MailData/Signatures"), fm.isWritableFile(atPath: sigDir.path) {
                dirs.append(sigDir)
            }
        }

        return dirs
    }

    struct DefaultMailClientInfo: Equatable {
        let client: InstallClientGuide
        let displayName: String
    }

    /// Détecte le client de messagerie configuré par défaut sur macOS (via le gestionnaire d'URL mailto:).
    static func detectDefaultMailClient() -> DefaultMailClientInfo {
        guard let mailto = URL(string: "mailto:"),
              let appURL = NSWorkspace.shared.urlForApplication(toOpen: mailto) else {
            return DefaultMailClientInfo(client: .appleMail, displayName: "Apple Mail")
        }
        let bundle = Bundle(url: appURL)
        let bid = (bundle?.bundleIdentifier ?? "").lowercased()
        let rawName = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? appURL.deletingPathExtension().lastPathComponent

        if bid == "com.apple.mail" {
            return DefaultMailClientInfo(client: .appleMail, displayName: "Apple Mail")
        }
        if bid.contains("outlook") {
            return DefaultMailClientInfo(client: .outlook, displayName: "Outlook")
        }
        if bid.contains("thunderbird") {
            return DefaultMailClientInfo(client: .thunderbird, displayName: "Thunderbird")
        }
        if bid.contains("readdle") || bid.contains("spark") {
            return DefaultMailClientInfo(client: .spark, displayName: "Spark Mail")
        }
        if bid.contains("mimestream") {
            return DefaultMailClientInfo(client: .gmail, displayName: "Mimestream")
        }
        if bid.contains("safari") || bid.contains("chrome") || bid.contains("firefox") || bid.contains("brave") || bid.contains("arc") || bid.contains("edgemac") {
            return DefaultMailClientInfo(client: .webmail, displayName: rawName)
        }
        return DefaultMailClientInfo(client: .webmail, displayName: rawName.isEmpty ? "Apple Mail" : rawName)
    }

    enum AppleMailInstallOutcome {
        case installed(signatureName: String, relaunchedMail: Bool)
        case copiedOnly
        case exportedFile(URL)
        case cancelled
    }

    /// Installe réellement la signature dans Apple Mail (fichier <UUID>.mailsignature + enregistrement dans AllSignatures.plist local & iCloud).
    @MainActor
    static func installToAppleMail(htmlFragment: String, plainFallback: String, signatureName: String) -> AppleMailInstallOutcome {
        copyRichSignature(htmlFragment: htmlFragment, plainFallback: plainFallback)

        let cleanTitle = signatureName.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = cleanTitle.isEmpty ? "mSIGNS" : "mSIGNS — \(cleanTitle)"
        let sigDirs = discoverWritableAppleMailSignatureDirs()

        guard !sigDirs.isEmpty else {
            // Fallback sans accès disque ~/Library/Mail : enregistrement manuel + presse-papiers riche prêt pour ⌘V
            let data = buildAppleMailSignatureData(htmlFragment: htmlFragment)
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "mSIGNS.mailsignature"
            panel.canCreateDirectories = true
            guard panel.runModal() == .OK, let dest = panel.url else { return .copiedOnly }
            try? data.write(to: dest, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([dest])
            return .exportedFile(dest)
        }

        // Si Apple Mail est ouvert, il écrase AllSignatures.plist depuis la RAM : proposer de le fermer brièvement puis de le relancer.
        let runningMail = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail")
        var shouldRelaunchMail = false
        if !runningMail.isEmpty {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = L.t("inst.apple.alert.title")
            alert.informativeText = L.t("inst.apple.alert.body", displayName)
            alert.addButton(withTitle: L.t("inst.apple.alert.relaunch"))
            alert.addButton(withTitle: L.t("inst.apple.alert.copyonly"))
            let resp = alert.runModal()
            if resp == .alertSecondButtonReturn {
                return .copiedOnly
            }
            shouldRelaunchMail = true
            for app in runningMail { app.terminate() }
            let deadline = Date().addingTimeInterval(4.5)
            while Date() < deadline && !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty {
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.08))
            }
        }

        // Réutiliser l'UUID si une signature du même nom existe déjà dans le premier plist, sinon créer un nouvel UUID majuscule.
        var sigUUID = UUID().uuidString.uppercased()
        if let firstDir = sigDirs.first,
           let data = try? Data(contentsOf: firstDir.appendingPathComponent("AllSignatures.plist")),
           let entries = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [[String: Any]],
           let existing = entries.first(where: { ($0["SignatureName"] as? String) == displayName }),
           let existingUUID = existing["SignatureUniqueId"] as? String, !existingUUID.isEmpty {
            sigUUID = existingUUID
        }

        let mimeData = buildAppleMailSignatureData(htmlFragment: htmlFragment, messageIdUUID: UUID().uuidString.uppercased())
        var wroteAtLeastOne = false
        let fm = FileManager.default

        for dir in sigDirs {
            // Nettoyer les éventuels anciens fichiers orphelins mSIGNS-*.mailsignature (non indexés)
            if let existingFiles = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                for f in existingFiles where f.lastPathComponent.hasPrefix("mSIGNS-") && f.pathExtension == "mailsignature" {
                    try? fm.removeItem(at: f)
                }
            }

            let targetFile = dir.appendingPathComponent("\(sigUUID).mailsignature")
            let plistFile = dir.appendingPathComponent("AllSignatures.plist")
            do {
                try mimeData.write(to: targetFile, options: .atomic)
                if registerSignatureInPlist(plistURL: plistFile, uniqueId: sigUUID, displayName: displayName) {
                    wroteAtLeastOne = true
                }
            } catch {
                continue
            }
        }

        if shouldRelaunchMail {
            if let mailURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.mail") {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = true
                NSWorkspace.shared.openApplication(at: mailURL, configuration: cfg)
            }
        }

        if wroteAtLeastOne {
            return .installed(signatureName: displayName, relaunchedMail: shouldRelaunchMail)
        }
        return .copiedOnly
    }

    /// Exporte un dossier complet : signature.html, avatar-retina.png (cuit CoreGraphics), calligraphie-animee.gif (< 50 Ko).
    @MainActor
    static func exportCompleteBundle(
        htmlFragment: String,
        customImageData: Data?,
        visual: VisualConfig,
        motion: MotionConfig,
        style: StyleConfig,
        info: SignatureInfo,
        isDarkMail: Bool
    ) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = L.t("top.save")
        guard panel.runModal() == .OK, let parent = panel.url else { return nil }

        let safeName = info.name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        let folder = parent.appendingPathComponent("mSIGNS_\(safeName.isEmpty ? "Signature" : safeName)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let fullDoc = "<!doctype html><html><head><meta charset=\"utf-8\"><title>\(SignatureRenderer.escapeHTML(info.name))</title></head><body style=\"margin:16px;\">\(htmlFragment)</body></html>"
        try? Data(fullDoc.utf8).write(to: folder.appendingPathComponent("signature.html"), options: .atomic)
        try? buildAppleMailSignatureData(htmlFragment: htmlFragment).write(to: folder.appendingPathComponent("signature.mailsignature"), options: .atomic)

        if visual.type != .none,
           let png = ImageProcessor.bakeStyledVisualPNG(
                sourceImageData: customImageData,
                visual: visual,
                accentHex: style.colorHex,
                initials: SignatureRenderer.initials(of: info.name),
                isDarkMail: isDarkMail
           ) {
            try? png.write(to: folder.appendingPathComponent("visuel-retina.png"), options: .atomic)
        }

        if motion.enabled, style.signStyle != .none,
           let gif = ImageProcessor.generateCalligraphyGIF(
                accentHex: style.colorHex,
                brushStyle: style.signStyle,
                duration: motion.duration,
                loopInfinite: motion.loopInfinite
           ) {
            try? gif.write(to: folder.appendingPathComponent("calligraphie-animee.gif"), options: .atomic)
        }

        NSWorkspace.shared.activateFileViewerSelecting([folder])
        return folder
    }

    /// Exporte le Pack Photologo HD complet (4 fichiers : PNG Blanc 2400 px, PNG Noir 2400 px, PNG Or mat 2400 px + SVG vectoriel).
    @MainActor
    static func exportPhotologoPack(
        signaturePNG: Data,
        calligraphy: CalligraphyStudioConfig,
        photologo: PhotologoConfig,
        displayName: String
    ) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = L.t("top.save")
        guard panel.runModal() == .OK, let parent = panel.url else { return nil }

        let safeName = displayName.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        let folder = parent.appendingPathComponent("Photologo_\(safeName.isEmpty ? "mSIGNS" : safeName)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let variants: [(String, String)] = [
            ("photologo-blanc-2400px.png", "#ffffff"),
            ("photologo-noir-2400px.png", "#141418"),
            ("photologo-or-2400px.png", "#d4af6a")
        ]
        for (file, hex) in variants {
            if let png = CalligraphyEngine.renderPhotologoPNG(
                signaturePNG: signaturePNG,
                subtitle: photologo.subtitle,
                ornament: photologo.ornament,
                inkHex: hex,
                opacity: photologo.opacityPercent,
                targetWidthPx: 2400
            ) {
                try? png.write(to: folder.appendingPathComponent(file), options: .atomic)
            }
        }

        let svg = CalligraphyEngine.renderCalligraphySVG(
            text: displayName,
            font: calligraphy.font,
            flourish: calligraphy.flourish,
            sizePx: max(48, calligraphy.sizePx),
            angleDeg: calligraphy.angleDeg,
            inkHex: "#141418",
            subtitle: photologo.subtitle,
            ornament: photologo.ornament
        )
        try? Data(svg.utf8).write(to: folder.appendingPathComponent("photologo-vectoriel.svg"), options: .atomic)

        NSWorkspace.shared.activateFileViewerSelecting([folder])
        return folder
    }

    /// Mode Équipe CSV (Signature Hound) : décline le modèle actif pour chaque collaborateur d'un fichier CSV.
    @MainActor
    static func exportTeamCSVBatch(
        templateId: String,
        baseInfo: SignatureInfo,
        visual: VisualConfig,
        motion: MotionConfig,
        style: StyleConfig,
        addons: AddonsConfig,
        customImageDataURI: String?,
        isDarkMail: Bool
    ) -> (count: Int, folder: URL)? {
        let csvPanel = NSOpenPanel()
        csvPanel.allowedContentTypes = [.commaSeparatedText, .plainText]
        csvPanel.canChooseFiles = true
        csvPanel.canChooseDirectories = false
        guard csvPanel.runModal() == .OK, let csvURL = csvPanel.url else { return nil }
        guard let raw = (try? String(contentsOf: csvURL, encoding: .utf8)) ?? (try? String(contentsOf: csvURL, encoding: .isoLatin1)) else { return nil }

        let rows = parseCSVRows(raw)
        guard !rows.isEmpty else { return nil }

        let outPanel = NSOpenPanel()
        outPanel.canChooseFiles = false
        outPanel.canChooseDirectories = true
        outPanel.canCreateDirectories = true
        outPanel.prompt = L.t("top.save")
        guard outPanel.runModal() == .OK, let parent = outPanel.url else { return nil }

        let folder = parent.appendingPathComponent("mSIGNS_Team_\(Int(Date().timeIntervalSince1970))")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var created = 0
        for row in rows.prefix(200) {
            var member = baseInfo
            if let v = row["name"] ?? row["nom"], !v.isEmpty { member.name = v }
            if let v = row["role"] ?? row["poste"] ?? row["title"], !v.isEmpty { member.role = v }
            if let v = row["company"] ?? row["entreprise"], !v.isEmpty { member.company = v }
            if let v = row["address"] ?? row["adresse"], !v.isEmpty { member.address = v }
            if let v = row["city"] ?? row["ville"] ?? row["location"], !v.isEmpty { member.city = v }
            if let v = row["email"] ?? row["mail"], !v.isEmpty { member.email = v }
            if let v = row["phone"] ?? row["tel"] ?? row["telephone"], !v.isEmpty { member.phone = v }
            if let v = row["web"] ?? row["website"] ?? row["site"], !v.isEmpty { member.web = v }
            guard !member.name.isEmpty else { continue }

            let html = SignatureRenderer.renderSignatureFragment(
                templateId: templateId,
                info: member,
                visual: visual,
                motion: motion,
                style: style,
                customImageDataURI: customImageDataURI,
                isDarkMail: isDarkMail,
                outlookFrame1: false,
                addons: addons
            )
            let safe = member.name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
            let base = "\(safe)_\(created + 1)"
            let doc = "<!doctype html><html><head><meta charset=\"utf-8\"><title>\(SignatureRenderer.escapeHTML(member.name))</title></head><body style=\"margin:16px;\">\(html)</body></html>"
            try? Data(doc.utf8).write(to: folder.appendingPathComponent("\(base).html"), options: .atomic)
            try? buildAppleMailSignatureData(htmlFragment: html).write(to: folder.appendingPathComponent("\(base).mailsignature"), options: .atomic)
            created += 1
        }
        guard created > 0 else { return nil }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
        return (created, folder)
    }

    static func parseCSVRows(_ raw: String) -> [[String: String]] {
        let lines = raw.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard lines.count >= 2 else { return [] }
        let sep: Character = lines[0].contains(";") ? ";" : ","
        let headers = splitCSVLine(lines[0], separator: sep).map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
        var out: [[String: String]] = []
        for line in lines.dropFirst() {
            let cols = splitCSVLine(line, separator: sep)
            var dict: [String: String] = [:]
            for (i, h) in headers.enumerated() where i < cols.count {
                dict[h] = cols[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if !dict.values.allSatisfy(\.isEmpty) { out.append(dict) }
        }
        return out
    }

    private static func splitCSVLine(_ line: String, separator: Character) -> [String] {
        var result: [String] = []
        var cur = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == separator && !inQuotes {
                result.append(cur)
                cur = ""
            } else {
                cur.append(ch)
            }
        }
        result.append(cur)
        return result
    }
}

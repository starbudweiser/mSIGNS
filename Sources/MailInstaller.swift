// mSIGNS — Export presse-papiers riche, HTML inline, paquet Apple Mail (.mailsignature) et dossier HTML + GIF.
import AppKit
import Foundation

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

    /// Construit le contenu MIME d'un fichier .mailsignature compatible Apple Mail macOS.
    static func buildAppleMailSignatureData(htmlFragment: String) -> Data {
        let uuid = UUID().uuidString
        let mime = """
        Content-Transfer-Encoding: 8bit\r
        Content-Type: text/html; charset=utf-8\r
        Message-Id: <\(uuid)@msigns.local>\r
        Mime-Version: 1.0 (mSIGNS)\r
        \r
        <!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0;padding:0;">\(htmlFragment)</body></html>
        """
        return Data(mime.utf8)
    }

    /// Exporte un fichier .mailsignature dans un dossier choisi (ou dossier Signatures Apple Mail si accessible) et copie aussi en riche.
    @MainActor
    static func installToAppleMail(htmlFragment: String, plainFallback: String) -> URL? {
        copyRichSignature(htmlFragment: htmlFragment, plainFallback: plainFallback)
        let data = buildAppleMailSignatureData(htmlFragment: htmlFragment)

        // Essaie le dossier Signatures d'Apple Mail s'il est accessible en écriture, sinon demande où enregistrer.
        let fm = FileManager.default
        let mailRoot = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mail")
        if let versions = try? fm.contentsOfDirectory(at: mailRoot, includingPropertiesForKeys: nil) {
            let latest = versions.filter { $0.lastPathComponent.hasPrefix("V") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.first
            if let sigDir = latest?.appendingPathComponent("MailData/Signatures"), fm.isWritableFile(atPath: sigDir.path) {
                let target = sigDir.appendingPathComponent("mSIGNS-\(UUID().uuidString.prefix(8)).mailsignature")
                if (try? data.write(to: target, options: .atomic)) != nil {
                    NSWorkspace.shared.activateFileViewerSelecting([target])
                    return target
                }
            }
        }

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "mSIGNS.mailsignature"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let dest = panel.url else { return nil }
        try? data.write(to: dest, options: .atomic)
        NSWorkspace.shared.activateFileViewerSelecting([dest])
        return dest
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

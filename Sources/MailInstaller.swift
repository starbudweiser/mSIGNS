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
}

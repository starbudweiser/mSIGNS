// mSIGNS — Importateur local multi-sources en lecture seule : Apple Mail (.mailsignature),
// mails envoyés (.emlx / .eml / .mbox), Contacts macOS / vCard (.vcf) et HTML / presse-papiers.
import AppKit
import Contacts
import Foundation

enum SourceImporter {
    private static let maxFileBytes = 2 * 1024 * 1024 // Sécurité : ne jamais charger un fichier > 2 Mo en mémoire
    private static let urlRegex = try? NSRegularExpression(pattern: "https?://[^\\s\"'<>()]+", options: .caseInsensitive)
    private static let emailRegex = try? NSRegularExpression(pattern: "[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}", options: .caseInsensitive)
    private static let phoneRegex = try? NSRegularExpression(pattern: "(?:\\+\\d{1,3}[\\s.-]?)?(?:\\(?0\\)?\\s?)?\\d(?:[\\s.-]?\\d){7,12}")
    private static let domainRegex = try? NSRegularExpression(pattern: "\\b(?:www\\.)?[a-z0-9-]+\\.(?:fr|com|io|dev|co|org|net|design|studio|eu|ch|be|ca)\\b", options: .caseInsensitive)

    static func scan(source: ImportSourceKind) -> [DetectedImportItem] {
        switch source {
        case .appleMail: return scanAppleMailSignatures()
        case .sentEmails: return scanSentEmails()
        case .contacts: return scanContactsMeCard()
        case .clipboardHTML: return scanClipboard()
        }
    }

    // MARK: - 1. Signatures Apple Mail (~/Library/Mail/V*/MailData/Signatures/*.mailsignature)

    static func scanAppleMailSignatures() -> [DetectedImportItem] {
        let fm = FileManager.default
        let mailRoot = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mail")
        guard let versions = try? fm.contentsOfDirectory(at: mailRoot, includingPropertiesForKeys: nil) else { return [] }

        var results: [DetectedImportItem] = []
        let sigDirs = versions
            .filter { $0.lastPathComponent.hasPrefix("V") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .map { $0.appendingPathComponent("MailData/Signatures") }

        for dir in sigDirs {
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else { continue }
            for url in files where url.pathExtension.lowercased() == "mailsignature" {
                guard results.count < 25 else { break }
                if let item = parseMailSignatureFile(url: url) {
                    results.append(item)
                }
            }
        }
        return results
    }

    static func parseMailSignatureFile(url: URL) -> DetectedImportItem? {
        guard let raw = safeReadText(url: url) else { return nil }
        let body = stripMIMEHeaders(raw)
        let (info, socials, count) = extractInfo(fromHTMLOrText: body, origin: "Apple Mail")
        guard count > 0 else { return nil }
        let label = info.name.isEmpty ? url.deletingPathExtension().lastPathComponent : info.name
        return DetectedImportItem(
            source: .appleMail,
            title: "Apple Mail — \(label)",
            meta: url.path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"),
            badge: L.t("imp.fields", count),
            extracted: info,
            detectedSocials: socials
        )
    }

    // MARK: - 2. Mails envoyés (boîtes Sent Apple Mail .emlx + import fichier .emlx/.eml/.mbox)

    static func scanSentEmails() -> [DetectedImportItem] {
        let fm = FileManager.default
        let mailRoot = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mail")
        guard let enumerator = fm.enumerator(
            at: mailRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var candidateFiles: [(URL, Date)] = []
        while let url = enumerator.nextObject() as? URL {
            let name = url.lastPathComponent.lowercased()
            if name.hasSuffix(".mbox") && !(name.contains("sent") || name.contains("envoy")) {
                enumerator.skipDescendants()
                continue
            }
            if url.pathExtension.lowercased() == "emlx" {
                let lowerPath = url.path.lowercased()
                if lowerPath.contains("sent") || lowerPath.contains("envoy") {
                    let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    candidateFiles.append((url, mod))
                    if candidateFiles.count >= 60 { break }
                }
            }
        }

        candidateFiles.sort { $0.1 > $1.1 }
        var seenEmails = Set<String>()
        var results: [DetectedImportItem] = []

        for (url, _) in candidateFiles.prefix(20) {
            if let item = parseEmailMessageFile(url: url) {
                let dedupKey = "\(item.extracted.name.lowercased())|\(item.extracted.email.lowercased())|\(item.extracted.phone)"
                if !seenEmails.contains(dedupKey) {
                    seenEmails.insert(dedupKey)
                    results.append(item)
                }
            }
            if results.count >= 10 { break }
        }
        return results
    }

    static func parseEmailMessageFile(url: URL) -> DetectedImportItem? {
        guard let raw = safeReadText(url: url) else { return nil }
        let subject = extractHeader("Subject", from: raw) ?? url.lastPathComponent
        let body = stripMIMEHeaders(raw)
        let signatureZone = isolateSignatureTail(from: body)
        let (info, socials, count) = extractInfo(fromHTMLOrText: signatureZone, origin: L.t("imp.src.sentEmails"))
        guard count >= 2 else { return nil }
        let confidence = min(98, 52 + count * 9)
        return DetectedImportItem(
            source: .sentEmails,
            title: subject.isEmpty ? url.lastPathComponent : subject,
            meta: url.lastPathComponent,
            badge: L.t("imp.confidence", confidence),
            extracted: info,
            detectedSocials: socials
        )
    }

    // MARK: - 3. Contacts macOS & vCard (.vcf)

    static func scanContactsMeCard() -> [DetectedImportItem] {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        guard status == .authorized else { return [] }
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor
        ]
        var items: [DetectedImportItem] = []
        let req = CNContactFetchRequest(keysToFetch: keys)
        try? store.enumerateContacts(with: req) { contact, stop in
            let fullName = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
            guard !fullName.isEmpty, let mail = contact.emailAddresses.first?.value as String? else { return }
            var info = SignatureInfo()
            info.name = fullName
            info.role = contact.jobTitle
            info.company = contact.organizationName
            info.email = mail
            info.phone = contact.phoneNumbers.first?.value.stringValue ?? ""
            info.web = (contact.urlAddresses.first?.value as String? ?? "").replacingOccurrences(of: "https://", with: "")
            if let addr = contact.postalAddresses.first?.value {
                info.city = [addr.city, addr.country].filter { !$0.isEmpty }.joined(separator: ", ")
            }
            info.originLabel = "Contacts macOS"
            let count = filledFieldCount(info)
            items.append(DetectedImportItem(
                source: .contacts,
                title: fullName,
                meta: [info.company, info.email].filter { !$0.isEmpty }.joined(separator: " · "),
                badge: L.t("imp.fields", count),
                extracted: info,
                detectedSocials: [:]
            ))
            if items.count >= 8 { stop.pointee = true }
        }
        return items
    }

    static func parseVCardFile(url: URL) -> DetectedImportItem? {
        guard let raw = safeReadText(url: url) else { return nil }
        return parseVCardString(raw, titleFallback: url.lastPathComponent)
    }

    static func parseVCardString(_ raw: String, titleFallback: String = "vCard") -> DetectedImportItem? {
        var info = SignatureInfo()
        info.name = ""; info.role = ""; info.company = ""; info.email = ""; info.phone = ""; info.web = ""; info.city = ""; info.tagline = ""
        info.originLabel = "vCard"
        var socials: [SocialNetwork: String] = [:]
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let key = trimmed[..<colon].uppercased()
            let val = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if key == "FN" { info.name = val }
            else if key == "TITLE" { info.role = val }
            else if key == "ORG" { info.company = val.replacingOccurrences(of: ";", with: " ").trimmingCharacters(in: .whitespaces) }
            else if key.hasPrefix("EMAIL"), info.email.isEmpty { info.email = val }
            else if key.hasPrefix("TEL"), info.phone.isEmpty { info.phone = val }
            else if key.hasPrefix("URL") {
                let lower = val.lowercased()
                if lower.contains("linkedin.com") { socials[.linkedin] = val }
                else if lower.contains("github.com") { socials[.github] = val }
                else if lower.contains("instagram.com") { socials[.instagram] = val }
                else if lower.contains("flickr.com") { socials[.flickr] = val }
                else if lower.contains("youtube.com") || lower.contains("youtu.be") { socials[.youtube] = val }
                else if lower.contains("x.com/") || lower.contains("twitter.com") { socials[.x] = val }
                else if info.web.isEmpty { info.web = val.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "") }
            }
            else if key.hasPrefix("ADR"), info.city.isEmpty {
                let parts = val.components(separatedBy: ";")
                if parts.count >= 4 { info.city = [parts[3], parts.count >= 7 ? parts[6] : ""].filter { !$0.isEmpty }.joined(separator: ", ") }
            }
        }
        let count = filledFieldCount(info)
        guard count > 0 else { return nil }
        return DetectedImportItem(
            source: .contacts,
            title: info.name.isEmpty ? titleFallback : info.name,
            meta: [info.company, info.email].filter { !$0.isEmpty }.joined(separator: " · "),
            badge: "vCard · \(L.t("imp.fields", count))",
            extracted: info,
            detectedSocials: socials
        )
    }

    // MARK: - 4. Presse-papiers / Fichier HTML

    static func scanClipboard() -> [DetectedImportItem] {
        let pb = NSPasteboard.general
        let raw = pb.string(forType: .html) ?? pb.string(forType: .string) ?? ""
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        let (info, socials, count) = extractInfo(fromHTMLOrText: raw, origin: "Presse-papiers")
        guard count > 0 else { return [] }
        return [
            DetectedImportItem(
                source: .clipboardHTML,
                title: info.name.isEmpty ? "Presse-papiers" : info.name,
                meta: [info.email, info.phone, info.web].filter { !$0.isEmpty }.joined(separator: " · "),
                badge: L.t("imp.fields", count),
                extracted: info,
                detectedSocials: socials
            )
        ]
    }

    static func parseAnyFile(url: URL) -> DetectedImportItem? {
        let ext = url.pathExtension.lowercased()
        if ext == "vcf" { return parseVCardFile(url: url) }
        if ext == "mailsignature" { return parseMailSignatureFile(url: url) }
        if ext == "emlx" || ext == "eml" || ext == "mbox" { return parseEmailMessageFile(url: url) }
        guard let raw = safeReadText(url: url) else { return nil }
        let (info, socials, count) = extractInfo(fromHTMLOrText: raw, origin: url.lastPathComponent)
        guard count > 0 else { return nil }
        return DetectedImportItem(
            source: .clipboardHTML,
            title: info.name.isEmpty ? url.lastPathComponent : info.name,
            meta: url.lastPathComponent,
            badge: L.t("imp.fields", count),
            extracted: info,
            detectedSocials: socials
        )
    }

    // MARK: - Extracteur heuristique pur (testable en isolation)

    static func extractInfo(fromHTMLOrText input: String, origin: String) -> (SignatureInfo, [SocialNetwork: String], Int) {
        let decoded = decodeQuotedPrintable(input)
        var socials: [SocialNetwork: String] = [:]

        // Détection des liens sociaux dans le HTML ou le texte brut (regex précompilées)
        let nsRaw = decoded as NSString
        var nonSocialWeb: String?
        if let matches = urlRegex?.matches(in: decoded, range: NSRange(location: 0, length: nsRaw.length)) {
            for m in matches {
                let u = nsRaw.substring(with: m.range).trimmingCharacters(in: CharacterSet(charactersIn: ".,;"))
                let lower = u.lowercased()
                if lower.contains("linkedin.com") { socials[.linkedin] = u }
                else if lower.contains("github.com") { socials[.github] = u }
                else if lower.contains("instagram.com") { socials[.instagram] = u }
                else if lower.contains("flickr.com") { socials[.flickr] = u }
                else if lower.contains("youtube.com") || lower.contains("youtu.be") { socials[.youtube] = u }
                else if lower.contains("x.com/") || lower.contains("twitter.com") { socials[.x] = u }
                else if lower.contains("behance.net") || lower.contains("dribbble.com") { socials[.portfolio] = u }
                else if nonSocialWeb == nil && !lower.contains("w3.org") && !lower.contains("schema.org") {
                    nonSocialWeb = u.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
                }
            }
        }

        let plain = htmlToLines(decoded)
        var info = SignatureInfo()
        info.name = ""; info.role = ""; info.company = ""; info.email = ""; info.phone = ""; info.web = ""; info.city = ""; info.tagline = ""
        info.originLabel = origin

        var textLines: [String] = []
        for line in plain {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, clean.count <= 140 else { continue }
            let ns = clean as NSString
            let range = NSRange(location: 0, length: ns.length)

            if info.email.isEmpty, let m = emailRegex?.firstMatch(in: clean, range: range) {
                info.email = ns.substring(with: m.range)
            }
            if info.phone.isEmpty, let m = phoneRegex?.firstMatch(in: clean, range: range) {
                info.phone = ns.substring(with: m.range).trimmingCharacters(in: .whitespaces)
            }
            if info.web.isEmpty, let m = domainRegex?.firstMatch(in: clean, range: range) {
                let dom = ns.substring(with: m.range)
                if !clean.contains("@\(dom)") && !dom.contains("linkedin.") && !dom.contains("github.") && !dom.contains("instagram.") && !dom.contains("flickr.") {
                    info.web = dom
                }
            }

            let isContactOnly = clean.contains("@") || clean.lowercased().hasPrefix("http") || clean.lowercased().hasPrefix("www.") || clean.lowercased().hasPrefix("tel")
            if !isContactOnly {
                textLines.append(clean)
            }
        }

        if info.web.isEmpty, let w = nonSocialWeb { info.web = w }

        if let first = textLines.first { info.name = first }
        if textLines.count >= 2 {
            let second = textLines[1]
            let separators = [" — ", " - ", " | ", " · ", " / "]
            if let sep = separators.first(where: { second.contains($0) }) {
                let parts = second.components(separatedBy: sep)
                info.role = parts[0].trimmingCharacters(in: .whitespaces)
                info.company = parts.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespaces)
            } else {
                info.role = second
            }
        }
        if info.company.isEmpty, textLines.count >= 3 {
            info.company = textLines[2]
        }
        if textLines.count >= 4 {
            info.city = textLines[3]
        }

        return (info, socials, filledFieldCount(info))
    }

    static func isolateSignatureTail(from body: String) -> String {
        let lines = htmlToLines(decodeQuotedPrintable(body))
        guard !lines.isEmpty else { return body }
        let markers = ["--", "-- ", "cordialement", "bien cordialement", "bien à vous", "best regards", "kind regards", "sincerely", "saludos", "cordiali saluti"]
        for idx in stride(from: lines.count - 1, through: max(0, lines.count - 22), by: -1) {
            let l = lines[idx].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if markers.contains(where: { l == $0 || l.hasPrefix($0 + ",") }) {
                let tail = lines[(idx + 1)...].prefix(12).joined(separator: "\n")
                if !tail.isEmpty { return tail }
            }
        }
        return lines.suffix(10).joined(separator: "\n")
    }

    // MARK: - Helpers internes

    private static func safeReadText(url: URL) -> String? {
        // Sécurité : refuser les liens symboliques, fichiers spéciaux (FIFO/sockets) et fichiers > 2 Mo
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              (attrs[.type] as? FileAttributeType) == .typeRegular,
              let sz = attrs[.size] as? NSNumber, sz.intValue > 0, sz.intValue <= maxFileBytes,
              let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: maxFileBytes), !data.isEmpty else { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    private static func stripMIMEHeaders(_ raw: String) -> String {
        if let range = raw.range(of: "\r\n\r\n") { return String(raw[range.upperBound...]) }
        if let range = raw.range(of: "\n\n") { return String(raw[range.upperBound...]) }
        return raw
    }

    private static func extractHeader(_ name: String, from raw: String) -> String? {
        let prefix = name.lowercased() + ":"
        for line in raw.components(separatedBy: .newlines).prefix(40) {
            if line.lowercased().hasPrefix(prefix) {
                return String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    private static func decodeQuotedPrintable(_ s: String) -> String {
        guard s.contains("=3D") || s.contains("=\r\n") || s.contains("=\n") else { return s }
        let joined = s.replacingOccurrences(of: "=\r\n", with: "").replacingOccurrences(of: "=\n", with: "")
        var bytes: [UInt8] = []
        bytes.reserveCapacity(joined.utf8.count)
        let chars = Array(joined.utf8)
        var i = 0
        while i < chars.count {
            if chars[i] == 61, i + 2 < chars.count, // '='
               let hex = String(bytes: [chars[i + 1], chars[i + 2]], encoding: .ascii),
               let val = UInt8(hex, radix: 16) {
                bytes.append(val)
                i += 3
            } else {
                bytes.append(chars[i])
                i += 1
            }
        }
        return String(bytes: bytes, encoding: .utf8) ?? joined
    }

    private static func htmlToLines(_ input: String) -> [String] {
        var text = input
        text = text.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</\\1>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?i)<(br|/p|/div|/tr|/li)[^>]*>", with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&middot;", with: "·")
            .replacingOccurrences(of: "&bull;", with: "•")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
        return text
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func filledFieldCount(_ info: SignatureInfo) -> Int {
        [info.name, info.role, info.company, info.email, info.phone, info.web, info.city, info.tagline]
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .count
    }
}

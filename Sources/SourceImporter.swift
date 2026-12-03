// mSIGNS — Importateur local multi-sources en lecture seule : Apple Mail (.mailsignature + iCloud Mail),
// mails envoyés (.emlx / .eml / .mbox), Contacts macOS (demande de permission native) / vCard (.vcf) et HTML / presse-papiers.
import AppKit
import Contacts
import Foundation

enum ImportPermissionIssue: Equatable {
    case fullDiskAccess
    case contacts

    var systemSettingsURL: URL? {
        switch self {
        case .fullDiskAccess:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
        case .contacts:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts")
        }
    }
}

struct ImportScanResult {
    var items: [DetectedImportItem]
    var permissionIssue: ImportPermissionIssue?
}

enum SourceImporter {
    private static let maxFileBytes = 4 * 1024 * 1024 // Sécurité : ne jamais charger un fichier > 4 Mo en mémoire
    private static let urlRegex = try? NSRegularExpression(pattern: "https?://[^\\s\"'<>()]+", options: .caseInsensitive)
    private static let emailRegex = try? NSRegularExpression(pattern: "[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}", options: .caseInsensitive)
    private static let phoneRegex = try? NSRegularExpression(pattern: "(?:\\+\\d{1,3}[\\s.-]?)?(?:\\(?0\\)?\\s?)?\\d(?:[\\s.-]?\\d){7,12}")
    private static let domainRegex = try? NSRegularExpression(pattern: "\\b(?:www\\.)?[a-z0-9-]+\\.(?:fr|com|io|dev|co|org|net|design|studio|eu|ch|be|ca|it|es|de|uk|ai|app)\\b", options: .caseInsensitive)

    static func scan(source: ImportSourceKind) -> ImportScanResult {
        switch source {
        case .appleMail: return scanAppleMailSignatures()
        case .sentEmails: return scanSentEmails()
        case .contacts: return scanContacts()
        case .clipboardHTML: return ImportScanResult(items: scanClipboard(), permissionIssue: nil)
        }
    }

    // MARK: - 1. Signatures Apple Mail (local + iCloud Mail + repli AppleScript si Mail ouvert)

    static func scanAppleMailSignatures() -> ImportScanResult {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var results: [DetectedImportItem] = []
        var seenFiles = Set<String>()
        var mailDiskBlocked = false

        // 1a. Dossier local ~/Library/Mail/V*/MailData/Signatures
        let mailRoot = home.appendingPathComponent("Library/Mail")
        do {
            let versions = try fm.contentsOfDirectory(at: mailRoot, includingPropertiesForKeys: nil)
            let sigDirs = versions
                .filter { $0.lastPathComponent.hasPrefix("V") }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
                .map { $0.appendingPathComponent("MailData/Signatures") }
            for dir in sigDirs {
                collectSignatures(in: dir, into: &results, seen: &seenFiles)
            }
        } catch let err as NSError {
            if isPermissionDenied(err) { mailDiskBlocked = true }
        }

        // 1b. Dossier iCloud Mail ~/Library/Mobile Documents/com~apple~mail/Data/V*/Signatures
        let icloudMailData = home.appendingPathComponent("Library/Mobile Documents/com~apple~mail/Data")
        if let versions = try? fm.contentsOfDirectory(at: icloudMailData, includingPropertiesForKeys: nil) {
            let sigDirs = versions
                .filter { $0.lastPathComponent.hasPrefix("V") }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
                .map { $0.appendingPathComponent("Signatures") }
            for dir in sigDirs {
                collectSignatures(in: dir, into: &results, seen: &seenFiles)
            }
        }

        // 1c. Si le disque Mail est protégé par TCC et Apple Mail est lancé, lecture via AppleScript (lecture seule)
        if results.isEmpty && isMailAppRunning() {
            let scripted = queryRunningAppleMail()
            results.append(contentsOf: scripted)
        }

        let issue: ImportPermissionIssue? = (results.isEmpty && mailDiskBlocked) ? .fullDiskAccess : nil
        return ImportScanResult(items: results, permissionIssue: issue)
    }

    private static func collectSignatures(in dir: URL, into results: inout [DetectedImportItem], seen: inout Set<String>) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else { return }
        let nameMap = loadSignatureNameMap(in: dir)
        for url in files where url.pathExtension.lowercased() == "mailsignature" {
            guard results.count < 30 else { break }
            let idKey = url.deletingPathExtension().lastPathComponent
            guard !seen.contains(idKey) else { continue }
            if let item = parseMailSignatureFile(url: url, preferredTitle: nameMap[idKey]) {
                seen.insert(idKey)
                results.append(item)
            }
        }
    }

    private static func loadSignatureNameMap(in dir: URL) -> [String: String] {
        let plistURL = dir.appendingPathComponent("AllSignatures.plist")
        guard let data = try? Data(contentsOf: plistURL),
              let arr = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] else {
            return [:]
        }
        var map: [String: String] = [:]
        for entry in arr {
            if let uid = entry["SignatureUniqueId"] as? String,
               let name = entry["SignatureName"] as? String, !name.isEmpty {
                map[uid] = name
            }
        }
        return map
    }

    static func parseMailSignatureFile(url: URL, preferredTitle: String? = nil) -> DetectedImportItem? {
        guard let raw = safeReadText(url: url) else { return nil }
        let body = extractReadableBody(fromMIME: raw)
        let (info, socials, count) = extractInfo(fromHTMLOrText: body, origin: "Apple Mail")
        guard count > 0 else { return nil }
        let label = preferredTitle ?? (info.name.isEmpty ? url.deletingPathExtension().lastPathComponent : info.name)
        return DetectedImportItem(
            source: .appleMail,
            title: "Apple Mail — \(label)",
            meta: [info.email, info.company, url.lastPathComponent].filter { !$0.isEmpty }.prefix(2).joined(separator: " · "),
            badge: L.t("imp.fields", count),
            extracted: info,
            detectedSocials: socials
        )
    }

    private static func isMailAppRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty
    }

    private static func queryRunningAppleMail() -> [DetectedImportItem] {
        // Lecture seule : noms/contenus des signatures et comptes déjà ouverts dans Mail.app
        let scriptSrc = """
        tell application "Mail"
            set outList to {}
            try
                repeat with s in signatures
                    set end of outList to ("SIG||" & (name of s) & "||" & (content of s))
                end repeat
            end try
            try
                repeat with a in accounts
                    set fn to ""
                    try
                        set fn to full name of a
                    end try
                    set ems to email addresses of a
                    if (count of ems) > 0 then
                        set end of outList to ("ACC||" & fn & "||" & (item 1 of ems))
                    end if
                end repeat
            end try
            return outList
        end tell
        """
        var items: [DetectedImportItem] = []
        var errDict: NSDictionary?
        guard let script = NSAppleScript(source: scriptSrc) else { return [] }
        let res = script.executeAndReturnError(&errDict)
        guard errDict == nil, res.numberOfItems > 0 else { return [] }
        for idx in 1...res.numberOfItems {
            guard let row = res.atIndex(idx)?.stringValue else { continue }
            let parts = row.components(separatedBy: "||")
            guard parts.count >= 3 else { continue }
            if parts[0] == "SIG" {
                let sigName = parts[1]
                let content = parts.dropFirst(2).joined(separator: "||")
                let (info, socials, count) = extractInfo(fromHTMLOrText: content, origin: "Apple Mail")
                if count > 0 {
                    items.append(DetectedImportItem(
                        source: .appleMail,
                        title: "Apple Mail — \(sigName)",
                        meta: [info.name, info.email].filter { !$0.isEmpty }.joined(separator: " · "),
                        badge: L.t("imp.fields", count),
                        extracted: info,
                        detectedSocials: socials
                    ))
                }
            } else if parts[0] == "ACC" {
                let fullName = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                let email = parts[2].trimmingCharacters(in: .whitespacesAndNewlines)
                guard !email.isEmpty else { continue }
                var info = SignatureInfo()
                info.name = fullName; info.role = ""; info.company = ""; info.email = email
                info.phone = ""; info.web = ""; info.city = ""; info.tagline = ""
                info.originLabel = "Apple Mail"
                let count = filledFieldCount(info)
                items.append(DetectedImportItem(
                    source: .appleMail,
                    title: fullName.isEmpty ? email : fullName,
                    meta: email,
                    badge: L.t("imp.fields", count),
                    extracted: info,
                    detectedSocials: [:]
                ))
            }
        }
        return items
    }

    // MARK: - 2. Mails envoyés (boîtes Sent Apple Mail .emlx + import fichier .emlx/.eml/.mbox)

    static func scanSentEmails() -> ImportScanResult {
        let fm = FileManager.default
        let mailRoot = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mail")

        do {
            _ = try fm.contentsOfDirectory(at: mailRoot, includingPropertiesForKeys: nil)
        } catch let err as NSError {
            if isPermissionDenied(err) {
                return ImportScanResult(items: [], permissionIssue: .fullDiskAccess)
            }
            return ImportScanResult(items: [], permissionIssue: nil)
        }

        guard let enumerator = fm.enumerator(
            at: mailRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ImportScanResult(items: [], permissionIssue: nil)
        }

        let skipFolders = ["trash", "junk", "spam", "draft", "deleted", "corbeille", "indésirable", "indesirable", "brouillon", "archive"]
        let sentMarkers = ["sent", "envoy", "enviados", "inviata"]

        var candidateFiles: [(URL, Date)] = []
        while let url = enumerator.nextObject() as? URL {
            let name = url.lastPathComponent.lowercased()
            // Ne jamais ignorer les dossiers conteneurs comme [Gmail].mbox ; ignorer uniquement les boîtes inutiles
            if name.hasSuffix(".mbox"), skipFolders.contains(where: { name.contains($0) }) {
                enumerator.skipDescendants()
                continue
            }
            if url.pathExtension.lowercased() == "emlx" {
                let lowerPath = url.path.lowercased()
                if sentMarkers.contains(where: { lowerPath.contains($0) }) {
                    let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    candidateFiles.append((url, mod))
                    if candidateFiles.count >= 80 { break }
                }
            }
        }

        candidateFiles.sort { $0.1 > $1.1 }
        var seenKeys = Set<String>()
        var results: [DetectedImportItem] = []

        for (url, _) in candidateFiles.prefix(30) {
            if let item = parseEmailMessageFile(url: url) {
                let dedupKey = "\(item.extracted.name.lowercased())|\(item.extracted.email.lowercased())|\(item.extracted.phone)"
                if !seenKeys.contains(dedupKey) {
                    seenKeys.insert(dedupKey)
                    results.append(item)
                }
            }
            if results.count >= 12 { break }
        }
        return ImportScanResult(items: results, permissionIssue: nil)
    }

    static func parseEmailMessageFile(url: URL) -> DetectedImportItem? {
        guard let raw = safeReadText(url: url) else { return nil }
        return parseEmailMessageString(raw, fallbackTitle: url.lastPathComponent)
    }

    static func parseEmailMessageString(_ raw: String, fallbackTitle: String) -> DetectedImportItem? {
        let subject = decodeRFC2047(extractHeader("Subject", from: raw) ?? "")
        let fromHeader = decodeRFC2047(extractHeader("From", from: raw) ?? "")
        let body = extractReadableBody(fromMIME: raw)
        let signatureZone = isolateSignatureTail(from: body)
        var (info, socials, count) = extractInfo(fromHTMLOrText: signatureZone, origin: L.t("imp.src.sentEmails"))

        // Compléter le nom et l'e-mail depuis l'en-tête From: si la signature ne les répète pas
        if !fromHeader.isEmpty {
            let (fromName, fromEmail) = parseFromHeader(fromHeader)
            if info.email.isEmpty, let fe = fromEmail { info.email = fe }
            if info.name.isEmpty, let fn = fromName { info.name = fn }
            count = filledFieldCount(info)
        }

        guard count >= 2 else { return nil }
        let confidence = min(98, 52 + count * 9)
        let displayTitle = !info.name.isEmpty ? info.name : (subject.isEmpty ? fallbackTitle : subject)
        let meta = [info.email, subject.isEmpty ? fallbackTitle : subject].filter { !$0.isEmpty }.joined(separator: " · ")
        return DetectedImportItem(
            source: .sentEmails,
            title: displayTitle,
            meta: meta,
            badge: L.t("imp.confidence", confidence),
            extracted: info,
            detectedSocials: socials
        )
    }

    static func parseMboxFile(url: URL) -> [DetectedImportItem] {
        guard let raw = safeReadText(url: url) else { return [] }
        let chunks = raw.components(separatedBy: "\nFrom ")
        var results: [DetectedImportItem] = []
        var seen = Set<String>()
        for chunk in chunks.suffix(25).reversed() {
            if let item = parseEmailMessageString(chunk, fallbackTitle: url.lastPathComponent) {
                let key = "\(item.extracted.name.lowercased())|\(item.extracted.email.lowercased())"
                if !seen.contains(key) {
                    seen.insert(key)
                    results.append(item)
                }
            }
            if results.count >= 10 { break }
        }
        return results
    }

    // MARK: - 3. Contacts macOS (demande de permission native) & vCard (.vcf)

    static func scanContacts() -> ImportScanResult {
        let store = CNContactStore()
        var status = CNContactStore.authorizationStatus(for: .contacts)

        // Demander explicitement l'autorisation système macOS si jamais encore demandée
        if status == .notDetermined {
            let sema = DispatchSemaphore(value: 0)
            store.requestAccess(for: .contacts) { _, _ in
                sema.signal()
            }
            _ = sema.wait(timeout: .now() + 25)
            status = CNContactStore.authorizationStatus(for: .contacts)
        }

        guard status == .authorized else {
            return ImportScanResult(items: [], permissionIssue: .contacts)
        }

        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactSocialProfilesKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor
        ]

        let meFullName = NSFullUserName().lowercased()
        let meUserName = NSUserName().lowercased()
        var myCards: [DetectedImportItem] = []
        var otherCards: [DetectedImportItem] = []

        let req = CNContactFetchRequest(keysToFetch: keys)
        try? store.enumerateContacts(with: req) { contact, stop in
            let fullName = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
            let mail = (contact.emailAddresses.first?.value as String?) ?? ""
            let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
            guard !fullName.isEmpty, (!mail.isEmpty || !phone.isEmpty || !contact.organizationName.isEmpty) else { return }

            var info = SignatureInfo()
            info.name = fullName
            info.role = contact.jobTitle
            info.company = contact.organizationName
            info.email = mail
            info.phone = phone
            info.web = ""
            info.city = ""
            info.tagline = ""
            info.originLabel = "Contacts macOS"

            var socials: [SocialNetwork: String] = [:]
            for labeledURL in contact.urlAddresses {
                let u = labeledURL.value as String
                if !classifySocialURL(u, into: &socials), info.web.isEmpty {
                    info.web = u.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
                }
            }
            for sp in contact.socialProfiles {
                let u = sp.value.urlString
                if !u.isEmpty { _ = classifySocialURL(u, into: &socials) }
            }
            if let addr = contact.postalAddresses.first?.value {
                info.address = addr.street.replacingOccurrences(of: "\n", with: ", ").trimmingCharacters(in: .whitespacesAndNewlines)
                info.city = [addr.postalCode, addr.city, addr.country].filter { !$0.isEmpty }.joined(separator: " ")
            }

            let count = filledFieldCount(info)
            let lowerName = fullName.lowercased()
            let isLikelyMe = (!meFullName.isEmpty && lowerName == meFullName)
                || (!meUserName.isEmpty && (lowerName.contains(meUserName) || mail.lowercased().contains(meUserName)))

            let item = DetectedImportItem(
                source: .contacts,
                title: fullName,
                meta: [info.company, info.email, info.phone].filter { !$0.isEmpty }.prefix(2).joined(separator: " · "),
                badge: isLikelyMe ? L.t("imp.me.badge") : L.t("imp.fields", count),
                extracted: info,
                detectedSocials: socials
            )

            if isLikelyMe {
                myCards.append(item)
            } else if otherCards.count < 25 {
                otherCards.append(item)
            }
            if myCards.count >= 3 && otherCards.count >= 25 { stop.pointee = true }
        }

        let ordered = myCards + otherCards.sorted { filledFieldCount($0.extracted) > filledFieldCount($1.extracted) }
        return ImportScanResult(items: Array(ordered.prefix(25)), permissionIssue: nil)
    }

    static func parseVCardFile(url: URL) -> DetectedImportItem? {
        parseVCardFileAll(url: url).first
    }

    static func parseVCardFileAll(url: URL) -> [DetectedImportItem] {
        guard let raw = safeReadText(url: url) else { return [] }
        // Dépliage RFC 6350 des lignes continuées ("\r\n " ou "\n ")
        let unfolded = raw
            .replacingOccurrences(of: "\r\n ", with: "")
            .replacingOccurrences(of: "\r\n\t", with: "")
            .replacingOccurrences(of: "\n ", with: "")
            .replacingOccurrences(of: "\n\t", with: "")
        let blocks = unfolded.components(separatedBy: "BEGIN:VCARD").dropFirst()
        if blocks.isEmpty {
            return parseVCardString(unfolded, titleFallback: url.lastPathComponent).map { [$0] } ?? []
        }
        return blocks.compactMap { parseVCardString("BEGIN:VCARD\n" + $0, titleFallback: url.lastPathComponent) }
    }

    static func parseVCardString(_ raw: String, titleFallback: String = "vCard") -> DetectedImportItem? {
        var info = SignatureInfo()
        info.name = ""; info.role = ""; info.company = ""; info.email = ""; info.phone = ""; info.web = ""; info.city = ""; info.tagline = ""
        info.originLabel = "vCard"
        var socials: [SocialNetwork: String] = [:]
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let rawKey = trimmed[..<colon].uppercased()
            // Retire les préfixes de groupe Apple Contacts ("item1.URL")
            let key = rawKey.split(separator: ".").last.map(String.init) ?? String(rawKey)
            var val = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if rawKey.contains("QUOTED-PRINTABLE") { val = decodeQuotedPrintable(val) }
            val = val.replacingOccurrences(of: "\\,", with: ",").replacingOccurrences(of: "\\;", with: ";")

            if key == "FN" || key.hasPrefix("FN;") { info.name = val }
            else if key == "TITLE" || key.hasPrefix("TITLE;") { info.role = val }
            else if key == "ORG" || key.hasPrefix("ORG;") { info.company = val.replacingOccurrences(of: ";", with: " ").trimmingCharacters(in: .whitespaces) }
            else if key.hasPrefix("EMAIL"), info.email.isEmpty { info.email = val }
            else if key.hasPrefix("TEL"), info.phone.isEmpty { info.phone = val }
            else if key.hasPrefix("URL") {
                if !classifySocialURL(val, into: &socials), info.web.isEmpty {
                    info.web = val.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
                }
            }
            else if key.hasPrefix("ADR") {
                let parts = val.components(separatedBy: ";")
                if parts.count >= 3, info.address.isEmpty, !parts[2].isEmpty { info.address = parts[2] }
                if parts.count >= 4, info.city.isEmpty {
                    let cp = parts.count >= 6 ? parts[5] : ""
                    let country = parts.count >= 7 ? parts[6] : ""
                    info.city = [cp, parts[3], country].filter { !$0.isEmpty }.joined(separator: " ")
                }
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

    // MARK: - 4. Presse-papiers / Collage direct / Fichier ou Dossier

    static func readClipboardText() -> String {
        let pb = NSPasteboard.general
        if let html = pb.string(forType: .html), !html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return html
        }
        if let rtfData = pb.data(forType: .rtf),
           let attr = try? NSAttributedString(data: rtfData, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil),
           !attr.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return attr.string
        }
        return pb.string(forType: .string) ?? ""
    }

    static func scanClipboard() -> [DetectedImportItem] {
        let raw = readClipboardText()
        guard let item = parsePastedText(raw) else { return [] }
        return [item]
    }

    static func parsePastedText(_ raw: String) -> DetectedImportItem? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let (info, socials, count) = extractInfo(fromHTMLOrText: trimmed, origin: L.t("imp.src.clipboardHTML"))
        guard count > 0 else { return nil }
        return DetectedImportItem(
            source: .clipboardHTML,
            title: info.name.isEmpty ? L.t("imp.src.clipboardHTML") : info.name,
            meta: [info.role, info.email, info.phone, info.web].filter { !$0.isEmpty }.prefix(2).joined(separator: " · "),
            badge: L.t("imp.fields", count),
            extracted: info,
            detectedSocials: socials
        )
    }

    static func parseAnyFile(url: URL) -> DetectedImportItem? {
        parseAnyURL(url: url).first
    }

    static func parseAnyURL(url: URL) -> [DetectedImportItem] {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            var found: [DetectedImportItem] = []
            let nameMap = loadSignatureNameMap(in: url)
            if let files = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                for f in files.prefix(40) {
                    let ext = f.pathExtension.lowercased()
                    if ext == "mailsignature" {
                        let uid = f.deletingPathExtension().lastPathComponent
                        if let item = parseMailSignatureFile(url: f, preferredTitle: nameMap[uid]) { found.append(item) }
                    } else if ["emlx", "eml", "vcf", "html", "htm", "txt"].contains(ext) {
                        found.append(contentsOf: parseAnyURL(url: f))
                    }
                    if found.count >= 25 { break }
                }
            }
            return found
        }

        let ext = url.pathExtension.lowercased()
        if ext == "vcf" { return parseVCardFileAll(url: url) }
        if ext == "mailsignature" {
            let nameMap = loadSignatureNameMap(in: url.deletingLastPathComponent())
            let uid = url.deletingPathExtension().lastPathComponent
            return parseMailSignatureFile(url: url, preferredTitle: nameMap[uid]).map { [$0] } ?? []
        }
        if ext == "emlx" || ext == "eml" { return parseEmailMessageFile(url: url).map { [$0] } ?? [] }
        if ext == "mbox" { return parseMboxFile(url: url) }
        if ext == "rtf", let data = try? Data(contentsOf: url), data.count <= maxFileBytes,
           let attr = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
            return parsePastedText(attr.string).map { [$0] } ?? []
        }
        guard let raw = safeReadText(url: url) else { return [] }
        let (info, socials, count) = extractInfo(fromHTMLOrText: raw, origin: url.lastPathComponent)
        guard count > 0 else { return [] }
        return [
            DetectedImportItem(
                source: .clipboardHTML,
                title: info.name.isEmpty ? url.lastPathComponent : info.name,
                meta: [info.email, info.phone, info.web].filter { !$0.isEmpty }.joined(separator: " · "),
                badge: L.t("imp.fields", count),
                extracted: info,
                detectedSocials: socials
            )
        ]
    }

    // MARK: - Moteur d'extraction sémantique de coordonnées (HTML ou texte brut)

    static func extractInfo(fromHTMLOrText raw: String, origin: String) -> (SignatureInfo, [SocialNetwork: String], Int) {
        let decoded = decodeQuotedPrintable(raw)
        var socials: [SocialNetwork: String] = [:]

        // 1. Détection des liens sociaux & site web propre (exclut les URL d'images/assets)
        let nsRaw = decoded as NSString
        var nonSocialWeb: String?
        if let matches = urlRegex?.matches(in: decoded, range: NSRange(location: 0, length: nsRaw.length)) {
            for m in matches {
                let u = nsRaw.substring(with: m.range).trimmingCharacters(in: CharacterSet(charactersIn: ".,;"))
                let lower = u.lowercased()
                if classifySocialURL(u, into: &socials) { continue }
                if isAssetOrSystemURL(lower) { continue }
                if nonSocialWeb == nil {
                    nonSocialWeb = cleanWebsiteDisplay(u)
                }
            }
        }

        let plain = htmlToLines(decoded)
        var info = SignatureInfo(name: "", role: "", company: "", address: "", email: "", phone: "", web: "", city: "", tagline: "", cta: "", ctaURL: "", banner: "", banner2: "", originLabel: origin)

        var unclassifiedLines: [String] = []
        for line in plain {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, clean.count <= 140 else { continue }
            let ns = clean as NSString
            let range = NSRange(location: 0, length: ns.length)

            var hadEmail = false
            var hadPhone = false
            if info.email.isEmpty, let m = emailRegex?.firstMatch(in: clean, range: range) {
                info.email = ns.substring(with: m.range)
                hadEmail = true
            }
            if info.phone.isEmpty, let m = phoneRegex?.firstMatch(in: clean, range: range) {
                let cand = ns.substring(with: m.range).trimmingCharacters(in: .whitespaces)
                // Évite de prendre un code postal seul (5 chiffres) pour un téléphone
                let digits = cand.filter(\.isNumber)
                if digits.count >= 9 {
                    info.phone = cand
                    hadPhone = true
                }
            }
            if info.web.isEmpty, let m = domainRegex?.firstMatch(in: clean, range: range) {
                let dom = ns.substring(with: m.range)
                if !clean.contains("@\(dom)") && !isSocialDomain(dom) {
                    info.web = dom
                }
            }

            // Ignorer les lignes purement composées de coordonnées, d'URL ou de noms de réseaux sociaux
            let lowerClean = clean.lowercased()
            if isSocialLabelsOnlyLine(lowerClean) { continue }
            if hadEmail || hadPhone || clean.contains("@") || lowerClean.hasPrefix("http") || lowerClean.hasPrefix("www.") || lowerClean.hasPrefix("tel") || lowerClean.hasPrefix("tél") {
                continue
            }

            // Classification sémantique directe : Adresse postale vs Code postal / Ville
            if info.address.isEmpty && looksLikeStreetAddress(lowerClean) {
                info.address = clean
                continue
            }
            if info.city.isEmpty && looksLikePostalOrCity(clean) {
                info.city = clean
                continue
            }

            unclassifiedLines.append(clean)
        }

        if info.web.isEmpty, let w = nonSocialWeb { info.web = w }

        // 2. Attribution propre des lignes d'identité (Nom, Poste, Entreprise)
        let separators = [" | ", " — ", " - ", " · ", " / "]
        if let first = unclassifiedLines.first {
            if let sep = separators.first(where: { first.contains($0) }) {
                let parts = first.components(separatedBy: sep).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                info.name = parts.first ?? first
                if parts.count >= 2 && info.role.isEmpty {
                    info.role = parts.dropFirst().joined(separator: " · ")
                }
            } else {
                info.name = first
            }
        }
        if unclassifiedLines.count >= 2 {
            let second = unclassifiedLines[1]
            if info.role.isEmpty {
                if let sep = separators.first(where: { second.contains($0) }) {
                    let parts = second.components(separatedBy: sep).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    info.role = parts.first ?? second
                    if parts.count >= 2 && info.company.isEmpty {
                        info.company = parts.dropFirst().joined(separator: " ")
                    }
                } else {
                    info.role = second
                }
            } else if info.company.isEmpty {
                info.company = second
            }
        }
        if info.company.isEmpty, unclassifiedLines.count >= 3 {
            info.company = unclassifiedLines[2]
        }

        return (info, socials, filledFieldCount(info))
    }

    private static func isAssetOrSystemURL(_ lower: String) -> Bool {
        let badHosts = ["w3.org", "schema.org", "apple.com/dtds", "fonts.googleapis.com", "fonts.gstatic.com"]
        if badHosts.contains(where: { lower.contains($0) }) { return true }
        let assetExts = [".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp", ".ico", ".css", ".js"]
        let pathOnly = lower.split(separator: "?").first.map(String.init) ?? lower
        if assetExts.contains(where: { pathOnly.hasSuffix($0) }) { return true }
        if pathOnly.contains("/signature/") || pathOnly.contains("/signatures/") || pathOnly.contains("/assets/") || pathOnly.contains("/img/") { return true }
        return false
    }

    private static func cleanWebsiteDisplay(_ url: String) -> String {
        var s = url.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    private static func isSocialDomain(_ dom: String) -> Bool {
        let l = dom.lowercased()
        return ["linkedin.", "github.", "instagram.", "flickr.", "youtube.", "youtu.be", "vimeo.", "twitter.", "x.com", "behance.", "dribbble.", "facebook."].contains(where: { l.contains($0) })
    }

    private static func isSocialLabelsOnlyLine(_ lower: String) -> Bool {
        let tokens = lower
            .replacingOccurrences(of: "|", with: " ")
            .replacingOccurrences(of: "·", with: " ")
            .replacingOccurrences(of: "•", with: " ")
            .replacingOccurrences(of: "/", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard !tokens.isEmpty else { return false }
        let known: Set<String> = ["linkedin", "github", "instagram", "flickr", "vimeo", "youtube", "twitter", "x", "behance", "dribbble", "facebook", "tiktok", "portfolio", "site", "web", "blog"]
        return tokens.allSatisfy { known.contains($0) }
    }

    private static func looksLikeStreetAddress(_ lower: String) -> Bool {
        let streetKeywords = ["rue ", "avenue ", "ave ", "av. ", "boulevard ", "bd ", "bld ", "corniche ", "allée ", "allee ", "impasse ", "chemin ", "place ", "cours ", "quai ", "route ", "voie ", "passage ", "résidence ", "residence ", "bât ", "bat ", "bâtiment ", "batiment ", "street", "road", "rd ", "suite ", "via ", "calle ", "piazza "]
        let hasStreetWord = streetKeywords.contains(where: { lower.contains($0) })
        let startsWithNumber = lower.first?.isNumber == true
        return hasStreetWord || (startsWithNumber && (lower.contains("bat") || lower.contains("bât") || lower.contains("apt") || lower.contains("étage")))
    }

    private static func looksLikePostalOrCity(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        // Code postal (4-5 chiffres) suivi d'un nom de ville : ex. "06200 Nice France", "75008 Paris"
        if trimmed.range(of: "^\\d{4,5}\\s+[A-Za-zÀ-ÖØ-öø-ÿ]", options: .regularExpression) != nil {
            return true
        }
        let lower = trimmed.lowercased()
        let countries = ["france", "suisse", "switzerland", "belgique", "belgium", "canada", "italia", "italy", "españa", "spain", "uk", "usa", "monaco", "luxembourg"]
        if countries.contains(where: { lower.hasSuffix($0) || lower.contains(", \($0)") }) && trimmed.count <= 48 {
            return true
        }
        return false
    }

    static func isolateSignatureTail(from body: String) -> String {
        let lines = htmlToLines(decodeQuotedPrintable(body))
        guard !lines.isEmpty else { return body }
        let markers = ["--", "-- ", "cordialement", "bien cordialement", "bien à vous", "bonne journée", "merci", "best regards", "kind regards", "regards", "sincerely", "saludos", "cordiali saluti"]
        for idx in stride(from: lines.count - 1, through: max(0, lines.count - 22), by: -1) {
            let l = lines[idx].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if markers.contains(where: { l == $0 || l.hasPrefix($0 + ",") }) {
                let tail = lines[(idx + 1)...].prefix(12).joined(separator: "\n")
                if !tail.isEmpty { return tail }
            }
        }
        return lines.suffix(10).joined(separator: "\n")
    }

    // MARK: - Helpers internes (MIME, Base64, QP, RFC 2047, sécurité fichiers)

    @discardableResult
    private static func classifySocialURL(_ u: String, into socials: inout [SocialNetwork: String]) -> Bool {
        let lower = u.lowercased()
        if lower.contains("linkedin.com") { socials[.linkedin] = u; return true }
        if lower.contains("github.com") { socials[.github] = u; return true }
        if lower.contains("instagram.com") { socials[.instagram] = u; return true }
        if lower.contains("flickr.com") { socials[.flickr] = u; return true }
        if lower.contains("vimeo.com") { socials[.vimeo] = u; return true }
        if lower.contains("youtube.com") || lower.contains("youtu.be") { socials[.youtube] = u; return true }
        if lower.contains("wa.me/") || lower.contains("whatsapp.com") { socials[.whatsapp] = u; return true }
        if lower.contains("x.com/") || lower.contains("twitter.com") { socials[.x] = u; return true }
        if lower.contains("behance.net") || lower.contains("dribbble.com") { socials[.portfolio] = u; return true }
        return false
    }

    private static func isPermissionDenied(_ err: NSError) -> Bool {
        if err.domain == NSCocoaErrorDomain && (err.code == NSFileReadNoPermissionError || err.code == 257) { return true }
        if err.domain == NSPOSIXErrorDomain && (err.code == EPERM || err.code == EACCES) { return true }
        if let underlying = err.userInfo[NSUnderlyingErrorKey] as? NSError { return isPermissionDenied(underlying) }
        return false
    }

    private static func safeReadText(url: URL) -> String? {
        // Sécurité : refuser les liens symboliques, fichiers spéciaux (FIFO/sockets) et fichiers > 4 Mo
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              (attrs[.type] as? FileAttributeType) == .typeRegular,
              let sz = attrs[.size] as? NSNumber, sz.intValue > 0, sz.intValue <= maxFileBytes,
              let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: maxFileBytes), !data.isEmpty else { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    private static func extractReadableBody(fromMIME raw: String) -> String {
        // Retire le préfixe numérique de taille en tête des fichiers .emlx macOS
        var content = raw
        if let firstNL = content.firstIndex(of: "\n") {
            let firstLine = content[..<firstNL].trimmingCharacters(in: .whitespacesAndNewlines)
            if !firstLine.isEmpty && firstLine.allSatisfy(\.isNumber) {
                content = String(content[content.index(after: firstNL)...])
            }
        }
        // Coupe la plist XML finale des .emlx si présente
        if let plistRange = content.range(of: "<?xml version=") {
            content = String(content[..<plistRange.lowerBound])
        }

        let headers = extractHeaderBlock(content)
        let body = stripMIMEHeaders(content)
        let lowerHeaders = headers.lowercased()

        // Si multipart, extraire la partie text/html ou text/plain
        if let boundary = extractBoundary(from: headers) {
            let parts = body.components(separatedBy: "--" + boundary)
            var htmlPart: String?
            var plainPart: String?
            for part in parts {
                let ph = extractHeaderBlock(part).lowercased()
                let pb = decodeMIMEPart(body: stripMIMEHeaders(part), headersLower: ph)
                if ph.contains("text/html") && htmlPart == nil { htmlPart = pb }
                else if ph.contains("text/plain") && plainPart == nil { plainPart = pb }
            }
            if let h = htmlPart, !h.isEmpty { return h }
            if let p = plainPart, !p.isEmpty { return p }
        }

        return decodeMIMEPart(body: body, headersLower: lowerHeaders)
    }

    private static func decodeMIMEPart(body: String, headersLower: String) -> String {
        if headersLower.contains("content-transfer-encoding: base64") || headersLower.contains("content-transfer-encoding:base64") {
            let cleaned = body.components(separatedBy: .whitespacesAndNewlines).joined()
            if let d = Data(base64Encoded: cleaned), let s = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) {
                return s
            }
        }
        return decodeQuotedPrintable(body)
    }

    private static func extractHeaderBlock(_ raw: String) -> String {
        if let r = raw.range(of: "\r\n\r\n") { return String(raw[..<r.lowerBound]) }
        if let r = raw.range(of: "\n\n") { return String(raw[..<r.lowerBound]) }
        return ""
    }

    private static func extractBoundary(from headers: String) -> String? {
        guard let r = headers.range(of: "boundary=", options: .caseInsensitive) else { return nil }
        let rest = headers[r.upperBound...]
        let end = rest.firstIndex(where: { $0 == ";" || $0 == "\r" || $0 == "\n" }) ?? rest.endIndex
        let val = String(rest[..<end]).trimmingCharacters(in: CharacterSet(charactersIn: "\"' \t"))
        return val.isEmpty ? nil : val
    }

    private static func stripMIMEHeaders(_ raw: String) -> String {
        if let range = raw.range(of: "\r\n\r\n") { return String(raw[range.upperBound...]) }
        if let range = raw.range(of: "\n\n") { return String(raw[range.upperBound...]) }
        return raw
    }

    private static func extractHeader(_ name: String, from raw: String) -> String? {
        let prefix = name.lowercased() + ":"
        for line in raw.components(separatedBy: .newlines).prefix(50) {
            if line.lowercased().hasPrefix(prefix) {
                return String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    private static func parseFromHeader(_ from: String) -> (String?, String?) {
        let ns = from as NSString
        let email: String? = emailRegex?.firstMatch(in: from, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
        var namePart = from
        if let lt = from.firstIndex(of: "<") {
            namePart = String(from[..<lt])
        } else if let e = email {
            namePart = from.replacingOccurrences(of: e, with: "")
        }
        namePart = namePart.trimmingCharacters(in: CharacterSet(charactersIn: " \"'<>()"))
        return (namePart.isEmpty ? nil : namePart, email)
    }

    private static func decodeRFC2047(_ s: String) -> String {
        guard s.contains("=?") else { return s }
        var out = s
        let pat = try? NSRegularExpression(pattern: "=\\?([^?]+)\\?([QBqb])\\?([^?]+)\\?=")
        let matches = pat?.matches(in: out, range: NSRange(location: 0, length: (out as NSString).length)) ?? []
        for m in matches.reversed() {
            let ns = out as NSString
            let enc = ns.substring(with: m.range(at: 2)).uppercased()
            let payload = ns.substring(with: m.range(at: 3))
            var decoded: String?
            if enc == "B", let d = Data(base64Encoded: payload) {
                decoded = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1)
            } else if enc == "Q" {
                decoded = decodeQuotedPrintable(payload.replacingOccurrences(of: "_", with: " "))
            }
            if let dec = decoded, let r = Range(m.range, in: out) {
                out.replaceSubrange(r, with: dec)
            }
        }
        return out
    }

    private static func decodeQuotedPrintable(_ s: String) -> String {
        guard s.contains("=") else { return s }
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
        [info.name, info.role, info.company, info.address, info.email, info.phone, info.web, info.city, info.tagline]
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .count
    }
}

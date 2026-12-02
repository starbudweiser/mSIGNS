// mSIGNS — État central, persistance atomique isolée (.dev séparé), moteur aléatoire et cache de rendu optimisé.
import AppKit
import Combine
import Foundation
import SwiftUI

enum AppPaths {
    static var isDev: Bool {
        Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true
    }

    static var dataDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folder = base.appendingPathComponent(isDev ? "mSIGNS-dev" : "mSIGNS", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static var mediaDirectory: URL {
        let dir = dataDirectory.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var stateFile: URL {
        dataDirectory.appendingPathComponent("state.json")
    }
}

private struct PersistedWorkspace: Codable {
    var themeMode: AppThemeMode
    var templateId: String
    var info: SignatureInfo
    var visual: VisualConfig
    var motion: MotionConfig
    var style: StyleConfig
    var savedSignatures: [SavedSignature]
}

@MainActor
final class AppStore: ObservableObject {
    static let shared = AppStore()

    @Published var themeMode: AppThemeMode = .dark {
        didSet {
            applyAppearance()
            scheduleSave()
            rebuildPreview()
        }
    }

    @Published var step: EditorStep = .templates
    @Published var category: TemplateCategory = .corporate
    @Published var searchQuery: String = ""
    @Published var templateId: String = "swiss-minimal" { didSet { onModelChanged() } }

    @Published var info: SignatureInfo = SignatureInfo() { didSet { onModelChanged() } }
    @Published var visual: VisualConfig = VisualConfig() { didSet { onModelChanged() } }
    @Published var motion: MotionConfig = MotionConfig() { didSet { onModelChanged() } }
    @Published var style: StyleConfig = StyleConfig() { didSet { onModelChanged() } }

    @Published var mailBg: MailPreviewBg = .light { didSet { rebuildPreview() } }
    @Published var viewport: PreviewViewport = .desktop { didSet { rebuildPreview() } }
    @Published var viewMode: PreviewViewMode = .preview { didSet { rebuildPreview() } }

    @Published var locks: RandomLocks = RandomLocks()
    @Published var history: [HistorySnapshot] = []
    @Published var historyIndex: Int = 0
    @Published var savedSignatures: [SavedSignature] = [] { didSet { scheduleSave() } }

    @Published var showImportSheet: Bool = false
    @Published var showHealthSheet: Bool = false
    @Published var showSettingsSheet: Bool = false
    @Published var toastMessage: String? = nil
    @Published var justCopied: Bool = false

    // Import multi-sources
    @Published var importSource: ImportSourceKind = .appleMail
    @Published var isScanningImport: Bool = false
    @Published var importPermissionIssue: ImportPermissionIssue? = nil
    @Published var pastedImportText: String = "" {
        didSet {
            guard importSource == .clipboardHTML else { return }
            updateFromPastedImportText()
        }
    }
    @Published var detectedItems: [DetectedImportItem] = []
    @Published var selectedImportId: UUID? = nil

    // Cache de rendu (évite les recalculs redondants CPU/RAM)
    @Published private(set) var cachedSignatureHTML: String = ""
    @Published private(set) var cachedPreviewDocument: String = ""
    @Published private(set) var cachedHealth: HealthReport = HealthReport(items: [], htmlSizeBytes: 0, socialCount: 0)
    @Published private(set) var cachedVisualSwatchImage: NSImage? = nil
    @Published private(set) var previewNonce: Int = 0

    private var cachedCustomImageData: Data? = nil
    private var cachedCustomImageDataURI: String? = nil
    private var lastSwatchKey: String = ""
    private var previewWorkItem: DispatchWorkItem?
    private var saveWorkItem: DispatchWorkItem?
    private var toastWorkItem: DispatchWorkItem?
    private var copyFeedbackWorkItem: DispatchWorkItem?
    private var isBootstrapping = true

    var currentTemplate: TemplateSpec { TemplateCatalog.byId(templateId) }

    var customImageData: Data? { cachedCustomImageData }
    var customImageDataURI: String? { cachedCustomImageDataURI }

    var effectiveIsDarkUI: Bool {
        switch themeMode {
        case .dark: return true
        case .light: return false
        case .system: return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }

    init() {
        loadPersistedState()
        loadCustomMediaIfPresent()
        isBootstrapping = false
        applyAppearance()
        pushHistorySnapshot()
        rebuildPreview()
    }

    func applyAppearance() {
        NSApp.appearance = themeMode.nsAppearance
        for w in NSApp.windows {
            w.appearance = themeMode.nsAppearance
            w.backgroundColor = Theme.winBgNS
        }
    }

    // MARK: - Rendu et cache

    private func onModelChanged() {
        guard !isBootstrapping else { return }
        schedulePreviewRebuild()
        scheduleSave()
    }

    private func schedulePreviewRebuild() {
        previewWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.rebuildPreview()
        }
        previewWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.065, execute: item)
    }

    func rebuildPreview() {
        previewWorkItem?.cancel()
        previewWorkItem = nil
        let html = SignatureRenderer.renderSignatureFragment(
            templateId: templateId,
            info: info,
            visual: visual,
            motion: motion,
            style: style,
            customImageDataURI: cachedCustomImageDataURI,
            isDarkMail: mailBg == .dark,
            outlookFrame1: viewMode == .outlook
        )
        let stageBg = effectiveIsDarkUI ? "#0c0c0e" : "#e6dcc4"
        let doc = SignatureRenderer.renderPreviewDocument(
            signatureHTML: html,
            info: info,
            isDarkMail: mailBg == .dark,
            isMobile: viewport == .mobile,
            outlookFrame1: viewMode == .outlook,
            stageBgHex: stageBg
        )
        cachedSignatureHTML = html
        cachedPreviewDocument = doc
        cachedHealth = SignatureRenderer.evaluateHealth(info: info, style: style, signatureHTML: html)
        rebuildVisualSwatchIfNeeded()
    }

    private func rebuildVisualSwatchIfNeeded() {
        if visual.type == .none {
            lastSwatchKey = "none"
            cachedVisualSwatchImage = nil
            return
        }
        let initials = SignatureRenderer.initials(of: info.name)
        let key = "\(visual.type.rawValue)|\(visual.customImageFilename ?? "")|\(visual.shape.rawValue)|\(Int(visual.radiusPercent))|\(Int(visual.zoomPercent))|\(visual.border.rawValue)|\(visual.borderColor.rawValue)|\(visual.filter.rawValue)|\(visual.logoBg.rawValue)|\(style.colorHex)|\(initials)|\(effectiveIsDarkUI)"
        guard key != lastSwatchKey else { return }
        lastSwatchKey = key
        var swatchVisual = visual
        swatchVisual.size = 58
        if let png = ImageProcessor.bakeStyledVisualPNG(
            sourceImageData: cachedCustomImageData,
            visual: swatchVisual,
            accentHex: style.colorHex,
            initials: initials,
            isDarkMail: effectiveIsDarkUI
        ) {
            cachedVisualSwatchImage = NSImage(data: png)
        }
    }

    func replayAnimation() {
        previewNonce &+= 1
        rebuildPreview()
    }

    // MARK: - Sélection de modèle

    func selectTemplate(_ tpl: TemplateSpec) {
        isBootstrapping = true
        templateId = tpl.id
        if !locks.color { style.colorHex = tpl.defaultColor }
        if !locks.font { style.font = tpl.defaultFont }
        isBootstrapping = false
        rebuildPreview()
        scheduleSave()
    }

    // MARK: - Moteur aléatoire robuste

    func randomizeSignature() {
        isBootstrapping = true
        if !locks.template {
            let candidates = TemplateCatalog.all.filter { $0.id != templateId }
            if let chosen = candidates.randomElement() {
                templateId = chosen.id
                category = chosen.category
            }
        }
        if !locks.color, let pal = SignaturePalette.all.randomElement() {
            style.colorHex = pal.hex
        }
        if !locks.font, let f = MailFontFamily.allCases.randomElement() {
            style.font = f
        }
        if !locks.visual {
            let shapes: [VisualShape] = [.circle, .squircle, .rounded, .square, .portrait]
            visual.shape = shapes.randomElement() ?? .circle
            visual.radiusPercent = visual.shape == .circle ? 50 : (visual.shape == .square ? 3 : [14.0, 22.0, 28.0].randomElement()!)
            visual.border = VisualBorderStyle.allCases.randomElement() ?? .thin
            visual.borderColor = [.accent, .neutral, .gold].randomElement() ?? .accent
            visual.filter = [.none, .none, .bw, .crisp].randomElement() ?? .none
        }
        style.density = LayoutDensity.allCases.randomElement() ?? .balanced
        style.sep = SeparatorStyle.allCases.randomElement() ?? .solid
        style.socStyle = SocialStyle.allCases.randomElement() ?? .icons
        style.signStyle = [.plume, .pinceau].randomElement() ?? .plume
        isBootstrapping = false

        pushHistorySnapshot()
        rebuildPreview()
        scheduleSave()
        showToast(L.t("toast.random", L.t(currentTemplate.nameKey)))
    }

    func restoreHistory(at index: Int) {
        guard history.indices.contains(index) else { return }
        let snap = history[index]
        isBootstrapping = true
        historyIndex = index
        templateId = snap.templateId
        style = snap.style
        visual = snap.visual
        motion = snap.motion
        if category != .saved { category = TemplateCatalog.byId(snap.templateId).category }
        isBootstrapping = false
        rebuildPreview()
        scheduleSave()
    }

    private func pushHistorySnapshot() {
        let name = L.t(currentTemplate.nameKey).split(separator: " ").first.map(String.init) ?? currentTemplate.id
        let nextNum = (history.last?.index ?? 0) + 1
        history.append(HistorySnapshot(index: nextNum, templateId: templateId, shortTitle: name, style: style, visual: visual, motion: motion))
        if history.count > 6 { history.removeFirst() }
        historyIndex = history.count - 1
    }

    // MARK: - Signatures enregistrées

    func saveCurrentSignature() {
        let title = "\(info.name.isEmpty ? "Signature" : info.name) — \(L.t(currentTemplate.nameKey))"
        let entry = SavedSignature(title: title, templateId: templateId, info: info, visual: visual, motion: motion, style: style)
        savedSignatures.insert(entry, at: 0)
        showToast(L.t("toast.saved"))
    }

    func loadSavedSignature(_ saved: SavedSignature) {
        isBootstrapping = true
        templateId = saved.templateId
        info = saved.info
        visual = saved.visual
        motion = saved.motion
        style = saved.style
        isBootstrapping = false
        loadCustomMediaIfPresent()
        rebuildPreview()
        scheduleSave()
    }

    func deleteSavedSignature(_ id: UUID) {
        savedSignatures.removeAll { $0.id == id }
    }

    // MARK: - Navigation guidée & nettoyage rapide

    var canStepBackward: Bool {
        guard let idx = EditorStep.allCases.firstIndex(of: step) else { return false }
        return idx > 0
    }

    var canStepForward: Bool {
        guard let idx = EditorStep.allCases.firstIndex(of: step) else { return false }
        return idx + 1 < EditorStep.allCases.count
    }

    var nextStepTitle: String? {
        guard let idx = EditorStep.allCases.firstIndex(of: step), idx + 1 < EditorStep.allCases.count else { return nil }
        return L.t("step.\(EditorStep.allCases[idx + 1].rawValue)")
    }

    func stepBackward() {
        guard let idx = EditorStep.allCases.firstIndex(of: step), idx > 0 else { return }
        step = EditorStep.allCases[idx - 1]
    }

    func stepForward() {
        guard let idx = EditorStep.allCases.firstIndex(of: step), idx + 1 < EditorStep.allCases.count else { return }
        step = EditorStep.allCases[idx + 1]
    }

    func clearInfoFields() {
        isBootstrapping = true
        info = SignatureInfo(name: "", role: "", company: "", address: "", email: "", phone: "", web: "", city: "", tagline: "", cta: "", ctaURL: "", banner: "", banner2: "", originLabel: "")
        isBootstrapping = false
        rebuildPreview()
        scheduleSave()
    }

    // MARK: - Designer Photo / Logo

    func importCustomImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .svg, .webP, .gif]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        importCustomImage(from: url)
    }

    func importCustomImage(from url: URL) {
        do {
            let normalized = try ImageProcessor.importAndNormalizeImage(from: url)
            let filename = "visual-\(UUID().uuidString.prefix(8)).png"
            let dest = AppPaths.mediaDirectory.appendingPathComponent(filename)
            try normalized.write(to: dest, options: .atomic)
            cachedCustomImageData = normalized
            cachedCustomImageDataURI = "data:image/png;base64," + normalized.base64EncodedString()
            isBootstrapping = true
            visual.customImageFilename = filename
            visual.customImageDisplayName = url.lastPathComponent
            if visual.type == .none || visual.type == .mono { visual.type = .photo }
            isBootstrapping = false
            rebuildPreview()
            scheduleSave()
            showToast(L.t("toast.img.ok", url.lastPathComponent))
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func resetDemoVisual() {
        cachedCustomImageData = nil
        cachedCustomImageDataURI = nil
        isBootstrapping = true
        visual.customImageFilename = nil
        visual.customImageDisplayName = nil
        if visual.type == .none { visual.type = .photo }
        isBootstrapping = false
        rebuildPreview()
        scheduleSave()
    }

    private func loadCustomMediaIfPresent() {
        guard let fn = visual.customImageFilename else {
            cachedCustomImageData = nil
            cachedCustomImageDataURI = nil
            return
        }
        // Sécurité : un seul segment de nom de fichier strictement confiné dans Media/
        let safeName = URL(fileURLWithPath: fn).lastPathComponent
        guard !safeName.isEmpty, safeName != ".", safeName != "..", safeName == fn else {
            cachedCustomImageData = nil
            cachedCustomImageDataURI = nil
            return
        }
        let mediaRoot = AppPaths.mediaDirectory.standardizedFileURL
        let url = mediaRoot.appendingPathComponent(safeName).standardizedFileURL
        guard url.path.hasPrefix(mediaRoot.path + "/") else { return }
        if let data = try? Data(contentsOf: url), data.count <= 8 * 1024 * 1024 {
            cachedCustomImageData = data
            cachedCustomImageDataURI = "data:image/png;base64," + data.base64EncodedString()
        }
    }

    // MARK: - Import multi-sources

    func openImporter(source: ImportSourceKind = .appleMail) {
        importSource = source
        showImportSheet = true
        rescanImportSource()
    }

    func rescanImportSource() {
        let src = importSource
        importPermissionIssue = nil
        if src == .clipboardHTML {
            let clip = SourceImporter.readClipboardText()
            if !clip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                pastedImportText = clip
            } else {
                updateFromPastedImportText()
            }
            return
        }
        isScanningImport = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = SourceImporter.scan(source: src)
            Task { @MainActor in
                guard self.importSource == src else { return }
                self.isScanningImport = false
                self.importPermissionIssue = result.permissionIssue
                self.detectedItems = result.items
                self.selectedImportId = result.items.first?.id
            }
        }
    }

    func pasteFromClipboardIntoImporter() {
        let clip = SourceImporter.readClipboardText()
        pastedImportText = clip
        updateFromPastedImportText()
    }

    private func updateFromPastedImportText() {
        if let item = SourceImporter.parsePastedText(pastedImportText) {
            detectedItems = [item]
            selectedImportId = item.id
        } else {
            detectedItems = []
            selectedImportId = nil
        }
    }

    func openImportPermissionSettings() {
        if let url = importPermissionIssue?.systemSettingsURL {
            NSWorkspace.shared.open(url)
        }
    }

    func browseImportFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        if importSource == .appleMail || importSource == .sentEmails {
            let mailURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mail")
            if FileManager.default.fileExists(atPath: mailURL.path) {
                panel.directoryURL = mailURL
            }
        }
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        var added: [DetectedImportItem] = []
        for url in panel.urls {
            added.append(contentsOf: SourceImporter.parseAnyURL(url: url))
        }
        if added.isEmpty {
            showToast(L.t("imp.browse.none"))
            return
        }
        importPermissionIssue = nil
        detectedItems.insert(contentsOf: added, at: 0)
        selectedImportId = added.first?.id
    }

    func applySelectedImport() {
        guard let sel = detectedItems.first(where: { $0.id == selectedImportId }) else { return }
        isBootstrapping = true
        let ex = sel.extracted
        // Remplace proprement les coordonnées de contact sans mélanger avec les données de démo précédentes
        info.name = ex.name
        info.role = ex.role
        info.company = ex.company
        info.address = ex.address
        info.email = ex.email
        info.phone = ex.phone
        info.web = ex.web
        info.city = ex.city
        if !ex.tagline.isEmpty { info.tagline = ex.tagline }
        info.originLabel = ex.originLabel
        if !sel.detectedSocials.isEmpty {
            style.activeSocials = []
            for (net, url) in sel.detectedSocials {
                style.socialURLs[net.rawValue] = url
                if style.activeSocials.count < 4 { style.activeSocials.insert(net) }
            }
        }
        isBootstrapping = false
        showImportSheet = false
        rebuildPreview()
        scheduleSave()
        showToast(L.t("toast.imported", ex.originLabel.isEmpty ? sel.title : ex.originLabel))
    }

    // MARK: - Export & Copie

    func copyRich() {
        let plain = "\(info.name)\n\(info.role) — \(info.company)\n\(info.email) · \(info.phone) · \(info.web)"
        MailInstaller.copyRichSignature(htmlFragment: cachedSignatureHTML, plainFallback: plain)
        justCopied = true
        copyFeedbackWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.justCopied = false }
        copyFeedbackWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: item)
        showToast(L.t("toast.copied.rich"))
    }

    func copyHTML() {
        MailInstaller.copyRawHTML(cachedSignatureHTML)
        showToast(L.t("toast.copied.html"))
    }

    func installToAppleMail() {
        let plain = "\(info.name)\n\(info.role) — \(info.company)\n\(info.email) · \(info.phone)"
        if MailInstaller.installToAppleMail(htmlFragment: cachedSignatureHTML, plainFallback: plain) != nil {
            showToast(L.t("toast.applemail.ok"))
        }
    }

    func exportBundle() {
        if let dir = MailInstaller.exportCompleteBundle(
            htmlFragment: cachedSignatureHTML,
            customImageData: cachedCustomImageData,
            visual: visual,
            motion: motion,
            style: style,
            info: info,
            isDarkMail: mailBg == .dark
        ) {
            showToast(L.t("toast.bundle.ok", dir.lastPathComponent))
        }
    }

    func exportCalligraphyGIF() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "signature-animee.gif"
        panel.allowedContentTypes = [.gif]
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        guard let data = ImageProcessor.generateCalligraphyGIF(
            accentHex: style.colorHex,
            brushStyle: style.signStyle == .none ? .plume : style.signStyle,
            duration: motion.duration,
            loopInfinite: motion.loopInfinite
        ) else { return }
        try? data.write(to: dest, options: .atomic)
        let kb = max(1, Int((Double(data.count) / 1024.0).rounded()))
        showToast(L.t("toast.gif.ok", kb))
    }

    // MARK: - Toast & Persistance

    func showToast(_ message: String) {
        toastMessage = message
        toastWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.2)) { self?.toastMessage = nil }
        }
        toastWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: item)
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshot = PersistedWorkspace(
            themeMode: themeMode,
            templateId: templateId,
            info: info,
            visual: visual,
            motion: motion,
            style: style,
            savedSignatures: savedSignatures
        )
        let item = DispatchWorkItem {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: AppPaths.stateFile, options: .atomic)
            }
        }
        saveWorkItem = item
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.45, execute: item)
    }

    private func loadPersistedState() {
        guard let data = try? Data(contentsOf: AppPaths.stateFile),
              let saved = try? JSONDecoder().decode(PersistedWorkspace.self, from: data) else { return }
        themeMode = saved.themeMode
        templateId = saved.templateId
        info = saved.info
        visual = saved.visual
        motion = saved.motion
        style = saved.style
        savedSignatures = saved.savedSignatures
    }
}

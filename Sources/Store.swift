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
    var calligraphy: CalligraphyStudioConfig?
    var photologo: PhotologoConfig?
    var addons: AddonsConfig?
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

    @Published var step: EditorStep = .templates {
        didSet {
            if step == .photologo && stageMode == .mail { stageMode = .photoDark }
            else if step == .motion { stageMode = .zoomAnim; startLiveAnimation() }
            else if (step == .templates || step == .info || step == .addons || step == .install) && stageMode != .mail {
                stopLiveAnimation()
                stageMode = .mail
            }
        }
    }
    @Published var category: TemplateCategory = .corporate
    @Published var searchQuery: String = ""
    @Published var templateId: String = "swiss-minimal" { didSet { onModelChanged() } }

    @Published var info: SignatureInfo = SignatureInfo() { didSet { onModelChanged() } }
    @Published var visual: VisualConfig = VisualConfig() { didSet { onModelChanged() } }
    @Published var motion: MotionConfig = MotionConfig() { didSet { onModelChanged() } }
    @Published var style: StyleConfig = StyleConfig() { didSet { onModelChanged() } }
    @Published var calligraphy: CalligraphyStudioConfig = CalligraphyStudioConfig() { didSet { onModelChanged() } }
    @Published var photologo: PhotologoConfig = PhotologoConfig() { didSet { onModelChanged() } }
    @Published var addons: AddonsConfig = AddonsConfig() { didSet { onModelChanged() } }

    @Published var mailBg: MailPreviewBg = .light { didSet { rebuildPreview() } }
    @Published var viewport: PreviewViewport = .desktop { didSet { rebuildPreview() } }
    @Published var viewMode: PreviewViewMode = .preview { didSet { rebuildPreview() } }
    @Published var stageMode: PreviewStageMode = .mail {
        didSet {
            if stageMode == .zoomAnim { startLiveAnimation() }
            else { stopLiveAnimation() }
        }
    }
    @Published var installClient: InstallClientGuide = .appleMail
    @Published private(set) var defaultMailClient: MailInstaller.DefaultMailClientInfo = MailInstaller.detectDefaultMailClient()

    // Lecteur d'animation live (avant export GIF)
    @Published var animPlaying: Bool = false
    @Published var animProgress: Double = 1.0
    @Published var animOutlookF1: Bool = false

    // Générateur IA (clé sécurisée Trousseau macOS)
    @Published var hasGeminiKey: Bool = false
    @Published var aiGenerating: Bool = false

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
    @Published private(set) var cachedCalligraphyImage: NSImage? = nil
    @Published private(set) var previewNonce: Int = 0

    private var cachedCustomImageData: Data? = nil
    private var cachedCustomCGImage: CGImage? = nil
    private var cachedCustomImageDataURI: String? = nil
    private var cachedCalligraphyPNG: Data? = nil
    private var cachedCalligraphyDataURI: String? = nil
    private var lastSwatchKey: String = ""
    private var lastCalligraphyKey: String = ""
    private var lastPreviewBuildTime: CFTimeInterval = 0
    private var animTimer: Timer?
    private var animStartDate: Date = Date()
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
        CalligraphyEngine.registerBundledFontsIfNeeded()
        loadPersistedState()
        loadCustomMediaIfPresent()
        hasGeminiKey = (KeychainHelper.loadAPIKey()?.isEmpty == false)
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

    /// Throttle réactif 30 fps : premier changement instantané (0 ms), puis rafraîchissement fluide pendant le glissement des curseurs.
    private func schedulePreviewRebuild() {
        let now = CFAbsoluteTimeGetCurrent()
        let interval: CFTimeInterval = 0.032
        let elapsed = now - lastPreviewBuildTime
        if elapsed >= interval {
            previewWorkItem?.cancel()
            previewWorkItem = nil
            rebuildPreview()
        } else {
            previewWorkItem?.cancel()
            let remaining = interval - elapsed
            let item = DispatchWorkItem { [weak self] in
                self?.rebuildPreview()
            }
            previewWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + remaining, execute: item)
        }
    }

    func rebuildPreview() {
        lastPreviewBuildTime = CFAbsoluteTimeGetCurrent()
        previewWorkItem?.cancel()
        previewWorkItem = nil
        rebuildCalligraphyIfNeeded()

        let calURIForMail = calligraphy.appliedToMail ? cachedCalligraphyDataURI : nil
        let html = SignatureRenderer.renderSignatureFragment(
            templateId: templateId,
            info: info,
            visual: visual,
            motion: motion,
            style: style,
            customImageDataURI: cachedCustomImageDataURI,
            isDarkMail: mailBg == .dark,
            outlookFrame1: viewMode == .outlook,
            calligraphyDataURI: calURIForMail,
            calligraphyHeightPx: Int(calligraphy.sizePx),
            addons: addons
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

    var effectiveCalligraphyText: String {
        let custom = calligraphy.customText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let n = info.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "mSIGNS" : n
    }

    private func loadSafeMediaData(filename: String?) -> Data? {
        guard let fn = filename else { return nil }
        let safe = URL(fileURLWithPath: fn).lastPathComponent
        guard !safe.isEmpty, safe != ".", safe != "..", safe == fn else { return nil }
        let root = AppPaths.mediaDirectory.standardizedFileURL
        let url = root.appendingPathComponent(safe).standardizedFileURL
        guard url.path.hasPrefix(root.path + "/") else { return nil }
        guard let data = try? Data(contentsOf: url), data.count <= 8 * 1024 * 1024 else { return nil }
        return data
    }

    private func rebuildCalligraphyIfNeeded() {
        let txt = effectiveCalligraphyText
        let mailInk: String = {
            if calligraphy.inkHex.lowercased() == "#18181b" && mailBg == .dark { return "#f3f4f6" }
            if calligraphy.inkHex.lowercased() == "#ffffff" && mailBg == .light { return "#18181b" }
            return calligraphy.inkHex
        }()
        let key = "\(calligraphy.mode.rawValue)|\(calligraphy.font.rawValue)|\(txt)|\(calligraphy.flourish.rawValue)|\(Int(calligraphy.sizePx))|\(Int(calligraphy.angleDeg * 10))|\(mailInk)|\(calligraphy.drawnFilename ?? "")|\(calligraphy.aiFilename ?? "")"
        guard key != lastCalligraphyKey else { return }
        lastCalligraphyKey = key

        var png: Data?
        if calligraphy.mode == .draw, let raw = loadSafeMediaData(filename: calligraphy.drawnFilename) {
            png = CalligraphyEngine.tintTransparentPNG(raw, toHex: mailInk) ?? raw
        } else if calligraphy.mode == .ai, let raw = loadSafeMediaData(filename: calligraphy.aiFilename) {
            png = CalligraphyEngine.tintTransparentPNG(raw, toHex: mailInk) ?? raw
        } else {
            png = CalligraphyEngine.renderCalligraphyPNG(
                text: txt,
                font: calligraphy.font,
                flourish: calligraphy.flourish,
                sizePx: calligraphy.sizePx,
                angleDeg: calligraphy.angleDeg,
                inkHex: mailInk,
                scale: 2.0,
                progress: 1.0
            )
        }
        cachedCalligraphyPNG = png
        cachedCalligraphyImage = png.flatMap { NSImage(data: $0) }
        cachedCalligraphyDataURI = png.map { "data:image/png;base64," + $0.base64EncodedString() }
    }

    // MARK: - Lecteur d'animation live (CPU 0 % à l'arrêt)

    func startLiveAnimation() {
        stopLiveAnimation()
        animOutlookF1 = false
        animPlaying = true
        animProgress = 0.0
        animStartDate = Date()
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickLiveAnimation() }
        }
    }

    func stopLiveAnimation() {
        animTimer?.invalidate()
        animTimer = nil
        animPlaying = false
    }

    func toggleLiveAnimation() {
        if animPlaying { stopLiveAnimation() }
        else { startLiveAnimation() }
    }

    func scrubLiveAnimation(_ pct: Double) {
        stopLiveAnimation()
        animOutlookF1 = false
        animProgress = max(0.0, min(1.0, pct))
    }

    func toggleOutlookFrame1Preview() {
        animOutlookF1.toggle()
        if animOutlookF1 {
            stopLiveAnimation()
            animProgress = 1.0
            viewMode = .outlook
        } else {
            viewMode = .preview
            startLiveAnimation()
        }
    }

    private func tickLiveAnimation() {
        guard animPlaying else { stopLiveAnimation(); return }
        let dur = max(1.0, motion.duration)
        let hold = 0.85
        let elapsed = Date().timeIntervalSince(animStartDate)
        if elapsed <= dur {
            let u = elapsed / dur
            animProgress = u < 0.5 ? 2 * u * u : 1 - pow(-2 * u + 2, 2) / 2
        } else if elapsed <= dur + hold {
            animProgress = 1.0
        } else if motion.loopInfinite {
            animStartDate = Date()
            animProgress = 0.0
        } else {
            animProgress = 1.0
            stopLiveAnimation()
        }
    }

    // MARK: - Dessin trackpad & Générateur IA (Trousseau macOS)

    func saveDrawnSignaturePNG(_ pngData: Data) {
        let filename = "drawn-\(UUID().uuidString.prefix(8)).png"
        let dest = AppPaths.mediaDirectory.appendingPathComponent(filename)
        try? pngData.write(to: dest, options: .atomic)
        calligraphy.drawnFilename = filename
        calligraphy.mode = .draw
        calligraphy.appliedToMail = true
        lastCalligraphyKey = ""
        rebuildPreview()
        scheduleSave()
        showToast(L.t("cal.applied"))
    }

    func saveGeminiKey(_ raw: String) {
        if KeychainHelper.saveAPIKey(raw) {
            hasGeminiKey = true
            showToast(L.t("cal.ai.key.saved"))
        }
    }

    func clearGeminiKey() {
        KeychainHelper.deleteAPIKey()
        hasGeminiKey = false
    }

    func generateAISignature() {
        guard let apiKey = KeychainHelper.loadAPIKey(), !apiKey.isEmpty else {
            showToast(L.t("cal.ai.err.nokey"))
            return
        }
        guard !aiGenerating else { return }
        aiGenerating = true
        let name = effectiveCalligraphyText
        let aiStyle = calligraphy.aiStyle
        let aiProfession = calligraphy.aiProfession
        let inkHex = calligraphy.inkHex
        Task {
            do {
                let png = try await CalligraphyEngine.generateAISignaturePNG(name: name, style: aiStyle, profession: aiProfession, inkHex: inkHex, apiKey: apiKey)
                let filename = "ai-sig-\(UUID().uuidString.prefix(8)).png"
                let dest = AppPaths.mediaDirectory.appendingPathComponent(filename)
                try png.write(to: dest, options: .atomic)
                self.aiGenerating = false
                self.calligraphy.aiFilename = filename
                self.calligraphy.mode = .ai
                self.calligraphy.appliedToMail = true
                self.lastCalligraphyKey = ""
                self.rebuildPreview()
                self.scheduleSave()
                self.showToast(L.t("cal.ai.ok"))
            } catch {
                self.aiGenerating = false
                self.showToast(L.t("cal.ai.err.net", error.localizedDescription))
            }
        }
    }

    func exportPhotologoPack() {
        rebuildCalligraphyIfNeeded()
        guard let sigPNG = cachedCalligraphyPNG ?? CalligraphyEngine.renderCalligraphyPNG(
            text: effectiveCalligraphyText,
            font: calligraphy.font,
            flourish: calligraphy.flourish,
            sizePx: max(56, calligraphy.sizePx),
            angleDeg: calligraphy.angleDeg,
            inkHex: "#141418",
            scale: 4.0,
            progress: 1.0
        ) else { return }
        if let dir = MailInstaller.exportPhotologoPack(
            signaturePNG: sigPNG,
            calligraphy: calligraphy,
            photologo: photologo,
            displayName: effectiveCalligraphyText
        ) {
            showToast(L.t("pl.pack.ok", dir.lastPathComponent))
        }
    }

    func exportTeamCSV() {
        if let res = MailInstaller.exportTeamCSVBatch(
            templateId: templateId,
            baseInfo: info,
            visual: visual,
            motion: motion,
            style: style,
            addons: addons,
            customImageDataURI: cachedCustomImageDataURI,
            isDarkMail: mailBg == .dark
        ) {
            showToast(L.t("inst.team.ok", res.count, res.folder.lastPathComponent))
        } else {
            showToast(L.t("inst.team.err"))
        }
    }

    private func rebuildVisualSwatchIfNeeded() {
        if visual.type == .none {
            lastSwatchKey = "none"
            cachedVisualSwatchImage = nil
            return
        }
        let initials = SignatureRenderer.initials(of: info.name)
        let key = "\(visual.type.rawValue)|\(visual.customImageFilename ?? "")|\(visual.shape.rawValue)|\(Int(visual.radiusPercent))|\(Int(visual.zoomPercent))|\(Int(visual.offsetX * 10))|\(Int(visual.offsetY * 10))|\(visual.border.rawValue)|\(visual.borderColor.rawValue)|\(visual.filter.rawValue)|\(visual.logoBg.rawValue)|\(style.colorHex)|\(initials)|\(effectiveIsDarkUI)"
        guard key != lastSwatchKey else { return }
        lastSwatchKey = key
        var swatchVisual = visual
        swatchVisual.size = 58
        if let cg = ImageProcessor.bakeStyledVisualCGImage(
            cachedSourceCG: cachedCustomCGImage,
            sourceImageData: cachedCustomImageData,
            visual: swatchVisual,
            accentHex: style.colorHex,
            initials: initials,
            isDarkMail: effectiveIsDarkUI
        ) {
            cachedVisualSwatchImage = NSImage(cgImage: cg, size: NSSize(width: 58, height: visual.shape == .portrait ? 72 : 58))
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
            cachedCustomCGImage = ImageProcessor.decodeCGImage(from: normalized)
            cachedCustomImageDataURI = ImageProcessor.compactWebDataURI(from: normalized)
            isBootstrapping = true
            visual.customImageFilename = filename
            visual.customImageDisplayName = url.lastPathComponent
            if visual.type == .none || visual.type == .mono { visual.type = .photo }
            // Auto-centrage immédiat sur le visage / les yeux si une photo portrait est importée
            if visual.type == .photo, let face = ImageProcessor.detectFaceCenterOffset(imageData: normalized) {
                visual.offsetX = face.offsetX
                visual.offsetY = face.offsetY
                visual.zoomPercent = max(visual.zoomPercent, face.suggestedZoom)
            } else {
                visual.offsetX = 0
                visual.offsetY = 0
            }
            isBootstrapping = false
            rebuildPreview()
            scheduleSave()
            showToast(L.t("toast.img.ok", url.lastPathComponent))
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func autoCenterFace() {
        guard let imgData = cachedCustomImageData else {
            visual.offsetX = 0
            visual.offsetY = 0
            showToast(L.t("vis.face.none"))
            return
        }
        if let face = ImageProcessor.detectFaceCenterOffset(imageData: imgData) {
            isBootstrapping = true
            visual.offsetX = face.offsetX
            visual.offsetY = face.offsetY
            visual.zoomPercent = face.suggestedZoom
            isBootstrapping = false
            rebuildPreview()
            scheduleSave()
            showToast(L.t("vis.face.ok"))
        } else {
            showToast(L.t("vis.face.none"))
        }
    }

    func resetVisualPosition() {
        isBootstrapping = true
        visual.offsetX = 0
        visual.offsetY = 0
        visual.zoomPercent = 100
        isBootstrapping = false
        rebuildPreview()
        scheduleSave()
    }

    func resetDemoVisual() {
        cachedCustomImageData = nil
        cachedCustomCGImage = nil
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
            cachedCustomCGImage = nil
            cachedCustomImageDataURI = nil
            return
        }
        // Sécurité : un seul segment de nom de fichier strictement confiné dans Media/
        let safeName = URL(fileURLWithPath: fn).lastPathComponent
        guard !safeName.isEmpty, safeName != ".", safeName != "..", safeName == fn else {
            cachedCustomImageData = nil
            cachedCustomCGImage = nil
            cachedCustomImageDataURI = nil
            return
        }
        let mediaRoot = AppPaths.mediaDirectory.standardizedFileURL
        let url = mediaRoot.appendingPathComponent(safeName).standardizedFileURL
        guard url.path.hasPrefix(mediaRoot.path + "/") else { return }
        if let data = try? Data(contentsOf: url), data.count <= 8 * 1024 * 1024 {
            cachedCustomImageData = data
            cachedCustomCGImage = ImageProcessor.decodeCGImage(from: data)
            cachedCustomImageDataURI = ImageProcessor.compactWebDataURI(from: data)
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

    // MARK: - Export & Copie multi-clients

    var gmailOptimizedHTMLCharCount: Int {
        MailInstaller.buildGmailOptimizedHTML(cachedSignatureHTML).count
    }

    var plainTextSignature: String {
        MailInstaller.buildPlainTextSignature(info: info, addons: addons, style: style)
    }

    /// Rendu statique Image 1 compatible Microsoft Outlook (Word/MSO).
    private func renderOutlookFragment() -> String {
        let calURIForMail = calligraphy.appliedToMail ? cachedCalligraphyDataURI : nil
        return SignatureRenderer.renderSignatureFragment(
            templateId: templateId,
            info: info,
            visual: visual,
            motion: motion,
            style: style,
            customImageDataURI: cachedCustomImageDataURI,
            isDarkMail: mailBg == .dark,
            outlookFrame1: true,
            calligraphyDataURI: calURIForMail,
            calligraphyHeightPx: Int(calligraphy.sizePx),
            addons: addons
        )
    }

    func copyRich() {
        MailInstaller.copyRichSignature(htmlFragment: cachedSignatureHTML, plainFallback: plainTextSignature)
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

    func copyPlainText() {
        MailInstaller.copyPlainText(plainTextSignature)
        showToast(L.t("toast.copied.plain"))
    }

    func copyForGmail() {
        let count = MailInstaller.copyForGmail(htmlFragment: cachedSignatureHTML, plainFallback: plainTextSignature)
        showToast(L.t("toast.copied.gmail", count))
    }

    func copyForSpark() {
        let optimized = MailInstaller.buildGmailOptimizedHTML(cachedSignatureHTML)
        MailInstaller.copyRawHTML(optimized)
        showToast(L.t("toast.copied.spark"))
    }

    func copyForWebmail() {
        let optimized = MailInstaller.buildGmailOptimizedHTML(cachedSignatureHTML)
        MailInstaller.copyRichSignature(htmlFragment: optimized, plainFallback: plainTextSignature)
        showToast(L.t("toast.copied.rich"))
    }

    func copyForIOSMail() {
        let optimized = MailInstaller.buildGmailOptimizedHTML(cachedSignatureHTML)
        MailInstaller.copyRichSignature(htmlFragment: optimized, plainFallback: plainTextSignature)
        showToast(L.t("toast.copied.rich"))
    }

    func exportOutlookPack() {
        let outlookHTML = renderOutlookFragment()
        if let dir = MailInstaller.exportOutlookPack(
            htmlFragment: outlookHTML,
            plainFallback: plainTextSignature,
            info: info,
            maxWidth: style.maxWidth
        ) {
            showToast(L.t("toast.export.outlook", dir.lastPathComponent))
        }
    }

    func exportStandaloneClientHTML(clientTag: String) {
        let frag = (clientTag == "outlook") ? renderOutlookFragment() : cachedSignatureHTML
        if let file = MailInstaller.exportStandaloneHTML(clientTag: clientTag, htmlFragment: frag, info: info) {
            showToast(L.t("toast.export.htmlfile", file.lastPathComponent))
        }
    }

    func installInDefaultMailClient() {
        defaultMailClient = MailInstaller.detectDefaultMailClient()
        switch defaultMailClient.client {
        case .appleMail:
            installToAppleMail()
        case .outlook:
            exportOutlookPack()
        case .thunderbird:
            exportStandaloneClientHTML(clientTag: "thunderbird")
        case .spark:
            copyForSpark()
        case .gmail:
            copyForGmail()
        case .webmail, .iosMail, .teamCSV:
            copyForWebmail()
        }
    }

    func installToAppleMail() {
        let sigLabel = L.t(currentTemplate.nameKey)
        let outcome = MailInstaller.installToAppleMail(
            htmlFragment: cachedSignatureHTML,
            plainFallback: plainTextSignature,
            signatureName: sigLabel
        )
        switch outcome {
        case .installed(let name, _):
            showToast(L.t("toast.applemail.installed", name))
        case .copiedOnly:
            showToast(L.t("toast.copied.rich"))
        case .exportedFile:
            showToast(L.t("toast.applemail.ok"))
        case .cancelled:
            break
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
        rebuildCalligraphyIfNeeded()
        let gifData: Data? = {
            if let sigPNG = cachedCalligraphyPNG,
               let realGIF = CalligraphyEngine.generateAnimatedSignatureGIF(
                signaturePNG: sigPNG,
                duration: motion.duration,
                loopInfinite: motion.loopInfinite
               ) {
                return realGIF
            }
            return ImageProcessor.generateCalligraphyGIF(
                accentHex: style.colorHex,
                brushStyle: style.signStyle == .none ? .plume : style.signStyle,
                duration: motion.duration,
                loopInfinite: motion.loopInfinite
            )
        }()
        guard let data = gifData else { return }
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
            calligraphy: calligraphy,
            photologo: photologo,
            addons: addons,
            savedSignatures: savedSignatures
        )
        let item = DispatchWorkItem {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: AppPaths.stateFile, options: .atomic)
            }
        }
        saveWorkItem = item
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.90, execute: item)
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
        if let cal = saved.calligraphy { calligraphy = cal }
        if let pl = saved.photologo { photologo = pl }
        if let ad = saved.addons { addons = ad }
        savedSignatures = saved.savedSignatures
    }
}

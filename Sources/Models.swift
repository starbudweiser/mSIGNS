// mSIGNS — Modèles de données purs, sérialisables et sans effet de bord.
import Foundation

enum EditorStep: String, CaseIterable, Identifiable {
    case templates, info, visual, calligraphy, photologo, motion, style, social, addons, install
    var id: String { rawValue }
}

enum TemplateCategory: String, CaseIterable, Identifiable, Codable {
    case corporate, artistic, trades, saved
    var id: String { rawValue }
}

enum VisualType: String, CaseIterable, Codable, Identifiable {
    case photo, logo, mono, none
    var id: String { rawValue }
}

enum VisualShape: String, CaseIterable, Codable, Identifiable {
    case circle, squircle, rounded, square, portrait, hex
    var id: String { rawValue }
}

enum VisualBorderStyle: String, CaseIterable, Codable, Identifiable {
    case none, thin, thick, doubleRing
    var id: String { rawValue }
}

enum VisualBorderColor: String, CaseIterable, Codable, Identifiable {
    case accent, neutral, gold, contrast
    var id: String { rawValue }
}

enum VisualFilter: String, CaseIterable, Codable, Identifiable {
    case none, bw, warm, crisp
    var id: String { rawValue }
}

enum LogoBackground: String, CaseIterable, Codable, Identifiable {
    case auto, light, dark, accent
    var id: String { rawValue }
}

enum MailFontFamily: String, CaseIterable, Codable, Identifiable {
    case sans, editorial, humanist, mono
    var id: String { rawValue }

    var cssStack: String {
        switch self {
        case .sans: return "-apple-system, BlinkMacSystemFont, 'Helvetica Neue', Arial, sans-serif"
        case .editorial: return "Georgia, 'Times New Roman', serif"
        case .humanist: return "'Trebuchet MS', Optima, 'Segoe UI', sans-serif"
        case .mono: return "'SF Mono', Menlo, Consolas, 'Courier New', monospace"
        }
    }
}

enum LayoutDensity: String, CaseIterable, Codable, Identifiable {
    case compact, balanced, airy
    var id: String { rawValue }

    var pad: Int {
        switch self {
        case .compact: return 8
        case .balanced: return 11
        case .airy: return 15
        }
    }
}

enum CalligraphyStyle: String, CaseIterable, Codable, Identifiable {
    case plume, pinceau, none
    var id: String { rawValue }
}

enum SeparatorStyle: String, CaseIterable, Codable, Identifiable {
    case solid, doubleLine, dashed, accent
    var id: String { rawValue }
}

enum SocialStyle: String, CaseIterable, Codable, Identifiable {
    case icons, pills, links
    var id: String { rawValue }
}

enum SocialNetwork: String, CaseIterable, Codable, Identifiable {
    case linkedin, github, instagram, flickr, vimeo, youtube, whatsapp, x, portfolio
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .linkedin: return "LinkedIn"
        case .github: return "GitHub"
        case .instagram: return "Instagram"
        case .flickr: return "Flickr"
        case .vimeo: return "Vimeo"
        case .youtube: return "YouTube"
        case .whatsapp: return "WhatsApp"
        case .x: return "X / Twitter"
        case .portfolio: return "Portfolio"
        }
    }

    var defaultURL: String {
        switch self {
        case .linkedin: return "https://linkedin.com/in/"
        case .github: return "https://github.com/"
        case .instagram: return "https://instagram.com/"
        case .flickr: return "https://flickr.com/photos/"
        case .vimeo: return "https://vimeo.com/"
        case .youtube: return "https://youtube.com/@"
        case .whatsapp: return "https://wa.me/"
        case .x: return "https://x.com/"
        case .portfolio: return "https://"
        }
    }
}

enum InkAnimationMode: String, CaseIterable, Codable, Identifiable {
    case draw, staticInk, none
    var id: String { rawValue }
}

enum LogoAnimationMode: String, CaseIterable, Codable, Identifiable {
    case none, shimmer, ring
    var id: String { rawValue }
}

enum MailPreviewBg: String, CaseIterable, Identifiable {
    case light, dark
    var id: String { rawValue }
}

enum PreviewViewport: String, CaseIterable, Identifiable {
    case desktop, mobile
    var id: String { rawValue }
}

enum PreviewViewMode: String, CaseIterable, Identifiable {
    case preview, outlook, html
    var id: String { rawValue }
}

enum PreviewStageMode: String, CaseIterable, Identifiable {
    case mail, zoomAnim, photoDark, photoLight, pngTransparent
    var id: String { rawValue }
}

enum InstallClientGuide: String, CaseIterable, Identifiable {
    case appleMail, gmail, outlook, thunderbird, spark, webmail, iosMail, teamCSV
    var id: String { rawValue }
}

// MARK: - Studio Calligraphie (Artlogo), Photologo, Générateur IA & Modules (MySignature + Signature Hound)

enum CalligraphyStudioMode: String, CaseIterable, Codable, Identifiable {
    case fonts, ai, draw
    var id: String { rawValue }
}

/// Les 6 typographies calligraphiques OFL sélectionnées et embarquées hors ligne (#02, #13, #20, #26, #27, #36).
enum CalligraphyFontChoice: String, CaseIterable, Codable, Identifiable {
    case herr, allura, tangerine, arizonia, mrdafoe, whisper
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .herr: return "Herr Von Muellerhoff"
        case .allura: return "Allura"
        case .tangerine: return "Tangerine"
        case .arizonia: return "Arizonia"
        case .mrdafoe: return "Mr Dafoe"
        case .whisper: return "Whisper"
        }
    }

    var fileName: String {
        switch self {
        case .herr: return "HerrVonMuellerhoff-Regular.ttf"
        case .allura: return "Allura-Regular.ttf"
        case .tangerine: return "Tangerine-Bold.ttf"
        case .arizonia: return "Arizonia-Regular.ttf"
        case .mrdafoe: return "MrDafoe-Regular.ttf"
        case .whisper: return "Whisper-Regular.ttf"
        }
    }

    var postScriptName: String {
        switch self {
        case .herr: return "HerrVonMuellerhoff-Regular"
        case .allura: return "Allura-Regular"
        case .tangerine: return "Tangerine-Bold"
        case .arizonia: return "Arizonia-Regular"
        case .mrdafoe: return "MrDafoe-Regular"
        case .whisper: return "Whisper-Regular"
        }
    }

    var sizeMultiplier: CGFloat {
        switch self {
        case .herr: return 1.28
        case .allura: return 1.02
        case .tangerine: return 1.28
        case .arizonia: return 0.96
        case .mrdafoe: return 1.00
        case .whisper: return 1.08
        }
    }

    var tagKey: String { "cal.tag.\(rawValue)" }
}

enum CalligraphyFlourish: String, CaseIterable, Codable, Identifiable {
    case sweep, tail, doubleLine, none
    var id: String { rawValue }
}

enum AISignatureStyle: String, CaseIterable, Codable, Identifiable {
    case artlogo, photologo, minimalist, executive
    var id: String { rawValue }
}

enum AIProfessionDomain: String, CaseIterable, Codable, Identifiable {
    case creative, realEstateLaw, businessAuto, gastronomy, craftBeauty, health, techScience, artsEvents
    var id: String { rawValue }

    var professions: [AIProfessionChoice] {
        AIProfessionChoice.allCases.filter { $0.domain == self }
    }
}

enum AIProfessionChoice: String, CaseIterable, Codable, Identifiable {
    case general
    // Image, Cinéma & Création
    case photographer, filmmaker, artDirector, architect
    // Immobilier, Droit & Finance
    case realEstate, lawyer, notary, financialAdvisor
    // Commerce, Auto & Business
    case salesExec, carDealer, ceoFounder, consultant
    // Gastronomie & Hôtellerie
    case chef, pastryChef, sommelier, hospitality
    // Artisanat, Mode & Beauté
    case florist, jeweler, fashionStylist, hairBeauty
    // Santé & Bien-Être
    case doctor, osteopath, therapist, fitnessCoach
    // Tech, Ingénierie & Sciences
    case developer, startupFounder, researcher, aiCyber
    // Art, Musique & Événementiel
    case musician, artistTattoo, eventPlanner, writerJournalist

    var id: String { rawValue }

    var domain: AIProfessionDomain? {
        switch self {
        case .general: return nil
        case .photographer, .filmmaker, .artDirector, .architect: return .creative
        case .realEstate, .lawyer, .notary, .financialAdvisor: return .realEstateLaw
        case .salesExec, .carDealer, .ceoFounder, .consultant: return .businessAuto
        case .chef, .pastryChef, .sommelier, .hospitality: return .gastronomy
        case .florist, .jeweler, .fashionStylist, .hairBeauty: return .craftBeauty
        case .doctor, .osteopath, .therapist, .fitnessCoach: return .health
        case .developer, .startupFounder, .researcher, .aiCyber: return .techScience
        case .musician, .artistTattoo, .eventPlanner, .writerJournalist: return .artsEvents
        }
    }

    /// Directive calligraphique injectée dans le prompt IA Gemini pour adapter le geste au métier.
    var aiPromptDirective: String {
        switch self {
        case .general: return ""
        case .photographer: return "tailored for a fine-art photographer, airy gallery balance, delicate fine-nib stroke suited for photo watermarks"
        case .filmmaker: return "tailored for a cinema director and videographer, bold dramatic sweeping flourish with theatrical elegance"
        case .artDirector: return "tailored for a luxury creative and art director, high-fashion editorial rhythm and sculptural capitals"
        case .architect: return "tailored for a contemporary architect, crisp disciplined slanted penmanship with razor-clean proportions"
        case .realEstate: return "tailored for a luxury real estate advisor, prestigious confident estate-agency signature with polished underline"
        case .lawyer: return "tailored for an attorney at law, authoritative classical fountain-pen calligraphy, dignified and timeless"
        case .notary: return "tailored for a notary public, refined heritage script with stately measured flourish"
        case .financialAdvisor: return "tailored for a private wealth and finance advisor, understated executive precision and restraint"
        case .salesExec: return "tailored for a dynamic sales executive, energetic forward-leaning motion and decisive underline"
        case .carDealer: return "tailored for a luxury automotive specialist, aerodynamic speed slant and sleek sporty sweep"
        case .ceoFounder: return "tailored for a CEO and company founder, charismatic commanding stroke, minimal yet unmistakable"
        case .consultant: return "tailored for a strategy consultant, smart modern cursive, sharp clarity and balanced cadence"
        case .chef: return "tailored for a Michelin-level culinary chef, expressive artisanal hand with warm French bistro-gastronomy flair"
        case .pastryChef: return "tailored for a master pastry chef and chocolatier, silky ribbon-like loops and refined Parisian grace"
        case .sommelier: return "tailored for a sommelier and winemaker, classic vineyard-label calligraphy with aristocratic flourishes"
        case .hospitality: return "tailored for a boutique hotelier and concierge, welcoming grand-palace stationery refinement"
        case .florist: return "tailored for a botanical florist and floral designer, organic graceful curves with delicate petal-light hairlines"
        case .jeweler: return "tailored for a haute joaillerie jeweler and watchmaker, ultra-fine diamond-engraved precision and poise"
        case .fashionStylist: return "tailored for a couture fashion stylist, elongated runway silhouette strokes and Parisian chic"
        case .hairBeauty: return "tailored for a beauty and hair salon studio, glamorous smooth sweeping signature with soft flow"
        case .doctor: return "tailored for a medical specialist, clean reassuring legible script with calm professional restraint"
        case .osteopath: return "tailored for a wellness practitioner and osteopath, fluid harmonious continuous line with gentle balance"
        case .therapist: return "tailored for a therapist and coach, warm approachable organic handwriting, serene and open"
        case .fitnessCoach: return "tailored for a performance and sports coach, bold kinetic forward slant with energetic brush finish"
        case .developer: return "tailored for a software engineer and technologist, sleek minimalist mono-weight modern pen stroke"
        case .startupFounder: return "tailored for a tech startup founder, contemporary crisp signature, fast confident rhythm without excess ornament"
        case .researcher: return "tailored for an academic researcher and author, intellectual fountain-pen hand with classic legibility"
        case .aiCyber: return "tailored for an AI and cybersecurity expert, razor-sharp futuristic minimalism with subtle geometric tension"
        case .musician: return "tailored for a musician, composer or DJ, lyrical rhythmic flow with expressive musical sweep"
        case .artistTattoo: return "tailored for a fine-art painter or tattoo artist, expressive ink-nib character and bold artistic signature flair"
        case .eventPlanner: return "tailored for a luxury wedding and event planner, romantic sweeping stationery calligraphy"
        case .writerJournalist: return "tailored for an author and journalist, literary classic fountain-pen book-signing signature"
        }
    }
}

struct CalligraphyStudioConfig: Codable, Equatable {
    var mode: CalligraphyStudioMode = .fonts
    var font: CalligraphyFontChoice = .herr
    var customText: String = ""
    var flourish: CalligraphyFlourish = .sweep
    var sizePx: Double = 46
    var angleDeg: Double = -1.5
    var inkHex: String = "#c6362f"
    var appliedToMail: Bool = false
    var drawnFilename: String? = nil
    var aiFilename: String? = nil
    var aiStyle: AISignatureStyle = .artlogo
    var aiProfession: AIProfessionChoice = .general

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decodeIfPresent(CalligraphyStudioMode.self, forKey: .mode) ?? .fonts
        font = try c.decodeIfPresent(CalligraphyFontChoice.self, forKey: .font) ?? .herr
        customText = try c.decodeIfPresent(String.self, forKey: .customText) ?? ""
        flourish = try c.decodeIfPresent(CalligraphyFlourish.self, forKey: .flourish) ?? .sweep
        sizePx = try c.decodeIfPresent(Double.self, forKey: .sizePx) ?? 46
        angleDeg = try c.decodeIfPresent(Double.self, forKey: .angleDeg) ?? -1.5
        inkHex = try c.decodeIfPresent(String.self, forKey: .inkHex) ?? "#c6362f"
        appliedToMail = try c.decodeIfPresent(Bool.self, forKey: .appliedToMail) ?? false
        drawnFilename = try c.decodeIfPresent(String.self, forKey: .drawnFilename)
        aiFilename = try c.decodeIfPresent(String.self, forKey: .aiFilename)
        aiStyle = try c.decodeIfPresent(AISignatureStyle.self, forKey: .aiStyle) ?? .artlogo
        aiProfession = try c.decodeIfPresent(AIProfessionChoice.self, forKey: .aiProfession) ?? .general
    }
}

enum PhotologoOrnament: String, CaseIterable, Codable, Identifiable {
    case none, line, aperture, frame
    var id: String { rawValue }
}

enum PhotologoInkMode: String, CaseIterable, Codable, Identifiable {
    case auto, white, black, gold
    var id: String { rawValue }
}

enum PhotologoPosition: String, CaseIterable, Codable, Identifiable {
    case bottomLeft, center, bottomRight
    var id: String { rawValue }
}

struct PhotologoConfig: Codable, Equatable {
    var subtitle: String = "PHOTOGRAPHY & DESIGN"
    var ornament: PhotologoOrnament = .aperture
    var inkMode: PhotologoInkMode = .auto
    var position: PhotologoPosition = .bottomRight
    var opacityPercent: Double = 88
}

enum SocialIconShape: String, CaseIterable, Codable, Identifiable {
    case rounded, circle, square, outline
    var id: String { rawValue }
}

enum LegalPreset: String, CaseIterable, Codable, Identifiable {
    case confid, rgpd, resp, custom
    var id: String { rawValue }
}

struct CustomFieldItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var label: String
    var value: String
}

struct AddonsConfig: Codable, Equatable {
    var signoffEnabled: Bool = false
    var signoffText: String = "Bien cordialement,"
    var socialShape: SocialIconShape = .rounded
    var customFields: [CustomFieldItem] = []
    var videoEnabled: Bool = false
    var videoText: String = "Rejoindre ma visio"
    var videoURL: String = "https://meet.google.com/"
    var badgesEnabled: Bool = false
    var badgeLabels: [String] = ["App Store", "Flickr Pro", "GitHub"]
    var greenEnabled: Bool = false
    var greenText: String = ""
    var legalPreset: LegalPreset = .confid
    var legalCustomText: String = ""
}

struct SignatureInfo: Codable, Equatable {
    var name: String = "Stéphan Laurent"
    var role: String = "Directeur de création & Architecte logiciel"
    var company: String = "Atelier Nord"
    var address: String = ""
    var email: String = "stephan@atelier-nord.fr"
    var phone: String = "+33 6 42 18 90 14"
    var web: String = "atelier-nord.fr"
    var city: String = "Lyon, France"
    var tagline: String = "Outils macOS natifs et design de précision."
    var cta: String = "Réserver un créneau"
    var ctaURL: String = "https://atelier-nord.fr/contact"
    var banner: String = "Collection Desktop Mac Toolkit 2026 disponible"
    var banner2: String = "Nouveauté : mSIGNS pour Apple Mail & Gmail"
    var originLabel: String = ""

    enum CodingKeys: String, CodingKey {
        case name, role, company, address, email, phone, web, city, tagline, cta, ctaURL, banner, banner2, originLabel
    }

    init(
        name: String = "Stéphan Laurent",
        role: String = "Directeur de création & Architecte logiciel",
        company: String = "Atelier Nord",
        address: String = "",
        email: String = "stephan@atelier-nord.fr",
        phone: String = "+33 6 42 18 90 14",
        web: String = "atelier-nord.fr",
        city: String = "Lyon, France",
        tagline: String = "Outils macOS natifs et design de précision.",
        cta: String = "Réserver un créneau",
        ctaURL: String = "https://atelier-nord.fr/contact",
        banner: String = "Collection Desktop Mac Toolkit 2026 disponible",
        banner2: String = "Nouveauté : mSIGNS pour Apple Mail & Gmail",
        originLabel: String = ""
    ) {
        self.name = name; self.role = role; self.company = company; self.address = address
        self.email = email; self.phone = phone; self.web = web; self.city = city
        self.tagline = tagline; self.cta = cta; self.ctaURL = ctaURL
        self.banner = banner; self.banner2 = banner2; self.originLabel = originLabel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? ""
        company = try c.decodeIfPresent(String.self, forKey: .company) ?? ""
        address = try c.decodeIfPresent(String.self, forKey: .address) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        phone = try c.decodeIfPresent(String.self, forKey: .phone) ?? ""
        web = try c.decodeIfPresent(String.self, forKey: .web) ?? ""
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        tagline = try c.decodeIfPresent(String.self, forKey: .tagline) ?? ""
        cta = try c.decodeIfPresent(String.self, forKey: .cta) ?? ""
        ctaURL = try c.decodeIfPresent(String.self, forKey: .ctaURL) ?? ""
        banner = try c.decodeIfPresent(String.self, forKey: .banner) ?? ""
        banner2 = try c.decodeIfPresent(String.self, forKey: .banner2) ?? ""
        originLabel = try c.decodeIfPresent(String.self, forKey: .originLabel) ?? ""
    }
}

struct VisualConfig: Codable, Equatable {
    var type: VisualType = .photo
    var customImageFilename: String? = nil
    var customImageDisplayName: String? = nil
    var shape: VisualShape = .circle
    var radiusPercent: Double = 50
    var size: Double = 64
    var zoomPercent: Double = 100
    var offsetX: Double = 0
    var offsetY: Double = 0
    var border: VisualBorderStyle = .thin
    var borderColor: VisualBorderColor = .accent
    var filter: VisualFilter = .none
    var logoBg: LogoBackground = .auto

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(VisualType.self, forKey: .type) ?? .photo
        customImageFilename = try c.decodeIfPresent(String.self, forKey: .customImageFilename)
        customImageDisplayName = try c.decodeIfPresent(String.self, forKey: .customImageDisplayName)
        shape = try c.decodeIfPresent(VisualShape.self, forKey: .shape) ?? .circle
        radiusPercent = try c.decodeIfPresent(Double.self, forKey: .radiusPercent) ?? 50
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? 64
        zoomPercent = try c.decodeIfPresent(Double.self, forKey: .zoomPercent) ?? 100
        offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX) ?? 0
        offsetY = try c.decodeIfPresent(Double.self, forKey: .offsetY) ?? 0
        border = try c.decodeIfPresent(VisualBorderStyle.self, forKey: .border) ?? .thin
        borderColor = try c.decodeIfPresent(VisualBorderColor.self, forKey: .borderColor) ?? .accent
        filter = try c.decodeIfPresent(VisualFilter.self, forKey: .filter) ?? .none
        logoBg = try c.decodeIfPresent(LogoBackground.self, forKey: .logoBg) ?? .auto
    }
}

struct MotionConfig: Codable, Equatable {
    var enabled: Bool = true
    var ink: InkAnimationMode = .draw
    var logo: LogoAnimationMode = .shimmer
    var dynBanner: Bool = false
    var ctaPulse: Bool = false
    var duration: Double = 2.6
    var loopInfinite: Bool = true
}

struct StyleConfig: Codable, Equatable {
    var colorHex: String = "#c6362f"
    var font: MailFontFamily = .sans
    var maxWidth: Int = 540
    var density: LayoutDensity = .balanced
    var signStyle: CalligraphyStyle = .plume
    var sep: SeparatorStyle = .solid
    var showCta: Bool = true
    var showBanner: Bool = false
    var showLegal: Bool = false
    var socStyle: SocialStyle = .icons
    var activeSocials: Set<SocialNetwork> = [.linkedin, .github, .instagram]
    var socialURLs: [String: String] = [
        SocialNetwork.linkedin.rawValue: "https://linkedin.com/in/atelier-nord",
        SocialNetwork.github.rawValue: "https://github.com/starbudweiser",
        SocialNetwork.instagram.rawValue: "https://instagram.com/atelier.nord",
        SocialNetwork.flickr.rawValue: "https://flickr.com/photos/atelier-nord"
    ]
}

struct TemplateSpec: Identifiable, Equatable {
    let id: String
    let category: TemplateCategory
    let animated: Bool
    let defaultColor: String
    let defaultFont: MailFontFamily

    var nameKey: String { "tpl.\(id).name" }
    var descKey: String { "tpl.\(id).desc" }
}

struct SavedSignature: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var templateId: String
    var info: SignatureInfo
    var visual: VisualConfig
    var motion: MotionConfig
    var style: StyleConfig
    var updatedAt: Date = Date()
}

struct RandomLocks: Equatable {
    var template: Bool = false
    var color: Bool = false
    var font: Bool = false
    var visual: Bool = false
}

struct HistorySnapshot: Identifiable, Equatable {
    let id = UUID()
    let index: Int
    let templateId: String
    let shortTitle: String
    let style: StyleConfig
    let visual: VisualConfig
    let motion: MotionConfig
}

struct HealthCheckItem: Identifiable, Equatable {
    let id = UUID()
    let ok: Bool
    let title: String
    let detail: String
    let pill: String
}

struct HealthReport: Equatable {
    let items: [HealthCheckItem]
    let htmlSizeBytes: Int
    let socialCount: Int

    var passedCount: Int { items.filter(\.ok).count }
    var totalCount: Int { items.count }
    var allPassed: Bool { passedCount == totalCount }
}

enum ImportSourceKind: String, CaseIterable, Identifiable {
    case appleMail, sentEmails, contacts, clipboardHTML
    var id: String { rawValue }
}

struct DetectedImportItem: Identifiable, Equatable {
    let id = UUID()
    let source: ImportSourceKind
    let title: String
    let meta: String
    let badge: String
    let extracted: SignatureInfo
    let detectedSocials: [SocialNetwork: String]
}

struct SignaturePalette {
    let nameKey: String
    let hex: String

    static let all: [SignaturePalette] = [
        .init(nameKey: "pal.vermilion", hex: "#c6362f"),
        .init(nameKey: "pal.ocean", hex: "#0369a1"),
        .init(nameKey: "pal.emerald", hex: "#0f766e"),
        .init(nameKey: "pal.bronze", hex: "#9a6b2f"),
        .init(nameKey: "pal.indigo", hex: "#4f46e5"),
        .init(nameKey: "pal.plum", hex: "#7c3aed"),
        .init(nameKey: "pal.carmine", hex: "#be185d"),
        .init(nameKey: "pal.slate", hex: "#334155")
    ]
}

enum TemplateCatalog {
    static let all: [TemplateSpec] = [
        // 10 Corporate Classics
        TemplateSpec(id: "swiss-minimal", category: .corporate, animated: false, defaultColor: "#0369a1", defaultFont: .sans),
        TemplateSpec(id: "exec-minimal", category: .corporate, animated: false, defaultColor: "#1e3a5f", defaultFont: .sans),
        TemplateSpec(id: "finance-matrix", category: .corporate, animated: false, defaultColor: "#1e40af", defaultFont: .editorial),
        TemplateSpec(id: "duo-photo-logo", category: .corporate, animated: false, defaultColor: "#0f766e", defaultFont: .sans),
        TemplateSpec(id: "sales-cta", category: .corporate, animated: false, defaultColor: "#047857", defaultFont: .humanist),
        TemplateSpec(id: "legal-counsel", category: .corporate, animated: false, defaultColor: "#475569", defaultFont: .editorial),
        TemplateSpec(id: "tech-split", category: .corporate, animated: false, defaultColor: "#4f46e5", defaultFont: .sans),
        TemplateSpec(id: "horizontal-bar", category: .corporate, animated: false, defaultColor: "#0284c7", defaultFont: .sans),
        TemplateSpec(id: "advisory-card", category: .corporate, animated: false, defaultColor: "#b45309", defaultFont: .humanist),
        TemplateSpec(id: "executive-reply", category: .corporate, animated: false, defaultColor: "#334155", defaultFont: .sans),
        // 12 Design d'Auteur (concepts originaux : cinéma, photo, presse, billet, suisse, Bauhaus, terminal…)
        TemplateSpec(id: "design-filmstrip", category: .artistic, animated: true, defaultColor: "#d97706", defaultFont: .mono),
        TemplateSpec(id: "design-viewfinder", category: .artistic, animated: true, defaultColor: "#dc2626", defaultFont: .sans),
        TemplateSpec(id: "design-magazine-cover", category: .artistic, animated: false, defaultColor: "#c6362f", defaultFont: .editorial),
        TemplateSpec(id: "design-ticket", category: .artistic, animated: false, defaultColor: "#c2410c", defaultFont: .mono),
        TemplateSpec(id: "design-clapperboard", category: .artistic, animated: true, defaultColor: "#eab308", defaultFont: .sans),
        TemplateSpec(id: "design-contact-sheet", category: .artistic, animated: true, defaultColor: "#d97706", defaultFont: .sans),
        TemplateSpec(id: "design-polaroid", category: .artistic, animated: false, defaultColor: "#2563eb", defaultFont: .sans),
        TemplateSpec(id: "design-swiss-poster", category: .artistic, animated: false, defaultColor: "#dc2626", defaultFont: .sans),
        TemplateSpec(id: "design-geometric", category: .artistic, animated: false, defaultColor: "#1d4ed8", defaultFont: .sans),
        TemplateSpec(id: "design-monogram", category: .artistic, animated: false, defaultColor: "#a1824a", defaultFont: .editorial),
        TemplateSpec(id: "design-paraphe", category: .artistic, animated: true, defaultColor: "#1e3a5f", defaultFont: .sans),
        TemplateSpec(id: "design-terminal", category: .artistic, animated: false, defaultColor: "#22c55e", defaultFont: .mono),
        // 8 Métiers d'Auteur (immobilier, gastronomie, automobile, fleuriste, avocat, architecte, audio, santé)
        TemplateSpec(id: "pro-realestate", category: .trades, animated: false, defaultColor: "#b48a3e", defaultFont: .editorial),
        TemplateSpec(id: "pro-chef", category: .trades, animated: false, defaultColor: "#9f2b2b", defaultFont: .editorial),
        TemplateSpec(id: "pro-automotive", category: .trades, animated: false, defaultColor: "#e11d48", defaultFont: .sans),
        TemplateSpec(id: "pro-florist", category: .trades, animated: false, defaultColor: "#2f6f4e", defaultFont: .editorial),
        TemplateSpec(id: "pro-lawyer", category: .trades, animated: false, defaultColor: "#1e3a5f", defaultFont: .editorial),
        TemplateSpec(id: "pro-architect", category: .trades, animated: false, defaultColor: "#2563eb", defaultFont: .mono),
        TemplateSpec(id: "pro-audio", category: .trades, animated: true, defaultColor: "#7c3aed", defaultFont: .sans),
        TemplateSpec(id: "pro-medical", category: .trades, animated: false, defaultColor: "#0d9488", defaultFont: .sans)
    ]

    private static let legacyAliases: [String: String] = [
        "anim-calligraphy": "design-paraphe",
        "anim-logo-gleam": "design-viewfinder",
        "anim-banner-live": "design-filmstrip",
        "ui-card-figma": "design-geometric",
        "artlogo-luxury": "design-monogram",
        "photologo-centered": "design-polaroid",
        "seal-calligraphy": "design-paraphe",
        "swiss-dark-brut": "design-swiss-poster",
        "bauhaus-grid": "design-geometric",
        "magazine-editorial": "design-magazine-cover",
        "neo-brutalist": "design-terminal",
        "color-spine-card": "design-ticket"
    ]

    static func byId(_ id: String) -> TemplateSpec {
        let resolved = legacyAliases[id] ?? id
        return all.first(where: { $0.id == resolved }) ?? all[0]
    }
}

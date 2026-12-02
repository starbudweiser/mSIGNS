// mSIGNS — Modèles de données purs, sérialisables et sans effet de bord.
import Foundation

enum EditorStep: String, CaseIterable, Identifiable {
    case templates, info, visual, motion, style, social, install
    var id: String { rawValue }
}

enum TemplateCategory: String, CaseIterable, Identifiable, Codable {
    case corporate, artistic, saved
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
    case linkedin, github, instagram, flickr, youtube, x, portfolio
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .linkedin: return "LinkedIn"
        case .github: return "GitHub"
        case .instagram: return "Instagram"
        case .flickr: return "Flickr"
        case .youtube: return "YouTube"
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
        case .youtube: return "https://youtube.com/@"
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
    var border: VisualBorderStyle = .thin
    var borderColor: VisualBorderColor = .accent
    var filter: VisualFilter = .none
    var logoBg: LogoBackground = .auto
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
        // 12 Artistiques & Animés
        TemplateSpec(id: "anim-calligraphy", category: .artistic, animated: true, defaultColor: "#c6362f", defaultFont: .sans),
        TemplateSpec(id: "anim-logo-gleam", category: .artistic, animated: true, defaultColor: "#4f46e5", defaultFont: .sans),
        TemplateSpec(id: "anim-banner-live", category: .artistic, animated: true, defaultColor: "#0f766e", defaultFont: .humanist),
        TemplateSpec(id: "ui-card-figma", category: .artistic, animated: true, defaultColor: "#0369a1", defaultFont: .sans),
        TemplateSpec(id: "artlogo-luxury", category: .artistic, animated: false, defaultColor: "#9a6b2f", defaultFont: .sans),
        TemplateSpec(id: "photologo-centered", category: .artistic, animated: false, defaultColor: "#b45309", defaultFont: .editorial),
        TemplateSpec(id: "seal-calligraphy", category: .artistic, animated: false, defaultColor: "#c6362f", defaultFont: .editorial),
        TemplateSpec(id: "swiss-dark-brut", category: .artistic, animated: false, defaultColor: "#ea580c", defaultFont: .sans),
        TemplateSpec(id: "bauhaus-grid", category: .artistic, animated: false, defaultColor: "#d97706", defaultFont: .sans),
        TemplateSpec(id: "magazine-editorial", category: .artistic, animated: false, defaultColor: "#be185d", defaultFont: .editorial),
        TemplateSpec(id: "neo-brutalist", category: .artistic, animated: false, defaultColor: "#7c3aed", defaultFont: .mono),
        TemplateSpec(id: "color-spine-card", category: .artistic, animated: false, defaultColor: "#c6362f", defaultFont: .sans)
    ]

    static func byId(_ id: String) -> TemplateSpec {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

// Réglages de lecture de Socle : « Police très lisible » (Atkinson Hyperlegible Next, OFL), « Taille du texte »
// (textes seuls) et taille de toute l'interface.
import AppKit
import CoreText
import SwiftUI

enum Look {
    static let family = "Atkinson Hyperlegible Next"
    static let textSizes: [Double] = [1, 1.15, 1.3, 1.5]
    nonisolated(unsafe) static var legible = false
    nonisolated(unsafe) static var textScale: CGFloat = 1
    /// Un libellé sur une ligne peut en prendre deux quand le texte est agrandi.
    static var lines: Int { textScale > 1 || legible ? 2 : 1 }

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "Fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    static func apply(legible on: Bool, textScale scale: Double) {
        legible = on && registered
        textScale = CGFloat(scale)
    }

    static func ns(_ size: CGFloat, bold: Bool = false) -> NSFont {
        let s = size * textScale
        let system = bold ? NSFont.boldSystemFont(ofSize: s) : NSFont.systemFont(ofSize: s)
        guard legible, let f = NSFontManager.shared.font(withFamily: family, traits: bold ? .boldFontMask : [], weight: bold ? 9 : 5, size: s) else { return system }
        return f
    }
}

extension Font {
    static func ui(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        let s = size * Look.textScale
        guard Look.legible, design == .default else { return .system(size: s, weight: weight, design: design) }
        return .custom(Look.family, fixedSize: s).weight(weight)
    }
}

@MainActor
final class LookPrefs: ObservableObject {
    static let shared = LookPrefs()
    static let baseSize = NSSize(width: M.minWidth, height: M.minHeight)

    @Published var legible: Bool { didSet { save(legible, "look.legible") } }
    @Published var textSize: Double { didSet { save(textSize, "look.textSize") } }
    /// Taille voulue (enregistrée) et taille réellement tenable sur l'écran.
    @Published private(set) var wantedZoom: Double
    @Published private(set) var zoom: Double = 1
    weak var window: NSWindow?

    private init() {
        let d = UserDefaults.standard
        legible = d.bool(forKey: "look.legible")
        textSize = d.object(forKey: "look.textSize") as? Double ?? 1
        wantedZoom = d.object(forKey: "look.zoom") as? Double ?? 1
        zoom = InterfaceZoom.fitting(wantedZoom, in: area, base: Self.baseSize)
        Look.apply(legible: legible, textScale: textSize)
    }

    private var area: NSSize { (window?.screen ?? NSScreen.main)?.visibleFrame.size ?? Self.baseSize }
    var available: [Double] { InterfaceZoom.available(in: area, base: Self.baseSize) }

    private func save(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
        Look.apply(legible: legible, textScale: textSize)
    }

    func setZoom(_ level: Double) {
        wantedZoom = level
        UserDefaults.standard.set(level, forKey: "look.zoom")
        zoom = InterfaceZoom.fitting(level, in: area, base: Self.baseSize)
        if let window { InterfaceZoom.resize(window, to: CGFloat(zoom), base: Self.baseSize) }
    }

    func step(_ s: Int) { setZoom(InterfaceZoom.next(from: zoom, step: s, in: available)) }
}

/// Contenu de la fenêtre principale : à la taille choisie, reconstruit quand la police change.
struct LookRoot: View {
    @ObservedObject var prefs = LookPrefs.shared
    var body: some View {
        ZoomedContent(zoom: CGFloat(prefs.zoom)) {
            ContentView().id("\(prefs.legible)-\(prefs.textSize)")
        }
    }
}

/// Feuille à la taille de l'interface.
private struct ZoomedSheet: ViewModifier {
    @ObservedObject var prefs = LookPrefs.shared
    @State private var size: CGSize = .zero

    func body(content: Content) -> some View {
        let z = CGFloat(prefs.zoom)
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(z, anchor: .topLeading)
            .frame(width: size == .zero ? nil : size.width * z, height: size == .zero ? nil : size.height * z, alignment: .topLeading)
    }
}

extension View {
    func zoomedSheet() -> some View { modifier(ZoomedSheet()) }
}

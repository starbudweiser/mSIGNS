// mSIGNS — Flat Round Design (Socle) : Sombre commun (#131316) et Clair sable (#ece3d0).
// Couleurs, rayons et surfaces fidèles à la maquette validée (maquettes/maquettes.html).
import AppKit
import SwiftUI

enum AppThemeMode: String, CaseIterable, Codable, Identifiable {
    case dark
    case light
    case system

    var id: String { rawValue }

    var nsAppearance: NSAppearance? {
        switch self {
        case .dark: return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        case .system: return nil
        }
    }
}

enum M {
    static let railWidth: CGFloat = 86
    static let editorWidth: CGFloat = 348
    static let gap: CGFloat = 8
    static let topBarHeight: CGFloat = 52
    static let minWidth: CGFloat = 1040
    static let minHeight: CGFloat = 660
    static let defaultWidth: CGFloat = 1248
    static let defaultHeight: CGFloat = 768

    static let panelRadius: CGFloat = 13
    static let cardRadius: CGFloat = 12
    static let controlRadius: CGFloat = 9
    static let sheetRadius: CGFloat = 26

    static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static var anim: Animation { reduceMotion ? .easeInOut(duration: 0.14) : .spring(response: 0.32, dampingFraction: 1) }
}

enum Theme {
    static func dyn(_ dark: UInt32, _ light: UInt32, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1) -> Color {
        Color(nsColor: dynNS(dark, light, darkAlpha: darkAlpha, lightAlpha: lightAlpha))
    }

    static func dynNS(_ dark: UInt32, _ light: UInt32, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { a in
            let isDark = a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let v = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((v >> 16) & 0xff) / 255,
                green: CGFloat((v >> 8) & 0xff) / 255,
                blue: CGFloat(v & 0xff) / 255,
                alpha: isDark ? darkAlpha : lightAlpha
            )
        }
    }

    // Surfaces Socle : Sombre commun (#131316/#1c1c1f/#232327/#2c2c31) & Clair sable (#ece3d0/#f7f1e3/#e1d6bd/#dbcdae)
    static let winBg = dyn(0x131316, 0xece3d0)
    static let winBgNS = dynNS(0x131316, 0xece3d0)
    static let contentBg = dyn(0x1c1c1f, 0xf7f1e3)
    static let surface = dyn(0x232327, 0xf7f1e3)
    static let floating = dyn(0x2c2c31, 0xfbf7ec)
    static let sunken = dyn(0x0c0c0e, 0xe6dcc4)

    static let control = dyn(0xffffff, 0xe1d6bd, darkAlpha: 0.08, lightAlpha: 1)
    static let controlHover = dyn(0xffffff, 0xd8cbae, darkAlpha: 0.12, lightAlpha: 1)
    static let controlActive = dyn(0xffffff, 0xdbcdae, darkAlpha: 0.16, lightAlpha: 1)
    static let sep = dyn(0xffffff, 0xd6c9ab, darkAlpha: 0.09, lightAlpha: 1)

    static let textStrong = dyn(0xffffff, 0x1c180e)
    static let text = dyn(0xf5f5f7, 0x2b2619)
    static let textMuted = dyn(0x98989f, 0x5c533d)

    static let accent = dyn(0x0a84ff, 0x007aff)
    static let accentText = dyn(0x409cff, 0x035a87)
    static let ok = dyn(0x30d158, 0x276038)
    static let warn = dyn(0xff9f0a, 0x764b06)
    static let danger = dyn(0xff453a, 0xc0392b)

    // Pastilles d'étapes Flat Round
    static let indigo = dyn(0x5e5ce6, 0x4b48c8)
    static let cyan = dyn(0x30b0c7, 0x0e7a8c)
    static let violet = dyn(0xbf5af2, 0x8c3bc4)
    static let pink = dyn(0xec4899, 0xbe185d)
    static let amber = dyn(0xff9f0a, 0xb45309)

    // Couleur de marque mSIGNS (lettre « m » uniquement — règle Nom de l'appli)
    static let brand = dyn(0xf25c54, 0xc6362f)
    static let brandNS = dynNS(0xf25c54, 0xc6362f)
}

extension Color {
    init(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var val: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&val)
        let r = Double((val >> 16) & 0xff) / 255.0
        let g = Double((val >> 8) & 0xff) / 255.0
        let b = Double(val & 0xff) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }

    func toHexString() -> String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? NSColor.systemBlue
        let r = Int((ns.redComponent * 255).rounded())
        let g = Int((ns.greenComponent * 255).rounded())
        let b = Int((ns.blueComponent * 255).rounded())
        return String(format: "#%02x%02x%02x", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }
}

/// Colore uniquement la lettre minuscule « m » de « mSIGNS » (règle Socle « Nom de l'appli »).
func brandText(_ s: String) -> Text {
    var attr = AttributedString(s)
    var idx = attr.startIndex
    while let range = attr[idx...].range(of: "mSIGNS") {
        let mEnd = attr.index(range.lowerBound, offsetByCharacters: 1)
        attr[range.lowerBound..<mEnd].foregroundColor = Theme.brand
        idx = range.upperBound
    }
    return Text(attr)
}

struct SurfaceModifier: ViewModifier {
    var radius: CGFloat
    var fill: Color
    var floating: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                if floating {
                    shape.fill(fill).shadow(color: .black.opacity(0.22), radius: 14, y: 10)
                } else {
                    shape.fill(fill)
                }
            }
            .overlay {
                shape.strokeBorder(Theme.sep, lineWidth: 0.5).allowsHitTesting(false)
            }
    }
}

extension View {
    func matSurface(radius: CGFloat = M.panelRadius, fill: Color = Theme.surface, floating: Bool = false) -> some View {
        modifier(SurfaceModifier(radius: radius, fill: fill, floating: floating))
    }
}

struct FlatButtonStyle: ButtonStyle {
    var prominent: Bool = false
    var compact: Bool = false
    var tintOverride: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        let baseTint = tintOverride ?? Theme.accent
        configuration.label
            .fixedSize(horizontal: false, vertical: true)
            .font(.ui(size: compact ? 11.5 : 12, weight: prominent ? .semibold : .medium))
            .foregroundStyle(prominent ? Color.white : Theme.text)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(minHeight: compact ? 28 : 31)
            .background(
                RoundedRectangle(cornerRadius: compact ? 8 : 9, style: .continuous)
                    .fill(prominent
                          ? baseTint.opacity(configuration.isPressed ? 0.84 : 1.0)
                          : (configuration.isPressed ? Theme.controlActive : Theme.control))
            )
            .contentShape(RoundedRectangle(cornerRadius: compact ? 8 : 9, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension NSWindow {
    @MainActor func applySocleChrome() {
        titlebarAppearsTransparent = true
        backgroundColor = Theme.winBgNS
    }

    @MainActor func centerOnPointerScreen() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let v = screen?.visibleFrame else { center(); return }
        setFrameOrigin(NSPoint(x: v.midX - frame.width / 2, y: v.midY - frame.height / 2))
    }

    @MainActor func centerOnHostAppWindow() {
        if let host = NSApp.windows.first(where: { $0 !== self && $0.isVisible && $0.canBecomeMain }) {
            let f = host.frame
            setFrameOrigin(NSPoint(x: f.midX - frame.width / 2, y: f.midY - frame.height / 2))
            return
        }
        centerOnPointerScreen()
    }
}

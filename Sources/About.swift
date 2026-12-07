// mSIGNS — Fenêtre « À propos » (modèle Socle : swift/AboutWindow.swift, centrée sur la fenêtre hôte, lien Soutenir).
import AppKit

@MainActor
enum AboutWindow {
    private static var window: NSWindow?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!

    @MainActor
    private final class SupportOpener: NSObject {
        @objc func openSponsor() { NSWorkspace.shared.open(AboutWindow.supportURL) }
    }
    private static let opener = SupportOpener()

    static func show() {
        if window == nil { window = makeWindow() }
        guard let w = window else { return }
        w.appearance = NSApp.appearance
        w.backgroundColor = Theme.winBgNS
        w.centerOnHostAppWindow()
        w.makeKeyAndOrderFront(nil)
    }

    private static func makeLabel(_ text: String, size: CGFloat = 12, bold: Bool = false, muted: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let font = Look.ns(size, bold: bold)
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        let color: NSColor = muted ? Theme.dynNS(0x98989f, 0x5c533d) : (bold ? Theme.dynNS(0xffffff, 0x1c180e) : Theme.dynNS(0xf5f5f7, 0x2b2619))
        let attr = NSMutableAttributedString(string: text, attributes: [.font: font, .paragraphStyle: p, .foregroundColor: color])

        // Règle Socle « Nom de l'appli » : la lettre « m » de mSIGNS prend la couleur de marque
        let nsText = text as NSString
        var searchRange = NSRange(location: 0, length: nsText.length)
        while true {
            let found = nsText.range(of: "mSIGNS", options: [], range: searchRange)
            if found.location == NSNotFound { break }
            attr.addAttribute(.foregroundColor, value: Theme.brandNS, range: NSRange(location: found.location, length: 1))
            let nextLoc = found.location + found.length
            searchRange = NSRange(location: nextLoc, length: nsText.length - nextLoc)
        }

        field.attributedStringValue = attr
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private static func supportButton() -> NSButton {
        let title = NSAttributedString(string: "♥ " + L.t("about.support"), attributes: [
            .font: Look.ns(12),
            .foregroundColor: Theme.dynNS(0xf5f5f7, 0x2b2619),
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ])
        let btn = NSButton(title: "", target: opener, action: #selector(SupportOpener.openSponsor))
        btn.isBordered = false
        btn.attributedTitle = title
        return btn
    }

    private static func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info["CFBundleVersion"] as? String ?? "1"

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let views: [NSView] = [
            icon,
            makeLabel("mSIGNS", size: 17, bold: true),
            makeLabel(L.t("about.version", version, build), muted: true),
            makeLabel(L.t("about.collection"), muted: true),
            makeLabel(L.t("about.tagline")),
            makeLabel(L.t("about.authors"), bold: true),
            makeLabel(L.t("about.license")),
            makeLabel(L.t("about.disclaimer"), muted: true),
            makeLabel(L.t("about.credit"), muted: true),
            supportButton()
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(4, after: views[2])
        stack.setCustomSpacing(18, after: views[3])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = L.t("about.menu")
        w.isReleasedWhenClosed = false
        w.applySocleChrome()

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        content.layoutSubtreeIfNeeded()
        content.layoutSubtreeIfNeeded()
        content.setFrameSize(content.fittingSize)
        let zoomed = ZoomView(content, zoom: CGFloat(LookPrefs.shared.zoom))
        w.contentView = zoomed
        w.setContentSize(zoomed.frame.size)
        return w
    }
}

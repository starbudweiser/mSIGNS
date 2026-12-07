// Boutons de fenêtre sur l'axe du bandeau, à la taille de l'interface (extrait de Socle/swift/TitleBand.swift).
import AppKit

@MainActor
enum WindowChrome {
    static let barHeight: CGFloat = 52
    /// Distance entre le bord gauche de la fenêtre et le nom de l'appli.
    static let nameX: CGFloat = 104
    /// Hauteur des boutons d'action de la page.
    static let buttonHeight: CGFloat = 28
    /// Taille de l'interface choisie dans l'appli (1 : normale). Le bandeau est alors dessiné à cette échelle.
    static var scale: CGFloat = 1
    /// Hauteur du bandeau à l'écran.
    private static var shownHeight: CGFloat { barHeight * scale }

    static func apply(_ window: NSWindow) {
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden // le titre reste défini (Mission Control, menu Fenêtre)
        window.titlebarSeparatorStyle = .none
        watch(window)
    }

    /// Un changement de thème ou de titre remet la barre à 32 px sans prévenir le délégué, boutons à cheval sur le
    /// haut de la fenêtre : on surveille le cadre de la barre et on les replace.
    private static func watch(_ window: NSWindow) {
        guard let container = window.standardWindowButton(.closeButton)?.superview?.superview else { return }
        container.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: container, queue: nil) { [weak window, weak container] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let window, let container, abs(container.frame.height - shownHeight) > 0.5 { placeButtons(window) }
                }
            }
        }
    }

    /// macOS replace les boutons à chaque redimensionnement ou changement de focus : à rappeler après chacun.
    /// Pas de NSToolbar vide : sous macOS 27, elle recouvre le contenu SwiftUI.
    static func placeButtons(_ window: NSWindow) {
        guard !window.styleMask.contains(.fullScreen), let close = window.standardWindowButton(.closeButton),
              let container = close.superview?.superview else { return }
        container.frame = NSRect(x: 0, y: window.frame.height - shownHeight, width: window.frame.width, height: shownHeight)
        close.superview?.frame = container.bounds
        for (i, kind) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
            guard let button = window.standardWindowButton(kind) else { continue }
            button.setFrameOrigin(NSPoint(x: 20 + CGFloat(i) * 23, y: (shownHeight - button.frame.height) / 2))
        }
    }
}

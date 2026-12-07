// mSIGNS — Point d'entrée natif AppKit / SwiftUI : fenêtre centrée, menus, mode silencieux d'essai et captures.
import AppKit
import SwiftUI

@main
@MainActor
enum Main {
    static let delegate = AppDelegate()
    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow?
    private var updateTimer: Timer?

    private var isSilentLaunch: Bool {
        CommandLine.arguments.contains("--silent")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(isSilentLaunch ? .accessory : .regular)
        buildMainMenu()
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            guard let s = InterfaceZoom.shortcut(e) else { return e }
            LookPrefs.shared.step(s)
            return nil
        }
        applyDevArgumentsIfPresent()
        showMainWindow(activate: !isSilentLaunch)

        updateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in Updater.shared.tick(busy: false) }
        }
        Updater.shared.tick(busy: false)

        if let capturePath = argumentValue(for: "--capture"), AppPaths.isDev {
            scheduleSilentCapture(to: capturePath)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow(activate: true) }
        return true
    }

    // MARK: - Fenêtre principale

    func showMainWindow(activate: Bool) {
        if mainWindow == nil {
            let prefs = LookPrefs.shared
            let z = CGFloat(prefs.zoom)
            WindowChrome.scale = z
            let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: M.defaultWidth * z, height: M.defaultHeight * z)
            let rect = NSRect(x: 0, y: 0, width: max(M.minWidth * z, min(M.defaultWidth * z, screen.width)).rounded(),
                              height: max(M.minHeight * z, min(M.defaultHeight * z, screen.height)).rounded())
            let w = ZoomableWindow(
                contentRect: rect,
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            w.title = "mSIGNS"
            w.titleVisibility = .hidden
            w.isReleasedWhenClosed = false
            w.applySocleChrome()

            w.contentMinSize = NSSize(width: M.minWidth * z, height: M.minHeight * z)
            w.contentViewController = NSHostingController(rootView: LookRoot())
            w.setFrame(rect, display: false)
            w.appearance = AppStore.shared.themeMode.nsAppearance
            w.centerOnPointerScreen()
            WindowChrome.apply(w)
            w.delegate = self
            prefs.window = w
            mainWindow = w
            DispatchQueue.main.async { WindowChrome.placeButtons(w) }
        }
        guard let w = mainWindow else { return }
        if activate {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            // Mode silencieux : la fenêtre s'affiche en arrière-plan sans jamais voler le focus
            w.orderBack(nil)
        }
    }

    func windowDidResize(_ n: Notification) { replaceButtons(n) }
    func windowDidBecomeKey(_ n: Notification) { replaceButtons(n) }
    func windowDidResignKey(_ n: Notification) { replaceButtons(n) }
    func windowDidExitFullScreen(_ n: Notification) { replaceButtons(n) }
    private func replaceButtons(_ n: Notification) {
        if let w = n.object as? NSWindow { WindowChrome.placeButtons(w) }
    }

    @objc private func zoomIn() { LookPrefs.shared.step(1) }
    @objc private func zoomOut() { LookPrefs.shared.step(-1) }
    @objc private func zoomReset() { LookPrefs.shared.step(0) }

    // MARK: - Menus natifs macOS (règle Socle : texte normal dans les menus déroulants)

    private func buildMainMenu() {
        let bar = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "mSIGNS")
        appMenu.addItem(withTitle: L.t("menu.about"), action: #selector(openAbout), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L.t("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        bar.addItem(appMenuItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: L.t("menu.file"))
        fileMenu.addItem(withTitle: L.t("menu.import"), action: #selector(doImport), keyEquivalent: "i")
        fileMenu.addItem(withTitle: L.t("menu.save"), action: #selector(doSave), keyEquivalent: "s")
        fileMenu.addItem(withTitle: L.t("menu.export.bundle"), action: #selector(doExportBundle), keyEquivalent: "e")
        fileMenu.addItem(.separator())
        let richItem = NSMenuItem(title: L.t("menu.copy.rich"), action: #selector(doCopyRich), keyEquivalent: "c")
        richItem.keyEquivalentModifierMask = [.command, .option]
        fileMenu.addItem(richItem)
        let htmlItem = NSMenuItem(title: L.t("menu.copy.html"), action: #selector(doCopyHTML), keyEquivalent: "C")
        htmlItem.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(htmlItem)
        fileItem.submenu = fileMenu
        bar.addItem(fileItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: L.t("menu.edit"))
        editMenu.addItem(withTitle: L.t("menu.undo"), action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: L.t("menu.cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L.t("menu.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L.t("menu.paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L.t("menu.select_all"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        bar.addItem(editItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: L.t("menu.view"))
        viewMenu.addItem(withTitle: L.t("menu.randomize"), action: #selector(doRandomize), keyEquivalent: "r")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: L.t("menu.theme.dark"), action: #selector(setDarkTheme), keyEquivalent: "1")
        viewMenu.addItem(withTitle: L.t("menu.theme.light"), action: #selector(setLightTheme), keyEquivalent: "2")
        viewMenu.addItem(.separator())
        InterfaceZoom.addMenuItems(to: viewMenu, titles: (L.t("menu.zoomIn"), L.t("menu.zoomOut"), L.t("menu.zoomReset")),
                                   target: self, actions: (#selector(zoomIn), #selector(zoomOut), #selector(zoomReset)))
        viewItem.submenu = viewMenu
        bar.addItem(viewItem)

        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: L.t("menu.window"))
        winMenu.addItem(withTitle: L.t("menu.minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: L.t("menu.close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = winMenu
        bar.addItem(winItem)

        NSApp.mainMenu = bar
    }

    @objc private func openAbout() { AboutWindow.show() }
    @objc private func openSettings() { AppStore.shared.showSettingsSheet = true }
    @objc private func doImport() { AppStore.shared.openImporter() }
    @objc private func doSave() { AppStore.shared.saveCurrentSignature() }
    @objc private func doExportBundle() { AppStore.shared.exportBundle() }
    @objc private func doCopyRich() { AppStore.shared.copyRich() }
    @objc private func doCopyHTML() { AppStore.shared.copyHTML() }
    @objc private func doRandomize() { AppStore.shared.randomizeSignature() }
    @objc private func setDarkTheme() { AppStore.shared.themeMode = .dark }
    @objc private func setLightTheme() { AppStore.shared.themeMode = .light }

    // MARK: - Mode d'essai silencieux (.dev uniquement)

    private func argumentValue(for flag: String) -> String? {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    private func applyDevArgumentsIfPresent() {
        guard AppPaths.isDev else { return }
        if let th = argumentValue(for: "--theme"), let mode = AppThemeMode(rawValue: th) {
            AppStore.shared.themeMode = mode
        }
        if let st = argumentValue(for: "--step"), let step = EditorStep(rawValue: st) {
            AppStore.shared.step = step
        }
        // Essais : valent pour la version dev seulement
        if let v = argumentValue(for: "--legible") { LookPrefs.shared.legible = v == "1" }
        if let v = argumentValue(for: "--text").flatMap(Double.init) { LookPrefs.shared.textSize = v }
        if let v = argumentValue(for: "--zoom").flatMap(Double.init) { LookPrefs.shared.setZoom(v) }
        if CommandLine.arguments.contains("--settings") { AppStore.shared.showSettingsSheet = true }
        if let tpl = argumentValue(for: "--tpl") {
            let spec = TemplateCatalog.byId(tpl)
            AppStore.shared.category = spec.category
            AppStore.shared.selectTemplate(spec)
        }
    }

    private func scheduleSilentCapture(to path: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let w = self?.mainWindow else { NSApp.terminate(nil); return }
            let url = URL(fileURLWithPath: path)
            // 1. Capture native de la fenêtre entière (feux + WKWebView inclus) sans voler le focus
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            proc.arguments = ["-l", String((w.attachedSheet ?? w).windowNumber), "-x", "-o", path]
            try? proc.run()
            proc.waitUntilExit()

            // 2. Repli hors-écran via NSThemeFrame si screencapture n'est pas autorisé
            if !FileManager.default.fileExists(atPath: path), let frameView = w.contentView?.superview ?? w.contentView {
                let bounds = frameView.bounds
                if let rep = frameView.bitmapImageRepForCachingDisplay(in: bounds) {
                    frameView.cacheDisplay(in: bounds, to: rep)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: url, options: .atomic)
                    }
                }
            }
            exit(0) // une feuille ouverte bloquerait terminate
        }
    }
}

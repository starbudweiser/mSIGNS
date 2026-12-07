// mSIGNS — Interface Flat Round Design (ergonomie Signature Hound) fidèle à la maquette validée.
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var store = AppStore.shared

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.winBg.ignoresSafeArea()

            VStack(spacing: 0) {
                TopBarView(store: store)
                HStack(spacing: M.gap) {
                    StepRailView(store: store)
                        .frame(width: M.railWidth)
                    EditorPanelView(store: store)
                        .frame(width: M.editorWidth)
                    PreviewWorkspaceView(store: store)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, M.gap)
                .padding(.bottom, M.gap)
                .padding(.top, 4)
            }
            .ignoresSafeArea(.container, edges: .top)

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.ui(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textStrong)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .matSurface(radius: 999, fill: Theme.floating, floating: true)
                    .padding(.bottom, 16)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .sheet(isPresented: $store.showImportSheet) {
            ImportSheetView(store: store).zoomedSheet().flatRoundSheet()
        }
        .sheet(isPresented: $store.showHealthSheet) {
            HealthSheetView(store: store).zoomedSheet().flatRoundSheet()
        }
        .sheet(isPresented: $store.showSettingsSheet) {
            SettingsSheetView(store: store).zoomedSheet().flatRoundSheet()
        }
        .animation(.easeOut(duration: 0.18), value: store.toastMessage)
    }
}

// MARK: - Barre supérieure (sur l'axe des boutons de fenêtre, aucune icône devant mSIGNS)

private struct TopBarView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        HStack(spacing: 10) {
            // Espace réservé aux trois boutons de fenêtre natifs macOS
            Spacer().frame(width: 82)

            brandText("mSIGNS")
                .font(.ui(size: 15, weight: .bold))
                .foregroundStyle(Theme.textStrong)

            // Capsule d'identité du modèle actif (cliquable pour revenir aux Modèles)
            Button {
                withAnimation(M.anim) { store.step = .templates }
            } label: {
                HStack(spacing: 8) {
                    Text(L.t(store.currentTemplate.nameKey))
                        .font(.ui(size: 12.5, weight: .semibold))
                        .foregroundStyle(Theme.textStrong)
                        .lineLimit(Look.lines)

                    let badgeColor: Color = {
                        if store.currentTemplate.animated { return Theme.violet }
                        switch store.currentTemplate.category {
                        case .corporate: return Theme.indigo
                        case .artistic: return Theme.amber
                        case .trades: return Theme.cyan
                        case .saved: return Theme.ok
                        }
                    }()
                    let badgeText: String = {
                        if store.currentTemplate.animated { return L.t("cat.animated") }
                        switch store.currentTemplate.category {
                        case .corporate: return L.t("cat.corporate")
                        case .artistic: return L.t("cat.artistic")
                        case .trades: return L.t("cat.trades")
                        case .saved: return L.t("cat.saved")
                        }
                    }()

                    Text(badgeText)
                        .fixedSize()
                        .font(.ui(size: 10.5, weight: .semibold))
                        .foregroundStyle(badgeColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(badgeColor.opacity(0.18)))
                }
                .padding(.horizontal, 11)
                .frame(minHeight: 30)
                .matSurface(radius: 10, fill: Theme.surface)
            }
            .buttonStyle(.plain)
            .help(L.t("step.templates.title"))

            Spacer(minLength: 8)

            // Bascule rapide Sombre / Clair sable
            HStack(spacing: 2) {
                themeChip(icon: "moon.fill", active: store.themeMode == .dark, tip: L.t("tip.theme.dark")) { store.themeMode = .dark }
                themeChip(icon: "sun.max.fill", active: store.themeMode == .light, tip: L.t("tip.theme.light")) { store.themeMode = .light }
            }
            .padding(2)
            .matSurface(radius: 999, fill: Theme.surface)

            Button {
                store.openImporter()
            } label: {
                Label(L.t("top.import"), systemImage: "square.and.arrow.down")
            }
            .buttonStyle(TopBarButtonStyle(prominent: false))
            .help(L.t("tip.import"))

            Button {
                store.saveCurrentSignature()
            } label: {
                Label(L.t("top.save"), systemImage: "bookmark")
            }
            .buttonStyle(TopBarButtonStyle(prominent: false))
            .help(L.t("tip.save"))

            Button {
                store.copyRich()
            } label: {
                Label(store.justCopied ? L.t("top.copied") : L.t("top.copy"), systemImage: store.justCopied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(TopBarButtonStyle(prominent: true, tintOverride: store.justCopied ? Theme.ok : nil))
            .help(L.t("tip.copy"))
            .animation(.easeOut(duration: 0.16), value: store.justCopied)
        }
        .padding(.trailing, 16)
        .frame(height: M.topBarHeight)
    }

    private func themeChip(icon: String, active: Bool, tip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? Theme.textStrong : Theme.textMuted)
                .frame(width: 30, height: 26)
                .background(Capsule().fill(active ? Theme.controlActive : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(tip)
    }
}

private struct TopBarButtonStyle: ButtonStyle {
    let prominent: Bool
    var tintOverride: Color? = nil
    func makeBody(configuration: Configuration) -> some View {
        let fillColor = prominent
            ? (tintOverride ?? Theme.accent).opacity(configuration.isPressed ? 0.85 : 1)
            : (configuration.isPressed ? Theme.floating : Theme.surface)
        configuration.label
            .fixedSize()
            .font(.ui(size: 12, weight: prominent ? .semibold : .medium))
            .foregroundStyle(prominent ? Color.white : Theme.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fillColor))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(prominent ? Color.clear : Theme.sep, lineWidth: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

// MARK: - 1. Rail vertical d'étapes (ergonomie Signature Hound)

private struct StepRailView: View {
    @ObservedObject var store: AppStore

    private let mainSteps: [(EditorStep, String, Color)] = [
        (.templates, "square.grid.2x2", Theme.indigo),
        (.info, "person", Theme.accent),
        (.visual, "photo", Theme.cyan),
        (.calligraphy, "pencil.and.outline", Theme.brand),
        (.photologo, "camera.aperture", Theme.cyan),
        (.motion, "play.fill", Theme.violet),
        (.style, "paintpalette", Theme.amber),
        (.social, "point.3.connected.trianglepath.dotted", Theme.pink),
        (.addons, "puzzlepiece.extension", Theme.amber)
    ]

    var body: some View {
        VStack(spacing: 4) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(mainSteps, id: \.0) { step, icon, tint in
                        railItem(step: step, icon: icon, tint: tint)
                    }
                }
            }
            Divider().overlay(Theme.sep).padding(.horizontal, 6)
            railItem(step: .install, icon: "arrow.down.to.line", tint: Theme.ok)
            Button {
                store.showSettingsSheet = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Theme.textMuted)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 34)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.control))
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(L.t("set.title"))
        }
        .padding(6)
        .matSurface(radius: M.panelRadius, fill: Theme.surface)
    }

    private func railItem(step: EditorStep, icon: String, tint: Color) -> some View {
        let active = store.step == step
        return Button {
            withAnimation(M.anim) { store.step = step }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 16.5, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Theme.textMuted)
                    .frame(width: 32, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(active ? tint : Color.clear)
                    )
                Text(L.t("step.\(step.rawValue)"))
                    .font(.ui(size: 10, weight: .semibold))
                    .foregroundStyle(active ? Theme.textStrong : Theme.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Look.textScale > 1 ? 2 : 5)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(active ? Theme.controlActive : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 2. Panneau d'édition spacieux

private struct EditorPanelView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("step.\(store.step.rawValue).title"))
                    .font(.ui(size: 14, weight: .bold))
                    .foregroundStyle(Theme.textStrong)
                Text(L.t("step.\(store.step.rawValue).sub"))
                    .font(.ui(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)

            Divider().overlay(Theme.sep)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 11) {
                    switch store.step {
                    case .templates: TemplatesStepView(store: store)
                    case .info: InfoStepView(store: store)
                    case .visual: VisualDesignerStepView(store: store)
                    case .calligraphy: CalligraphyStepView(store: store)
                    case .photologo: PhotologoStepView(store: store)
                    case .motion: MotionStepView(store: store)
                    case .style: DesignStepView(store: store)
                    case .social: SocialStepView(store: store)
                    case .addons: AddonsStepView(store: store)
                    case .install: InstallStepView(store: store)
                    }
                }
                .padding(13)
            }

            Divider().overlay(Theme.sep)

            // Barre de progression guidée entre les étapes (Signature Hound)
            HStack(spacing: 8) {
                if store.canStepBackward {
                    Button {
                        withAnimation(M.anim) { store.stepBackward() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left").font(.system(size: 10, weight: .semibold))
                            Text(L.t("nav.prev"))
                        }
                    }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                }
                Spacer(minLength: 4)
                if let nextTitle = store.nextStepTitle {
                    Button {
                        withAnimation(M.anim) { store.stepForward() }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(L.t("nav.next")) : \(nextTitle)").fixedSize()
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        }
                    }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .matSurface(radius: M.panelRadius, fill: Theme.surface)
    }
}

// MARK: - Étape 1 : Modèles (22 modèles + Mes signatures)

private struct TemplatesStepView: View {
    @ObservedObject var store: AppStore

    private var filteredTemplates: [TemplateSpec] {
        let q = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return TemplateCatalog.all.filter { tpl in
            if !q.isEmpty {
                // Recherche transversale parmi les 22 modèles dès qu'une requête est saisie
                return L.t(tpl.nameKey).lowercased().contains(q) || L.t(tpl.descKey).lowercased().contains(q)
            }
            return tpl.category == store.category
        }
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textMuted)
            TextField(L.t("tpl.search"), text: $store.searchQuery)
                .textFieldStyle(.plain)
                .font(.ui(size: 12))
                .foregroundStyle(Theme.textStrong)
            if !store.searchQuery.isEmpty {
                Button { store.searchQuery = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 31)
        .background(Capsule().fill(Theme.control))

        let savedLabel = store.savedSignatures.isEmpty ? L.t("tpl.tab.saved") : "\(L.t("tpl.tab.saved")) (\(store.savedSignatures.count))"
        SegmentedPillBar(items: [
            (TemplateCategory.corporate, L.t("tpl.tab.corp")),
            (TemplateCategory.artistic, L.t("tpl.tab.art")),
            (TemplateCategory.trades, L.t("tpl.tab.trades")),
            (TemplateCategory.saved, savedLabel)
        ], selection: $store.category)

        if store.category == .saved && store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if store.savedSignatures.isEmpty {
                CalloutBox(title: L.t("tpl.tab.saved"), bodyText: L.t("tpl.saved.empty"))
            } else {
                ForEach(store.savedSignatures) { saved in
                    let isSel = store.templateId == saved.templateId && store.info == saved.info
                    Button { store.loadSavedSignature(saved) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(saved.title)
                                    .font(.ui(size: 12.5, weight: .semibold))
                                    .foregroundStyle(Theme.textStrong)
                                    .lineLimit(Look.lines)
                                Spacer()
                                Text(L.t("tpl.badge.saved"))
                                    .font(.ui(size: 9.5, weight: .semibold))
                                    .foregroundStyle(Theme.ok)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.ok.opacity(0.18)))
                                Button {
                                    store.deleteSavedSignature(saved.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(Theme.textMuted)
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .help(L.t("tpl.saved.delete"))
                            }
                            TemplateMiniPreview(tpl: TemplateCatalog.byId(saved.templateId), accentHex: saved.style.colorHex)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(isSel ? Theme.controlActive : Color.clear))
                        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        } else if filteredTemplates.isEmpty {
            CalloutBox(title: L.t("step.templates.title"), bodyText: L.t("tpl.search.empty"))
        } else {
            ForEach(filteredTemplates) { tpl in
                let isSel = store.templateId == tpl.id
                Button { store.selectTemplate(tpl) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 5) {
                            Text(L.t(tpl.nameKey))
                                .font(.ui(size: 12.5, weight: .semibold))
                                .foregroundStyle(Theme.textStrong)
                                .lineLimit(Look.lines)
                            Spacer(minLength: 4)
                            if tpl.animated {
                                Text(L.t("tpl.badge.anim"))
                                    .font(.ui(size: 9.5, weight: .semibold))
                                    .foregroundStyle(Theme.violet)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.violet.opacity(0.20)))
                            }
                            let c: Color = {
                                switch tpl.category {
                                case .corporate: return Theme.indigo
                                case .artistic: return Theme.amber
                                case .trades: return Theme.cyan
                                case .saved: return Theme.ok
                                }
                            }()
                            let catKey: String = {
                                switch tpl.category {
                                case .corporate: return "cat.corporate"
                                case .artistic: return "cat.artistic"
                                case .trades: return "cat.trades"
                                case .saved: return "cat.saved"
                                }
                            }()
                            Text(L.t(catKey))
                                .font(.ui(size: 9.5, weight: .semibold))
                                .foregroundStyle(c)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(c.opacity(0.18)))
                        }
                        TemplateMiniPreview(tpl: tpl, accentHex: isSel ? store.style.colorHex : tpl.defaultColor)
                        Text(L.t(tpl.descKey))
                            .font(.ui(size: 11))
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Règle Socle 26/11/2026 : sélection par changement de fond uniquement (aucun contour bleu)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(isSel ? Theme.controlActive : Color.clear))
                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct TemplateMiniPreview: View {
    let tpl: TemplateSpec
    let accentHex: String

    var body: some View {
        let accent = Color(hexString: accentHex)
        Group {
            switch tpl.id {
            case "design-filmstrip":
                VStack(spacing: 3) {
                    HStack(spacing: 4) { ForEach(0..<12, id: \.self) { _ in RoundedRectangle(cornerRadius: 0.5).fill(Color.white.opacity(0.8)).frame(width: 6, height: 3) } }
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 15, height: 15)
                        VStack(alignment: .leading, spacing: 2.5) {
                            RoundedRectangle(cornerRadius: 1).fill(Color.white).frame(width: 66, height: 3.5)
                            RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 48, height: 2.5)
                        }
                        Spacer()
                    }.padding(.horizontal, 6)
                    HStack(spacing: 4) { ForEach(0..<12, id: \.self) { _ in RoundedRectangle(cornerRadius: 0.5).fill(Color.white.opacity(0.8)).frame(width: 6, height: 3) } }
                }
                .padding(.vertical, 3)
                .background(Color(hexString: "#111113"))
                .clipShape(RoundedRectangle(cornerRadius: 5))

            case "design-viewfinder":
                HStack(spacing: 7) {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 2).stroke(Theme.text.opacity(0.75), lineWidth: 1.2).frame(width: 24, height: 24)
                        RoundedRectangle(cornerRadius: 1.5).fill(Theme.text.opacity(0.18)).frame(width: 18, height: 18).offset(x: 3, y: 3)
                        Circle().fill(accent).frame(width: 4, height: 4).offset(x: 5, y: 5)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 72, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 52, height: 2.5)
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.28)).frame(width: 64, height: 2)
                    }
                    Spacer()
                    VStack(spacing: 2.5) {
                        ForEach(0..<3, id: \.self) { _ in Circle().fill(Theme.text.opacity(0.7)).frame(width: 4.5, height: 4.5) }
                    }
                }.padding(.horizontal, 8)

            case "design-magazine-cover":
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 96, height: 5)
                        Spacer()
                        Text("N°01").font(.ui(size: 7.5, weight: .bold, design: .monospaced)).foregroundStyle(accent)
                    }
                    Rectangle().fill(Theme.text.opacity(0.4)).frame(height: 0.8)
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).stroke(accent, lineWidth: 1.2).frame(width: 16, height: 18)
                        VStack(alignment: .leading, spacing: 2.5) {
                            RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 56, height: 3)
                            RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.35)).frame(width: 74, height: 2.5)
                        }
                        Spacer()
                    }
                }.padding(.horizontal, 8)

            case "design-ticket":
                HStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Circle().stroke(accent, lineWidth: 1.2).frame(width: 16, height: 16)
                        VStack(alignment: .leading, spacing: 3) {
                            RoundedRectangle(cornerRadius: 1).fill(Color(hexString: "#2d241c")).frame(width: 66, height: 3.5)
                            RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 48, height: 2.5)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 7)
                    .frame(maxHeight: .infinity)
                    .background(Color(hexString: "#f5ede0"))
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 0.5).fill(Color.white).frame(width: 16, height: 3)
                        HStack(spacing: 1) { ForEach(0..<6, id: \.self) { _ in Rectangle().fill(Color.white.opacity(0.85)).frame(width: 1.5, height: 10) } }
                    }
                    .frame(width: 34)
                    .frame(maxHeight: .infinity)
                    .background(accent)
                }
                .clipShape(RoundedRectangle(cornerRadius: 5))

            case "design-clapperboard":
                VStack(spacing: 3) {
                    HStack(spacing: 4) { ForEach(0..<8, id: \.self) { _ in Rectangle().fill(Color.white).frame(width: 12, height: 5).rotationEffect(.degrees(-25)) } }
                        .frame(height: 6).clipped()
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 16, height: 16)
                        VStack(alignment: .leading, spacing: 3) {
                            RoundedRectangle(cornerRadius: 1).fill(Color.white).frame(width: 72, height: 3.5)
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 0.5).fill(Color.white.opacity(0.35)).frame(width: 24, height: 2.5)
                                RoundedRectangle(cornerRadius: 0.5).fill(accent).frame(width: 20, height: 2.5)
                            }
                        }
                        Spacer()
                    }.padding(.horizontal, 7)
                }
                .padding(.bottom, 4)
                .background(Color(hexString: "#18191d"))
                .clipShape(RoundedRectangle(cornerRadius: 5))

            case "design-contact-sheet":
                VStack(alignment: .leading, spacing: 3.5) {
                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 1.5).stroke(accent, lineWidth: 1.2).background(Color.white.opacity(0.85)).frame(width: 16, height: 14)
                        RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.55)).frame(width: 16, height: 14)
                        RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.75)).frame(width: 16, height: 14)
                    }
                    .padding(.horizontal, 4).padding(.vertical, 2)
                    .background(Color(hexString: "#16171b"))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 74, height: 3.5)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 34, height: 2.5)
                        Spacer()
                    }
                }.padding(.horizontal, 8)

            case "design-polaroid":
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white)
                        .frame(width: 22, height: 26)
                        .overlay(Rectangle().fill(accent.opacity(0.45)).frame(width: 16, height: 15).offset(y: -3))
                        .rotationEffect(.degrees(-5))
                        .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                    VStack(alignment: .leading, spacing: 3.5) {
                        RoundedRectangle(cornerRadius: 1.5).fill(Theme.text.opacity(0.85)).frame(width: 78, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 54, height: 2.5)
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.3)).frame(width: 68, height: 2.5)
                    }
                    Spacer()
                }.padding(.horizontal, 8)

            case "design-swiss-poster":
                HStack(spacing: 6) {
                    ZStack {
                        accent
                        Text("SL").font(.ui(size: 11, weight: .black)).foregroundStyle(.white)
                    }.frame(width: 22, height: 28)
                    Rectangle().fill(Theme.text.opacity(0.25)).frame(width: 18, height: 24)
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.88)).frame(width: 68, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 48, height: 2.5)
                        Rectangle().fill(Theme.text.opacity(0.6)).frame(width: 68, height: 0.8)
                    }
                    Spacer()
                }.padding(.horizontal, 8)

            case "design-geometric":
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(Color(hexString: "#f5c518")).frame(width: 14, height: 14).offset(x: -7, y: -6)
                        UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10).fill(accent.opacity(0.28)).overlay(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10).stroke(accent, lineWidth: 1.2)).frame(width: 18, height: 22)
                        Circle().fill(Color(hexString: "#ef4444")).frame(width: 8, height: 8).offset(x: 9, y: 8)
                    }.frame(width: 28, height: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 72, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 52, height: 2.5)
                    }
                    Spacer()
                }.padding(.horizontal, 8)

            case "design-monogram":
                VStack(spacing: 3) {
                    Text("SL").font(.ui(size: 9, weight: .semibold, design: .serif)).italic().foregroundStyle(accent)
                    RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 74, height: 3.5)
                    RoundedRectangle(cornerRadius: 1).fill(accent.opacity(0.75)).frame(width: 48, height: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(accent.opacity(0.8), lineWidth: 1).padding(3))

            case "design-paraphe":
                VStack(alignment: .leading, spacing: 3.5) {
                    Capsule().fill(accent).frame(width: 96, height: 3)
                    HStack(spacing: 6) {
                        Circle().stroke(accent, lineWidth: 1.2).frame(width: 14, height: 14)
                        VStack(alignment: .leading, spacing: 2.5) {
                            RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.8)).frame(width: 68, height: 3)
                            RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.32)).frame(width: 82, height: 2.5)
                        }
                        Spacer()
                    }
                }.padding(.horizontal, 8)

            case "design-terminal":
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 3) {
                        Circle().fill(Color(hexString: "#ff5f56")).frame(width: 4.5, height: 4.5)
                        Circle().fill(Color(hexString: "#ffbd2e")).frame(width: 4.5, height: 4.5)
                        Circle().fill(Color(hexString: "#27c93f")).frame(width: 4.5, height: 4.5)
                        Spacer()
                    }
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3).stroke(accent, lineWidth: 1.2).frame(width: 16, height: 16)
                        VStack(alignment: .leading, spacing: 2.5) {
                            RoundedRectangle(cornerRadius: 1).fill(Color.white).frame(width: 68, height: 3.5)
                            RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 52, height: 2.5)
                        }
                        Spacer()
                    }
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color(hexString: "#0f172a"))
                .clipShape(RoundedRectangle(cornerRadius: 5))

            case "pro-automotive", "pro-audio":
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3).fill(accent).frame(width: 3.5, height: 26)
                    Circle().stroke(accent, lineWidth: 1.4).frame(width: 20, height: 20)
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(Color.white).frame(width: 72, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 52, height: 2.5)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .frame(maxHeight: .infinity)
                .background(Color(hexString: "#141418"))
                .clipShape(RoundedRectangle(cornerRadius: 5))

            case "pro-architect":
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 2).stroke(accent, lineWidth: 1.2).frame(width: 20, height: 20)
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 42, height: 2.5)
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.85)).frame(width: 74, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(Theme.text.opacity(0.35)).frame(width: 62, height: 2.5)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .frame(maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(accent.opacity(0.7), lineWidth: 1))

            default:
                HStack(spacing: 8) {
                    if tpl.id != "exec-minimal" && tpl.id != "legal-counsel" && tpl.id != "executive-reply" {
                        Circle().fill(accent.opacity(0.85)).frame(width: 22, height: 22)
                    }
                    Rectangle().fill(accent).frame(width: 2.5, height: 24)
                    VStack(alignment: .leading, spacing: 4) {
                        RoundedRectangle(cornerRadius: 1.5).fill(Theme.text.opacity(0.85)).frame(width: 88, height: 4.5)
                        RoundedRectangle(cornerRadius: 1.5).fill(Theme.text.opacity(0.35)).frame(width: 64, height: 3)
                        RoundedRectangle(cornerRadius: 1.5).fill(accent.opacity(0.65)).frame(width: 102, height: 3)
                    }
                    Spacer()
                }.padding(.horizontal, 8)
            }
        }
        .frame(minHeight: 40)
        .matSurface(radius: 7, fill: Theme.contentBg)
    }
}

// MARK: - Étape 2 : Infos

private struct InfoStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        let originTitle = store.info.originLabel.isEmpty
            ? L.t("info.origin.default")
            : L.t("info.origin.imported", store.info.originLabel)

        VStack(alignment: .leading, spacing: 7) {
            Text(originTitle).font(.ui(size: 11.5, weight: .semibold)).foregroundStyle(Theme.textStrong)
            Text(L.t("info.origin.sub")).font(.ui(size: 11)).foregroundStyle(Theme.textMuted).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Button(L.t("top.import")) { store.openImporter() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                Button(L.t("info.clear")) { store.clearInfoFields() }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .matSurface(radius: 10, fill: Theme.contentBg)

        SectionSubheader(title: L.t("info.sec.contact"))
        LabeledField(label: L.t("info.name"), text: $store.info.name)
        LabeledField(label: L.t("info.role"), text: $store.info.role)
        LabeledField(label: L.t("info.company"), text: $store.info.company)
        LabeledField(label: L.t("info.address"), text: $store.info.address)
        LabeledField(label: L.t("info.email"), text: $store.info.email)
        LabeledField(label: L.t("info.phone"), text: $store.info.phone)
        HStack(spacing: 8) {
            LabeledField(label: L.t("info.web"), text: $store.info.web)
            LabeledField(label: L.t("info.city"), text: $store.info.city)
        }

        SectionSubheader(title: L.t("info.sec.extras"))
        LabeledField(label: L.t("info.tagline"), text: $store.info.tagline)
        LabeledField(label: L.t("info.cta"), text: $store.info.cta)
        LabeledField(label: L.t("info.cta.url"), text: $store.info.ctaURL)
        LabeledField(label: L.t("info.banner1"), text: $store.info.banner)
        LabeledField(label: L.t("info.banner2"), text: $store.info.banner2)
    }
}

private struct SectionSubheader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.ui(size: 10, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Theme.textMuted)
            .padding(.top, 4)
    }
}

// MARK: - Étape 3 : Designer Photo & Logo

private struct VisualDesignerStepView: View {
    @ObservedObject var store: AppStore
    @State private var isDropTargeted = false

    var body: some View {
        // Carte d'aperçu en direct du visuel + import par clic ou glisser-déposer
        HStack(spacing: 12) {
            VisualMiniSwatch(store: store)
                .frame(width: 74, height: 74)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.sunken))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(isDropTargeted ? Theme.accent : Theme.sep, lineWidth: isDropTargeted ? 1.5 : 0.5))

            VStack(alignment: .leading, spacing: 5) {
                Text(store.visual.customImageDisplayName ?? L.t("vis.demo.\(store.visual.type.rawValue)"))
                    .font(.ui(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textStrong)
                    .lineLimit(Look.lines)
                Text(L.t("vis.drop.hint"))
                    .font(.ui(size: 10.5))
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Button(L.t("vis.import")) { store.importCustomImage() }
                        .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    if store.visual.customImageFilename != nil {
                        Button(L.t("vis.reset")) { store.resetDemoVisual() }
                            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .matSurface(radius: 11, fill: Theme.contentBg)
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isDropTargeted ? Theme.accent : Color.clear, lineWidth: 1.5)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            guard let provider = providers.first else { return false }
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                guard let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                Task { @MainActor in store.importCustomImage(from: url) }
            }
            return true
        }

        OptionGridSection(title: L.t("vis.type"), columns: 4, items: VisualType.allCases.map { ($0, L.t("vis.type.\($0.rawValue)")) }, selection: $store.visual.type)

        if store.visual.type != .none {
            OptionGridSection(title: L.t("vis.shape"), columns: 3, items: VisualShape.allCases.map { ($0, L.t("vis.shape.\($0.rawValue)")) }, selection: Binding(
                get: { store.visual.shape },
                set: { newShape in
                    store.visual.shape = newShape
                    if newShape == .circle { store.visual.radiusPercent = 50 }
                    else if newShape == .square { store.visual.radiusPercent = 3 }
                    else if newShape == .rounded || newShape == .portrait { store.visual.radiusPercent = 20 }
                }
            ))

            if store.visual.shape != .hex {
                LabeledSlider(title: L.t("vis.radius"), valueText: "\(Int(store.visual.radiusPercent)) %", value: Binding(
                    get: { store.visual.radiusPercent },
                    set: { v in
                        store.visual.radiusPercent = v
                        if store.visual.shape == .circle || store.visual.shape == .square { store.visual.shape = .rounded }
                    }
                ), range: 0...50)
            }

            HStack(spacing: 10) {
                LabeledSlider(title: L.t("vis.size"), valueText: "\(Int(store.visual.size)) px", value: $store.visual.size, range: 40...120)
                LabeledSlider(title: L.t("vis.zoom"), valueText: "\(Int(store.visual.zoomPercent)) %", value: $store.visual.zoomPercent, range: 100...155)
            }

            if store.visual.type == .photo || store.visual.type == .logo {
                HStack(spacing: 10) {
                    LabeledSlider(title: L.t("vis.pos.x"), valueText: "\(Int(store.visual.offsetX)) %", value: $store.visual.offsetX, range: -45...45, step: 1)
                    LabeledSlider(title: L.t("vis.pos.y"), valueText: "\(Int(store.visual.offsetY)) %", value: $store.visual.offsetY, range: -45...45, step: 1)
                }

                HStack(spacing: 6) {
                    if store.visual.type == .photo {
                        Button {
                            store.autoCenterFace()
                        } label: {
                            Label(L.t("vis.face.btn"), systemImage: "faceid")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    }
                    Button(L.t("vis.face.reset")) {
                        store.resetVisualPosition()
                    }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    .disabled(store.visual.offsetX == 0 && store.visual.offsetY == 0 && store.visual.zoomPercent == 100)
                }
            }

            OptionGridSection(title: L.t("vis.border"), columns: 2, items: VisualBorderStyle.allCases.map { ($0, L.t("vis.border.\($0.rawValue)")) }, selection: $store.visual.border)
            if store.visual.border != .none {
                OptionGridSection(title: L.t("vis.bcolor"), columns: 4, items: VisualBorderColor.allCases.map { ($0, L.t("vis.bcolor.\($0.rawValue)")) }, selection: $store.visual.borderColor)
            }
            OptionGridSection(title: L.t("vis.filter"), columns: 4, items: VisualFilter.allCases.map { ($0, L.t("vis.filter.\($0.rawValue)")) }, selection: $store.visual.filter)
            if store.visual.type == .logo {
                OptionGridSection(title: L.t("vis.logobg"), columns: 4, items: LogoBackground.allCases.map { ($0, L.t("vis.logobg.\($0.rawValue)")) }, selection: $store.visual.logoBg)
            }
        }
    }
}

private struct VisualMiniSwatch: View {
    @ObservedObject var store: AppStore
    @State private var dragStartOffset: CGSize? = nil

    var body: some View {
        Group {
            if store.visual.type == .none {
                Text(L.t("vis.type.none"))
                    .font(.ui(size: 10.5))
                    .foregroundStyle(Theme.textMuted)
            } else if let img = store.cachedVisualSwatchImage {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 58, height: 58)
            } else {
                Circle()
                    .fill(Color(hexString: store.style.colorHex))
                    .frame(width: 50, height: 50)
                    .overlay(Text(SignatureRenderer.initials(of: store.info.name)).font(.ui(size: 16, weight: .bold)).foregroundStyle(.white))
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    guard store.visual.type == .photo || store.visual.type == .logo else { return }
                    let base = dragStartOffset ?? CGSize(width: store.visual.offsetX, height: store.visual.offsetY)
                    if dragStartOffset == nil { dragStartOffset = base }
                    let nx = max(-45.0, min(45.0, (Double(base.width) + Double(value.translation.width) * 1.1).rounded()))
                    let ny = max(-45.0, min(45.0, (Double(base.height) + Double(value.translation.height) * 1.1).rounded()))
                    store.visual.offsetX = nx
                    store.visual.offsetY = ny
                }
                .onEnded { _ in
                    dragStartOffset = nil
                }
        )
    }
}

// MARK: - Étape 4 : Studio Signatures Animées

private struct MotionStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        CalloutBox(title: L.t("anim.callout.title"), bodyText: L.t("anim.callout.body"))
        ToggleRowView(title: L.t("anim.master"), isOn: $store.motion.enabled)

        OptionGridSection(title: L.t("anim.ink"), columns: 3, items: InkAnimationMode.allCases.map { ($0, L.t("anim.ink.\($0.rawValue)")) }, selection: $store.motion.ink)
        OptionGridSection(title: L.t("anim.logo"), columns: 3, items: LogoAnimationMode.allCases.map { ($0, L.t("anim.logo.\($0.rawValue)")) }, selection: $store.motion.logo)

        ToggleRowView(title: L.t("anim.dynbanner"), isOn: $store.motion.dynBanner)
        ToggleRowView(title: L.t("anim.ctapulse"), isOn: $store.motion.ctaPulse)

        LabeledSlider(
            title: L.t("anim.duration"),
            valueText: String(format: "%.1f s", store.motion.duration),
            value: $store.motion.duration,
            range: 1.6...4.4,
            step: 0.2
        )

        OptionGridSection(title: L.t("anim.loop"), columns: 2, items: [
            (true, L.t("anim.loop.inf")),
            (false, L.t("anim.loop.once"))
        ], selection: $store.motion.loopInfinite)

        HStack(spacing: 8) {
            Button(L.t("anim.replay")) { store.replayAnimation() }
                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                .frame(maxWidth: .infinity)
            Button(L.t("anim.test.outlook")) {
                store.viewMode = store.viewMode == .outlook ? .preview : .outlook
            }
            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
            .frame(maxWidth: .infinity)
        }

        Button(L.t("anim.export.gif")) { store.exportCalligraphyGIF() }
            .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
            .frame(maxWidth: .infinity)

        CalloutBox(title: L.t("anim.budget.title", 34), bodyText: L.t("anim.budget.body"))
    }
}

// MARK: - Étape 5 : Design & Typographie

private struct DesignStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L.t("style.color")).font(.ui(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
                Spacer()
                Text(store.style.colorHex.uppercased()).font(.ui(size: 10.5, weight: .medium, design: .monospaced)).foregroundStyle(Theme.accentText)
            }
            HStack(spacing: 7) {
                ForEach(SignaturePalette.all, id: \.hex) { pal in
                    let active = store.style.colorHex.lowercased() == pal.hex.lowercased()
                    Button { store.style.colorHex = pal.hex } label: {
                        Circle()
                            .fill(Color(hexString: pal.hex))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(active ? Theme.textStrong : Color.clear, lineWidth: 2).padding(-3))
                    }
                    .buttonStyle(.plain)
                    .help(L.t(pal.nameKey))
                }
                Spacer(minLength: 2)
                ColorPicker("", selection: Binding(
                    get: { Color(hexString: store.style.colorHex) },
                    set: { store.style.colorHex = $0.toHexString() }
                ), supportsOpacity: false)
                .labelsHidden()
                .help(L.t("style.color.custom"))
            }
        }

        OptionGridSection(title: L.t("style.font"), columns: 2, items: MailFontFamily.allCases.map { ($0, L.t("style.font.\($0.rawValue)")) }, selection: $store.style.font)

        OptionGridSection(title: L.t("style.width"), columns: 3, items: [
            (480, "480 px"), (540, "540 px"), (600, "600 px")
        ], selection: $store.style.maxWidth)

        OptionGridSection(title: L.t("style.density"), columns: 3, items: LayoutDensity.allCases.map { ($0, L.t("style.density.\($0.rawValue)")) }, selection: $store.style.density)
        OptionGridSection(title: L.t("style.calligraphy"), columns: 3, items: CalligraphyStyle.allCases.map { ($0, L.t("style.calligraphy.\($0.rawValue)")) }, selection: $store.style.signStyle)
        OptionGridSection(title: L.t("style.sep"), columns: 2, items: SeparatorStyle.allCases.map { ($0, L.t("style.sep.\($0.rawValue)")) }, selection: $store.style.sep)

        ToggleRowView(title: L.t("style.cta"), isOn: $store.style.showCta)
        ToggleRowView(title: L.t("style.banner"), isOn: $store.style.showBanner)
        ToggleRowView(title: L.t("style.legal"), isOn: $store.style.showLegal)
    }
}

// MARK: - Étape 6 : Réseaux sociaux (avec Flickr et garde-fou Exclaimer)

private struct SocialStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        let count = store.style.activeSocials.count
        let isWarn = count > 4
        CalloutBox(
            title: L.t(isWarn ? "soc.rule.warn.title" : "soc.rule.ok.title", count),
            bodyText: L.t(isWarn ? "soc.rule.warn.body" : "soc.rule.ok.body"),
            warning: isWarn
        )

        ForEach(SocialNetwork.allCases) { net in
            let isOn = Binding<Bool>(
                get: { store.style.activeSocials.contains(net) },
                set: { active in
                    if active { store.style.activeSocials.insert(net) }
                    else { store.style.activeSocials.remove(net) }
                }
            )
            VStack(spacing: 5) {
                ToggleRowView(title: net.displayName, isOn: isOn)
                if isOn.wrappedValue {
                    TextField(net.defaultURL, text: Binding(
                        get: { store.style.socialURLs[net.rawValue] ?? net.defaultURL },
                        set: { store.style.socialURLs[net.rawValue] = $0 }
                    ))
                    .textFieldStyle(.plain)
                    .font(.ui(size: 11.5))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 27)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
                }
            }
        }

        OptionGridSection(title: L.t("soc.style"), columns: 3, items: SocialStyle.allCases.map { ($0, L.t("soc.style.\($0.rawValue)")) }, selection: $store.style.socStyle)
    }
}

// MARK: - Étape 7 : Installer & Exporter (multi-clients mail)

private struct InstallStepView: View {
    @ObservedObject var store: AppStore

    private func badgeColor(for client: InstallClientGuide) -> Color {
        switch client {
        case .appleMail: return Theme.accent
        case .gmail: return Theme.ok
        case .outlook: return Theme.cyan
        case .thunderbird: return Theme.amber
        case .spark: return Theme.violet
        case .webmail: return Theme.cyan
        case .iosMail: return Theme.accent
        case .teamCSV: return Theme.violet
        }
    }

    var body: some View {
        // Sélecteur 8 clients mail + lot CSV
        OptionGridSection(title: L.t("step.install.title"), columns: 2, items: InstallClientGuide.allCases.map { ($0, L.t("inst.guide.\($0.rawValue)")) }, selection: $store.installClient)

        // Carte dédiée au client mail sélectionné
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(L.t("inst.guide.\(store.installClient.rawValue)"))
                    .font(.ui(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.textStrong)
                Spacer(minLength: 4)
                let bColor = badgeColor(for: store.installClient)
                Text(L.t("inst.badge.\(store.installClient.rawValue)"))
                    .font(.ui(size: 10, weight: .semibold))
                    .foregroundStyle(bColor)
                    .lineLimit(Look.lines)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(bColor.opacity(0.18)))
            }

            Text(L.t("inst.guide.\(store.installClient.rawValue).steps"))
                .font(.ui(size: 11.5))
                .foregroundStyle(Theme.textMuted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            // Jauge de taille HTML spécifique Gmail (limite 10 000 caractères)
            if store.installClient == .gmail {
                let chars = store.gmailOptimizedHTMLCharCount
                let overLimit = chars > 10_000
                HStack(spacing: 6) {
                    Circle()
                        .fill(overLimit ? Theme.warn : Theme.ok)
                        .frame(width: 7, height: 7)
                    Text(L.t("inst.gmail.chars", chars))
                        .font(.ui(size: 11, weight: .medium))
                        .foregroundStyle(overLimit ? Theme.warn : Theme.textMuted)
                        .monospacedDigit()
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
            }

            // Bouton principal spécifique au client
            switch store.installClient {
            case .appleMail:
                Button(L.t("inst.apple.btn")) { store.installToAppleMail() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .gmail:
                Button(L.t("inst.btn.gmail")) { store.copyForGmail() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .outlook:
                Button(L.t("inst.btn.outlook")) { store.exportOutlookPack() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .thunderbird:
                Button(L.t("inst.btn.thunderbird")) { store.exportStandaloneClientHTML(clientTag: "thunderbird") }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .spark:
                Button(L.t("inst.btn.spark")) { store.copyForSpark() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .webmail:
                Button(L.t("inst.btn.webmail")) { store.copyForWebmail() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .iosMail:
                Button(L.t("inst.btn.iosMail")) { store.copyForIOSMail() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            case .teamCSV:
                Button(L.t("inst.team.btn")) { store.exportTeamCSV() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .frame(maxWidth: .infinity)
            }

            // Actions secondaires universelles (.html autonome / copie riche / texte brut .txt)
            if store.installClient != .teamCSV {
                HStack(spacing: 6) {
                    if store.installClient == .outlook {
                        Button(L.t("inst.rich.btn")) { store.copyRich() }
                            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                            .frame(maxWidth: .infinity)
                    } else if store.installClient != .thunderbird {
                        Button(L.t("inst.btn.exportHTML")) { store.exportStandaloneClientHTML(clientTag: store.installClient.rawValue) }
                            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                            .frame(maxWidth: .infinity)
                    }
                    Button(L.t("inst.btn.plainText")) { store.copyPlainText() }
                        .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .matSurface(radius: 11, fill: Theme.contentBg)

        installCard(title: L.t("inst.html.title"), badge: L.t("inst.html.badge"), badgeColor: Theme.violet, bodyText: L.t("inst.html.body"), buttonTitle: L.t("inst.html.btn"), prominent: false) {
            store.exportBundle()
        }
        installCard(title: L.t("pl.pack.title"), badge: "2400 px + SVG", badgeColor: Theme.cyan, bodyText: L.t("pl.pack.body"), buttonTitle: L.t("pl.pack.btn"), prominent: false) {
            store.exportPhotologoPack()
        }
    }

    private func installCard(title: String, badge: String, badgeColor: Color, bodyText: String, buttonTitle: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.ui(size: 12.5, weight: .semibold)).foregroundStyle(Theme.textStrong)
                Spacer()
                Text(badge)
                    .font(.ui(size: 10, weight: .semibold))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(badgeColor.opacity(0.18)))
            }
            Text(bodyText)
                .font(.ui(size: 11.5))
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(buttonTitle, action: action)
                .buttonStyle(FlatButtonStyle(prominent: prominent, compact: true))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .matSurface(radius: 11, fill: Theme.contentBg)
    }
}

// MARK: - 3. Grande scène d'aperçu à droite + Moteur Aléatoire + Barre Qualité

private struct PreviewWorkspaceView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(spacing: 10) {
            // En-tête de l'aperçu (zéro troncature : sélecteur Studio sur Plume/Photologo/Animé, contrôles Mail sinon)
            let isStudioStage = store.step == .calligraphy || store.step == .photologo || store.step == .motion || store.stageMode != .mail
            HStack(spacing: 8) {
                Text(L.t("prev.title"))
                    .font(.ui(size: 14, weight: .bold))
                    .foregroundStyle(Theme.textStrong)
                    .lineLimit(Look.lines)
                Spacer(minLength: 6)

                if isStudioStage {
                    InlineSegmented(items: PreviewStageMode.allCases.map { ($0, L.t("stage.\($0.rawValue)")) }, selection: $store.stageMode)
                        .fixedSize()
                    if store.stageMode == .mail {
                        InlineSegmented(items: [
                            (MailPreviewBg.light, L.t("prev.bg.light")),
                            (MailPreviewBg.dark, L.t("prev.bg.dark"))
                        ], selection: $store.mailBg)
                        .fixedSize()
                    }
                } else {
                    InlineSegmented(items: [
                        (MailPreviewBg.light, L.t("prev.bg.light")),
                        (MailPreviewBg.dark, L.t("prev.bg.dark"))
                    ], selection: $store.mailBg)
                    .fixedSize()

                    InlineSegmented(items: [
                        (PreviewViewport.desktop, L.t("prev.vp.desktop")),
                        (PreviewViewport.mobile, L.t("prev.vp.mobile"))
                    ], selection: $store.viewport)
                    .fixedSize()

                    InlineSegmented(items: [
                        (PreviewViewMode.preview, L.t("prev.vm.preview")),
                        (PreviewViewMode.outlook, L.t("prev.vm.outlook")),
                        (PreviewViewMode.html, L.t("prev.vm.html"))
                    ], selection: $store.viewMode)
                    .fixedSize()
                }
            }

            // Zone de rendu WKWebView, HTML, Zoom animé ou Photologo
            Group {
                if store.stageMode != .mail {
                    StudioStageCanvasView(store: store)
                } else if store.viewMode == .html {
                    ScrollView([.vertical, .horizontal]) {
                        Text(store.cachedSignatureHTML)
                            .font(.ui(size: 11.5, design: .monospaced))
                            .foregroundStyle(Theme.accentText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                } else {
                    PreviewWebView(html: store.cachedPreviewDocument, nonce: store.previewNonce)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .matSurface(radius: 10, fill: Theme.sunken)

            // Lecteur d'animation live avant export GIF (visible dès qu'on travaille sur Plume / Photologo / Animé / Zoom)
            if store.step == .calligraphy || store.step == .photologo || store.step == .motion || store.stageMode != .mail {
                LiveAnimationPlayerBar(store: store)
            }

            // Bandeau Moteur Aléatoire
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "shuffle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.violet)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.violet.opacity(0.20)))
                    Text(L.t("rand.title"))
                        .font(.ui(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textStrong)
                    Text(L.t("rand.sub"))
                        .font(.ui(size: 11))
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(Look.lines)
                    Spacer()
                    Button {
                        store.randomizeSignature()
                    } label: {
                        Label(L.t("rand.btn"), systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    .help(L.t("tip.random"))
                }

                Divider().overlay(Theme.sep)

                HStack(spacing: 6) {
                    lockChip(L.t("rand.lock.tpl"), locked: $store.locks.template)
                    lockChip(L.t("rand.lock.color"), locked: $store.locks.color)
                    lockChip(L.t("rand.lock.font"), locked: $store.locks.font)
                    lockChip(L.t("rand.lock.vis"), locked: $store.locks.visual)

                    Spacer(minLength: 6)

                    Text(L.t("rand.history"))
                        .font(.ui(size: 10.5))
                        .foregroundStyle(Theme.textMuted)

                    ForEach(Array(store.history.enumerated()), id: \.element.id) { idx, snap in
                        let active = idx == store.historyIndex
                        Button {
                            store.restoreHistory(at: idx)
                        } label: {
                            Text("#\(snap.index) · \(snap.shortTitle)")
                                .font(.ui(size: 10.5, weight: active ? .semibold : .medium, design: .monospaced))
                                .foregroundStyle(active ? Color.white : Theme.textMuted)
                                .padding(.horizontal, 8)
                                .frame(minHeight: 24)
                                .background(Capsule().fill(active ? Theme.accent : Theme.control))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(11)
            .matSurface(radius: 11, fill: Theme.surface)

            // Barre Conformité Exclaimer & Export
            HStack(spacing: 8) {
                let h = store.cachedHealth
                let kb = String(format: "%.1f", Double(h.htmlSizeBytes) / 1024.0)
                Button { store.showHealthSheet = true } label: {
                    HStack(spacing: 7) {
                        Circle().fill(h.allPassed ? Theme.ok : Theme.warn).frame(width: 7, height: 7)
                        Text(h.allPassed
                             ? L.t("health.ok", h.passedCount, h.totalCount, store.style.maxWidth, kb)
                             : L.t("health.warn", h.passedCount, h.totalCount))
                            .font(.ui(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textMuted)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 27)
                    .matSurface(radius: 999, fill: Theme.surface)
                }
                .buttonStyle(.plain)
                .help(L.t("tip.health"))

                Spacer()

                Button(L.t("menu.copy.html")) { store.copyHTML() }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                Button {
                    store.installInDefaultMailClient()
                } label: {
                    Label(L.t("prev.install.default", store.defaultMailClient.displayName), systemImage: "arrow.down.to.line")
                }
                .buttonStyle(FlatButtonStyle(prominent: true, compact: true, tintOverride: Theme.ok))
            }
        }
        .padding(14)
        .matSurface(radius: M.cardRadius, fill: Theme.contentBg)
    }

    private func lockChip(_ title: String, locked: Binding<Bool>) -> some View {
        Button { locked.wrappedValue.toggle() } label: {
            HStack(spacing: 4) {
                Image(systemName: locked.wrappedValue ? "lock.fill" : "lock.open")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(title)
                    .font(.ui(size: 10.5, weight: locked.wrappedValue ? .semibold : .medium))
            }
            .foregroundStyle(locked.wrappedValue ? Theme.accentText : Theme.textMuted)
            .padding(.horizontal, 9)
            .frame(minHeight: 25)
            .background(Capsule().fill(locked.wrappedValue ? Theme.controlActive : Theme.control))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Feuilles modales (Import, Qualité, Réglages)

private struct ImportSheetView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.t("imp.title")).font(.ui(size: 18, weight: .bold)).foregroundStyle(Theme.textStrong)
                    Text(L.t("imp.sub")).font(.ui(size: 12)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                Button { store.showImportSheet = false } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).frame(width: 28, height: 28)
                }
                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
            }

            HStack(spacing: 8) {
                sourceTile(.appleMail, icon: "envelope", tint: Theme.accent)
                sourceTile(.sentEmails, icon: "paperplane", tint: Theme.cyan)
                sourceTile(.contacts, icon: "person.crop.rectangle", tint: Theme.ok)
                sourceTile(.clipboardHTML, icon: "chevron.left.forwardslash.chevron.right", tint: Theme.amber)
            }

            VStack(alignment: .leading, spacing: 8) {
                if store.importSource == .clipboardHTML {
                    HStack {
                        Text(L.t("imp.paste.placeholder"))
                            .font(.ui(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textMuted)
                        Spacer()
                        Button(L.t("imp.paste.btn")) { store.pasteFromClipboardIntoImporter() }
                            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    }
                    TextEditor(text: $store.pastedImportText)
                        .font(.ui(size: 11.5, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .frame(height: 92)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.control))
                }

                if store.isScanningImport {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L.t("imp.scanning"))
                            .font(.ui(size: 12))
                            .foregroundStyle(Theme.textMuted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 110, alignment: .center)
                } else if let issue = store.importPermissionIssue, store.detectedItems.isEmpty {
                    VStack(spacing: 9) {
                        Image(systemName: issue == .contacts ? "person.crop.circle.badge.exclamationmark" : "lock.shield")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.warn)
                        Text(L.t(issue == .contacts ? "imp.perm.contacts.title" : "imp.perm.fda.title"))
                            .font(.ui(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.textStrong)
                        Text(L.t(issue == .contacts ? "imp.perm.contacts.body" : "imp.perm.fda.body"))
                            .font(.ui(size: 11.5))
                            .foregroundStyle(Theme.textMuted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                        Button(L.t("imp.perm.open")) { store.openImportPermissionSettings() }
                            .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                    }
                    .frame(maxWidth: .infinity, minHeight: 135, alignment: .center)
                    .padding(.vertical, 6)
                } else if store.detectedItems.isEmpty {
                    Text(L.t("imp.empty"))
                        .font(.ui(size: 12))
                        .foregroundStyle(Theme.textMuted)
                        .frame(maxWidth: .infinity, minHeight: store.importSource == .clipboardHTML ? 44 : 110, alignment: .center)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                } else {
                    ScrollView {
                        VStack(spacing: 5) {
                            ForEach(store.detectedItems) { item in
                                let sel = item.id == store.selectedImportId
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title).font(.ui(size: 12.5, weight: .semibold)).foregroundStyle(Theme.textStrong).lineLimit(Look.lines)
                                        Text(item.meta).font(.ui(size: 11)).foregroundStyle(Theme.textMuted).lineLimit(Look.lines)
                                    }
                                    Spacer()
                                    Text(item.badge)
                                        .font(.ui(size: 10.5, weight: .semibold))
                                        .foregroundStyle(Theme.accentText)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Capsule().fill(Theme.control))
                                }
                                .padding(9)
                                .contentShape(Rectangle())
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(sel ? Theme.controlActive : Color.clear))
                                .onTapGesture(count: 2) {
                                    store.selectedImportId = item.id
                                    store.applySelectedImport()
                                }
                                .onTapGesture {
                                    store.selectedImportId = item.id
                                }
                            }
                        }
                    }
                    .frame(height: store.importSource == .clipboardHTML ? 68 : 175)
                }
            }
            .padding(10)
            .matSurface(radius: 11, fill: Theme.winBg)

            HStack {
                Button(L.t("imp.scan.btn")) { store.rescanImportSource() }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                Button(L.t("imp.browse.btn")) { store.browseImportFile() }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                Spacer()
                Button(L.t("imp.cancel")) { store.showImportSheet = false }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: false))
                Button(L.t("imp.apply")) { store.applySelectedImport() }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: false))
                    .disabled(store.selectedImportId == nil)
            }
        }
        .padding(22)
        .frame(width: 680)
    }

    private func sourceTile(_ kind: ImportSourceKind, icon: String, tint: Color) -> some View {
        let on = store.importSource == kind
        return Button {
            store.importSource = kind
            store.rescanImportSource()
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.18)))
                Text(L.t("imp.src.\(kind.rawValue)")).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.textStrong).lineLimit(Look.lines)
                Text(L.t("imp.src.\(kind.rawValue).sub")).font(.ui(size: 10.5)).foregroundStyle(Theme.textMuted).lineLimit(2)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? Theme.controlActive : Theme.control))
        }
        .buttonStyle(.plain)
    }
}

private struct HealthSheetView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L.t("health.sheet.title")).font(.ui(size: 18, weight: .bold)).foregroundStyle(Theme.textStrong)
                Text(L.t("health.sheet.sub")).font(.ui(size: 12)).foregroundStyle(Theme.textMuted)
            }

            VStack(spacing: 7) {
                ForEach(store.cachedHealth.items) { item in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.ui(size: 12.5, weight: .semibold)).foregroundStyle(Theme.textStrong)
                            Text(item.detail).font(.ui(size: 11)).foregroundStyle(Theme.textMuted)
                        }
                        Spacer()
                        Text(item.pill)
                            .font(.ui(size: 10.5, weight: .semibold))
                            .foregroundStyle(item.ok ? Theme.ok : Theme.warn)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill((item.ok ? Theme.ok : Theme.warn).opacity(0.16)))
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.control))
                }
            }
            .padding(10)
            .matSurface(radius: 11, fill: Theme.winBg)

            HStack {
                Text(L.t("health.sheet.note")).font(.ui(size: 11)).foregroundStyle(Theme.textMuted)
                Spacer()
                Button(L.t("imp.close")) { store.showHealthSheet = false }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: false))
            }
        }
        .padding(22)
        .frame(width: 530)
    }
}

private struct SettingsSheetView: View {
    @ObservedObject var store: AppStore
    @ObservedObject var updater = Updater.shared
    @ObservedObject var look = LookPrefs.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L.t("set.title")).font(.ui(size: 18, weight: .bold)).foregroundStyle(Theme.textStrong)

            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("set.appearance")).font(.ui(size: 12, weight: .semibold)).foregroundStyle(Theme.textMuted)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L.t("set.theme")).font(.ui(size: 12.5)).foregroundStyle(Theme.text)
                        Spacer()
                        InlineSegmented(items: [
                            (AppThemeMode.dark, L.t("set.theme.dark")),
                            (AppThemeMode.light, L.t("set.theme.light")),
                            (AppThemeMode.system, L.t("set.theme.system"))
                        ], selection: $store.themeMode)
                    }
                    Text(L.t("set.theme.note")).font(.ui(size: 11)).foregroundStyle(Theme.textMuted)

                    ToggleRowView(title: L.t("look.legible"), isOn: $look.legible)
                    Text(L.t("look.textSize")).font(.ui(size: 12.5)).foregroundStyle(Theme.text)
                    InlineSegmented(items: Look.textSizes.map { ($0, InterfaceZoom.label($0)) }, selection: $look.textSize)
                    Text(L.t("look.size")).font(.ui(size: 12.5)).foregroundStyle(Theme.text)
                    HStack(spacing: 2) {
                        ForEach(InterfaceZoom.levels, id: \.self) { level in
                            Button(InterfaceZoom.label(level)) { look.setZoom(level) }
                                .buttonStyle(FlatButtonStyle(prominent: abs(look.zoom - level) < 0.001, compact: true))
                                .disabled(!look.available.contains(level))
                                .opacity(look.available.contains(level) ? 1 : 0.4)
                                .help(look.available.contains(level) ? "" : L.t("look.sizeTooBig"))
                        }
                    }
                }
                .padding(12)
                .matSurface(radius: 11, fill: Theme.winBg)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("upd.section")).font(.ui(size: 12, weight: .semibold)).foregroundStyle(Theme.textMuted)
                VStack(alignment: .leading, spacing: 10) {
                    ToggleRowView(title: L.t("upd.auto"), isOn: $updater.autoUpdate)
                    HStack {
                        Text(updaterStatusText).font(.ui(size: 11.5)).foregroundStyle(Theme.textMuted)
                        Spacer()
                        if case .available(let v) = updater.state {
                            Button(L.t("upd.install", v)) { Task { await updater.install() } }
                                .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                        } else {
                            Button(L.t("upd.check")) { Task { await updater.check() } }
                                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                                .disabled(updater.state == .checking || updater.state == .downloading)
                        }
                    }
                }
                .padding(12)
                .matSurface(radius: 11, fill: Theme.winBg)
            }

            HStack {
                Spacer()
                Button(L.t("imp.close")) { store.showSettingsSheet = false }
                    .buttonStyle(FlatButtonStyle(prominent: true, compact: false))
            }
        }
        .padding(22)
        .frame(width: 500)
        .id("\(look.legible)-\(look.textSize)")
    }

    private var updaterStatusText: String {
        switch updater.state {
        case .idle, .upToDate: return L.t("upd.uptodate", updater.currentVersion)
        case .checking: return L.t("upd.checking")
        case .available(let v): return L.t("upd.available", v)
        case .downloading: return L.t("upd.downloading")
        case .failed(let msg): return msg
        }
    }
}

// MARK: - Composants réutilisables Flat Round

private struct LabeledField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.ui(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(.ui(size: 12.5))
                .foregroundStyle(Theme.textStrong)
                .padding(.horizontal, 10)
                .frame(minHeight: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.control))
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.ui(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
                Spacer()
                Text(valueText).font(.ui(size: 10.5, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.accentText)
            }
            if let s = step {
                Slider(value: $value, in: range, step: s).tint(Theme.accent)
            } else {
                Slider(value: $value, in: range).tint(Theme.accent)
            }
        }
    }
}

private struct ToggleRowView: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title).font(.ui(size: 12)).foregroundStyle(Theme.text)
            Spacer()
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(Theme.ok)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .matSurface(radius: 9, fill: Theme.contentBg)
    }
}

private struct CalloutBox: View {
    let title: String
    let bodyText: String
    var warning: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.ui(size: 11.5, weight: .semibold)).foregroundStyle(warning ? Theme.warn : Theme.textStrong)
            Text(bodyText).font(.ui(size: 11)).foregroundStyle(Theme.textMuted).fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .matSurface(radius: 9, fill: Theme.contentBg)
    }
}

private struct OptionGridSection<T: Hashable>: View {
    let title: String
    let columns: Int
    let items: [(T, String)]
    @Binding var selection: T

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.ui(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: columns), spacing: 5) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, pair in
                    let active = selection == pair.0
                    Button { selection = pair.0 } label: {
                        Text(pair.1)
                            .font(.ui(size: 11.5, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? Theme.accentText : Theme.textMuted)
                            .lineLimit(Look.lines)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(active ? Theme.accent.opacity(0.15) : Theme.control)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(active ? Theme.accent.opacity(0.45) : Color.clear, lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct SegmentedPillBar<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, pair in
                let active = selection == pair.0
                Button { selection = pair.0 } label: {
                    Text(pair.1)
                        .font(.ui(size: 11.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Theme.textStrong : Theme.textMuted)
                        .lineLimit(Look.lines)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 28)
                        .background(Capsule().fill(active ? Theme.floating : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.control))
    }
}

private struct InlineSegmented<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, pair in
                let active = selection == pair.0
                Button { selection = pair.0 } label: {
                    Text(pair.1)
                        .font(.ui(size: 11, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Theme.textStrong : Theme.textMuted)
                        .lineLimit(Look.lines)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 26)
                        .background(Capsule().fill(active ? Theme.floating : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.control))
    }
}

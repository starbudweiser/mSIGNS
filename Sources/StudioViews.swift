// mSIGNS — Vues SwiftUI du Studio Calligraphie (6 polices OFL + Générateur IA + Dessin trackpad),
// Studio Photologo HD, Modules (MySignature + Signature Hound), Scènes Photo/Zoom et Lecteur d'animation live.
import AppKit
import SwiftUI

// MARK: - Étape Plume : Calligraphies (6 choix) + Générateur IA + Dessin Trackpad

struct CalligraphyStepView: View {
    @ObservedObject var store: AppStore
    @State private var apiKeyInput: String = ""

    private let inkSwatches = ["#18181b", "#c6362f", "#1e3a5f", "#b08a4f", "#0f766e", "#6d28d9", "#ffffff"]

    var body: some View {
        StudioSegmentedPill(items: [
            (CalligraphyStudioMode.fonts, L.t("cal.mode.fonts")),
            (CalligraphyStudioMode.ai, L.t("cal.mode.ai")),
            (CalligraphyStudioMode.draw, L.t("cal.mode.draw"))
        ], selection: $store.calligraphy.mode)

        switch store.calligraphy.mode {
        case .fonts:
            fontsSection
        case .ai:
            aiSection
        case .draw:
            drawSection
        }

        // Encre calligraphique commune aux 3 modes
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L.t("cal.ink")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
                Spacer()
                Text(store.calligraphy.inkHex.uppercased())
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.accentText)
            }
            HStack(spacing: 7) {
                ForEach(inkSwatches, id: \.self) { hex in
                    let active = store.calligraphy.inkHex.lowercased() == hex.lowercased()
                    Button { store.calligraphy.inkHex = hex } label: {
                        Circle()
                            .fill(Color(hexString: hex))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(hex == "#ffffff" ? Theme.sep : Color.clear, lineWidth: 1))
                            .overlay(Circle().strokeBorder(active ? Theme.textStrong : Color.clear, lineWidth: 2).padding(-3))
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 2)
                ColorPicker("", selection: Binding(
                    get: { Color(hexString: store.calligraphy.inkHex) },
                    set: { store.calligraphy.inkHex = $0.toHexString() }
                ), supportsOpacity: false)
                .labelsHidden()
            }
        }

        HStack(spacing: 7) {
            Button {
                store.calligraphy.appliedToMail = true
                store.stageMode = .mail
                store.rebuildPreview()
                store.showToast(L.t("cal.applied"))
            } label: {
                Label(store.calligraphy.appliedToMail ? L.t("cal.applied") : L.t("cal.apply"),
                      systemImage: store.calligraphy.appliedToMail ? "checkmark.circle.fill" : "signature")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(FlatButtonStyle(prominent: true, compact: true))

            if store.calligraphy.appliedToMail {
                Button(L.t("cal.remove")) {
                    store.calligraphy.appliedToMail = false
                    store.rebuildPreview()
                }
                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
            }
        }
    }

    @ViewBuilder
    private var fontsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t("cal.name")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            TextField(L.t("cal.name.placeholder"), text: $store.calligraphy.customText)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textStrong)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.control))
        }

        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("cal.grid.title")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                ForEach(CalligraphyFontChoice.allCases) { choice in
                    let active = store.calligraphy.font == choice
                    Button {
                        store.calligraphy.font = choice
                        store.calligraphy.appliedToMail = true
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.sunken)
                                Text(store.effectiveCalligraphyText)
                                    .font(Font(CalligraphyEngine.makeNSFont(choice, size: 19)))
                                    .foregroundStyle(Color(hexString: store.calligraphy.inkHex == "#18181b" && store.effectiveIsDarkUI ? "#f5f5f7" : store.calligraphy.inkHex))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.55)
                                    .padding(.horizontal, 6)
                            }
                            .frame(height: 50)

                            HStack(spacing: 4) {
                                Text(choice.displayName)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(Theme.textStrong)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Text(L.t(choice.tagKey))
                                    .font(.system(size: 9))
                                    .foregroundStyle(Theme.textMuted)
                            }
                        }
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(active ? Theme.accent.opacity(0.15) : Theme.contentBg))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(active ? Theme.accent.opacity(0.5) : Theme.sep, lineWidth: active ? 1.2 : 0.5))
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        StudioOptionGrid(title: L.t("cal.flourish"), columns: 2, items: CalligraphyFlourish.allCases.map { ($0, L.t("cal.flourish.\($0.rawValue)")) }, selection: $store.calligraphy.flourish)

        HStack(spacing: 10) {
            StudioSlider(title: L.t("cal.size"), valueText: "\(Int(store.calligraphy.sizePx)) px", value: $store.calligraphy.sizePx, range: 30...68)
            StudioSlider(title: L.t("cal.angle"), valueText: String(format: "%.1f°", store.calligraphy.angleDeg), value: $store.calligraphy.angleDeg, range: -8...4)
        }
    }

    @ViewBuilder
    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("cal.ai.title")).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.textStrong)
            Text(L.t("cal.ai.body")).font(.system(size: 11)).foregroundStyle(Theme.textMuted).fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(L.t("cal.ai.key")).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Theme.textMuted)
                    Spacer()
                    if store.hasGeminiKey {
                        Text(L.t("cal.ai.key.saved"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Theme.ok)
                    }
                }
                HStack(spacing: 6) {
                    SecureField("AIza...", text: $apiKeyInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, design: .monospaced))
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
                    Button(L.t("cal.ai.key.save")) {
                        store.saveGeminiKey(apiKeyInput)
                        apiKeyInput = ""
                    }
                    .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespaces).isEmpty)

                    if store.hasGeminiKey {
                        Button(L.t("cal.ai.key.clear")) { store.clearGeminiKey() }
                            .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
                    }
                }
            }

            StudioOptionGrid(title: L.t("cal.ai.style"), columns: 2, items: AISignatureStyle.allCases.map { ($0, L.t("cal.ai.style.\($0.rawValue)")) }, selection: $store.calligraphy.aiStyle)

            // Picklist hiérarchique de 32 métiers regroupés par 8 domaines d'activité
            VStack(alignment: .leading, spacing: 5) {
                Text(L.t("ai.prof.title"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
                Menu {
                    Button {
                        store.calligraphy.aiProfession = .general
                    } label: {
                        HStack {
                            Text(L.t("ai.prof.general"))
                            if store.calligraphy.aiProfession == .general { Image(systemName: "checkmark") }
                        }
                    }
                    Divider()
                    ForEach(AIProfessionDomain.allCases) { domain in
                        Menu(L.t("ai.dom.\(domain.rawValue)")) {
                            ForEach(domain.professions) { prof in
                                Button {
                                    store.calligraphy.aiProfession = prof
                                } label: {
                                    HStack {
                                        Text(L.t("ai.prof.\(prof.rawValue)"))
                                        if store.calligraphy.aiProfession == prof { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "briefcase")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.accentText)
                        Text(L.t("ai.prof.\(store.calligraphy.aiProfession.rawValue)"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.textStrong)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Theme.textMuted)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 29)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.control))
                }
                .menuStyle(.borderlessButton)
                .frame(maxWidth: .infinity)
            }

            Button {
                store.generateAISignature()
            } label: {
                HStack(spacing: 6) {
                    if store.aiGenerating {
                        ProgressView().controlSize(.small)
                        Text(L.t("cal.ai.generating"))
                    } else {
                        Image(systemName: "sparkles")
                        Text(L.t("cal.ai.generate"))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
            .disabled(store.aiGenerating || !store.hasGeminiKey)
        }
        .padding(11)
        .matSurface(radius: 11, fill: Theme.contentBg)
    }

    @ViewBuilder
    private var drawSection: some View {
        TrackpadDrawCanvasView(
            inkHex: store.calligraphy.inkHex,
            onCommitPNG: { png in store.saveDrawnSignaturePNG(png) }
        )
    }
}

// MARK: - Canvas de dessin à main levée (Trackpad / Souris / Apple Pencil, épaisseur selon vitesse)

private struct DrawnStroke {
    var points: [(CGPoint, CGFloat)] = []
}

private struct TrackpadDrawCanvasView: View {
    let inkHex: String
    let onCommitPNG: (Data) -> Void

    @State private var strokes: [DrawnStroke] = []
    @State private var activeStroke = DrawnStroke()
    @State private var lastPoint: CGPoint? = nil
    @State private var lastTime: TimeInterval = 0
    @State private var lastWidth: CGFloat = 3.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("cal.draw.hint"))
                .font(.system(size: 11))
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)

            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.white)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.black.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))

                    Canvas { ctx, _ in
                        let col = Color(hexString: inkHex == "#ffffff" ? "#18181b" : inkHex)
                        for stroke in strokes + [activeStroke] {
                            guard stroke.points.count >= 2 else { continue }
                            for i in 1..<stroke.points.count {
                                var p = Path()
                                p.move(to: stroke.points[i - 1].0)
                                p.addLine(to: stroke.points[i].0)
                                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: stroke.points[i].1, lineCap: .round, lineJoin: .round))
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                let now = Date().timeIntervalSinceReferenceDate
                                let pt = val.location
                                if let prev = lastPoint {
                                    let dist = hypot(pt.x - prev.x, pt.y - prev.y)
                                    let dt = max(0.004, now - lastTime)
                                    let speed = dist / dt
                                    let targetW = max(1.3, min(5.4, 4.8 - speed * 0.0032))
                                    let w = lastWidth * 0.72 + targetW * 0.28
                                    activeStroke.points.append((pt, w))
                                    lastWidth = w
                                } else {
                                    activeStroke = DrawnStroke(points: [(pt, 3.0)])
                                    lastWidth = 3.0
                                }
                                lastPoint = pt
                                lastTime = now
                            }
                            .onEnded { _ in
                                if activeStroke.points.count >= 2 { strokes.append(activeStroke) }
                                activeStroke = DrawnStroke()
                                lastPoint = nil
                            }
                    )
                }
                .onChange(of: geo.size) { _, _ in }
            }
            .frame(height: 132)

            HStack(spacing: 8) {
                Button(L.t("cal.draw.clear")) {
                    strokes.removeAll()
                    activeStroke = DrawnStroke()
                }
                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))

                Spacer()

                Button(L.t("cal.draw.use")) {
                    if let png = bakeStrokesToPNG(size: CGSize(width: 320, height: 132)) {
                        onCommitPNG(png)
                    }
                }
                .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                .disabled(strokes.isEmpty)
            }
        }
        .padding(10)
        .matSurface(radius: 11, fill: Theme.contentBg)
    }

    private func bakeStrokesToPNG(size: CGSize) -> Data? {
        let scale: CGFloat = 3.0
        let w = Int(size.width * scale)
        let h = Int(size.height * scale)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setStrokeColor(CGColor(srgbRed: 0.08, green: 0.08, blue: 0.1, alpha: 1))
        for stroke in strokes {
            guard stroke.points.count >= 2 else { continue }
            for i in 1..<stroke.points.count {
                ctx.setLineWidth(stroke.points[i].1)
                ctx.move(to: stroke.points[i - 1].0)
                ctx.addLine(to: stroke.points[i].0)
                ctx.strokePath()
            }
        }
        guard let cg = ctx.makeImage() else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return CalligraphyEngine.tintTransparentPNG(out as Data, toHex: inkHex) ?? (out as Data)
    }
}

// MARK: - Étape Photologo : Filigrane HD & Pack 4 fichiers

struct PhotologoStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t("pl.subtitle")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            TextField("PHOTOGRAPHY & DESIGN", text: $store.photologo.subtitle)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textStrong)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.control))
        }

        StudioOptionGrid(title: L.t("pl.ornament"), columns: 4, items: PhotologoOrnament.allCases.map { ($0, L.t("pl.ornament.\($0.rawValue)")) }, selection: $store.photologo.ornament)
        StudioOptionGrid(title: L.t("pl.ink"), columns: 4, items: PhotologoInkMode.allCases.map { ($0, L.t("pl.ink.\($0.rawValue)")) }, selection: $store.photologo.inkMode)
        StudioOptionGrid(title: L.t("pl.pos"), columns: 3, items: PhotologoPosition.allCases.map { ($0, L.t("pl.pos.\($0.rawValue)")) }, selection: $store.photologo.position)
        StudioSlider(title: L.t("pl.opacity"), valueText: "\(Int(store.photologo.opacityPercent)) %", value: $store.photologo.opacityPercent, range: 30...100)

        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("pl.pack.title")).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.textStrong)
            Text(L.t("pl.pack.body")).font(.system(size: 11)).foregroundStyle(Theme.textMuted).fixedSize(horizontal: false, vertical: true)
            Button(L.t("pl.pack.btn")) { store.exportPhotologoPack() }
                .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
                .frame(maxWidth: .infinity)
        }
        .padding(11)
        .matSurface(radius: 11, fill: Theme.contentBg)
    }
}

// MARK: - Étape Modules (MySignature + Signature Hound)

struct AddonsStepView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        // 1. Champs personnalisés (Signature Hound)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L.t("add.custom.title")).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.textStrong)
                    Text(L.t("add.custom.sub")).font(.system(size: 10.5)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                Button(L.t("add.custom.add")) {
                    store.addons.customFields.append(CustomFieldItem(label: "Studio", value: ""))
                }
                .buttonStyle(FlatButtonStyle(prominent: false, compact: true))
            }

            ForEach($store.addons.customFields) { $field in
                HStack(spacing: 5) {
                    TextField(L.t("add.custom.label"), text: $field.label)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 8)
                        .frame(width: 90, height: 27)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))

                    TextField(L.t("add.custom.value"), text: $field.value)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .padding(.horizontal, 8)
                        .frame(height: 27)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))

                    Button {
                        store.addons.customFields.removeAll { $0.id == field.id }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.textMuted)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .matSurface(radius: 10, fill: Theme.contentBg)

        // 2. Forme des icônes sociales (Signature Hound)
        StudioOptionGrid(title: L.t("add.socshape.title"), columns: 4, items: SocialIconShape.allCases.map { ($0, L.t("add.socshape.\($0.rawValue)")) }, selection: $store.addons.socialShape)

        // 3. Formule manuscrite (MySignature)
        addonToggleCard(title: L.t("add.signoff.title"), sub: L.t("add.signoff.sub"), isOn: $store.addons.signoffEnabled) {
            TextField("Bien cordialement,", text: $store.addons.signoffText)
                .textFieldStyle(.plain).font(.system(size: 12))
                .padding(.horizontal, 9).frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
        }

        // 4. Lien Visio / RDV
        addonToggleCard(title: L.t("add.video.title"), sub: L.t("add.video.sub"), isOn: $store.addons.videoEnabled) {
            VStack(spacing: 5) {
                TextField("Rejoindre ma visio", text: $store.addons.videoText)
                    .textFieldStyle(.plain).font(.system(size: 12))
                    .padding(.horizontal, 9).frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
                TextField("https://meet.google.com/...", text: $store.addons.videoURL)
                    .textFieldStyle(.plain).font(.system(size: 11.5))
                    .padding(.horizontal, 9).frame(height: 27)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
            }
        }

        // 5. Badges plateformes
        addonToggleCard(title: L.t("add.badges.title"), sub: L.t("add.badges.sub"), isOn: $store.addons.badgesEnabled) {
            TextField("App Store, Flickr Pro, GitHub", text: Binding(
                get: { store.addons.badgeLabels.joined(separator: ", ") },
                set: { store.addons.badgeLabels = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            ))
            .textFieldStyle(.plain).font(.system(size: 11.5))
            .padding(.horizontal, 9).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
        }

        // 6. Pied de page écologique
        addonToggleCard(title: L.t("add.green.title"), sub: L.t("add.green.sub"), isOn: $store.addons.greenEnabled) {
            TextField(L.t("add.green.default"), text: $store.addons.greenText)
                .textFieldStyle(.plain).font(.system(size: 11.5))
                .padding(.horizontal, 9).frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
        }

        // 7. Mention légale / RGPD (3 modèles + libre)
        addonToggleCard(title: L.t("style.legal"), sub: L.t("add.legal.preset"), isOn: $store.style.showLegal) {
            VStack(spacing: 6) {
                StudioOptionGrid(title: "", columns: 2, items: LegalPreset.allCases.map { ($0, L.t("add.legal.\($0.rawValue)")) }, selection: $store.addons.legalPreset)
                if store.addons.legalPreset == .custom {
                    TextField(L.t("prev.legal.text"), text: $store.addons.legalCustomText)
                        .textFieldStyle(.plain).font(.system(size: 11.5))
                        .padding(.horizontal, 9).frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.control))
                }
            }
        }
    }

    private func addonToggleCard<Content: View>(title: String, sub: String, isOn: Binding<Bool>, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.textStrong)
                    Text(sub).font(.system(size: 10.5)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                Toggle("", isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(Theme.ok)
            }
            if isOn.wrappedValue {
                content()
            }
        }
        .padding(10)
        .matSurface(radius: 10, fill: Theme.contentBg)
    }
}

// MARK: - Scènes d'aperçu Zoom Animation & Photologo en situation (Photo sombre / Photo claire / PNG)

struct StudioStageCanvasView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        switch store.stageMode {
        case .zoomAnim:
            zoomAnimationStage
        case .photoDark:
            photologoStage(bgKind: .darkPhoto)
        case .photoLight:
            photologoStage(bgKind: .lightPhoto)
        case .pngTransparent:
            photologoStage(bgKind: .checker)
        case .mail:
            EmptyView()
        }
    }

    private var zoomAnimationStage: some View {
        VStack(spacing: 14) {
            if let img = store.cachedCalligraphyImage {
                GeometryReader { geo in
                    let reveal = store.animOutlookF1 ? 1.0 : store.animProgress
                    ZStack {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(maxWidth: min(480, geo.size.width * 0.86), maxHeight: 150)
                            .mask(alignment: .leading) {
                                Rectangle().frame(width: max(2, geo.size.width * reveal))
                            }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(height: 156)
            }

            if !store.photologo.subtitle.trimmingCharacters(in: .whitespaces).isEmpty {
                Text(store.photologo.subtitle.uppercased())
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(3.0)
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .padding(32)
        .frame(maxWidth: 620)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(store.effectiveIsDarkUI ? Color(hexString: "#151519") : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.sep, lineWidth: 0.6))
        .padding(20)
    }

    private enum PhotoBgKind { case darkPhoto, lightPhoto, checker }

    private func photologoStage(bgKind: PhotoBgKind) -> some View {
        let inkHex: String = {
            switch store.photologo.inkMode {
            case .white: return "#ffffff"
            case .black: return "#141418"
            case .gold: return "#d4af6a"
            case .auto: return bgKind == .darkPhoto ? "#ffffff" : "#141418"
            }
        }()
        let inkColor = Color(hexString: inkHex)
        let alignment: Alignment = {
            switch store.photologo.position {
            case .bottomLeft: return .bottomLeading
            case .center: return .center
            case .bottomRight: return .bottomTrailing
            }
        }()

        return ZStack(alignment: alignment) {
            if bgKind == .darkPhoto {
                LinearGradient(colors: [Color(hexString: "#1b2230"), Color(hexString: "#0f131b"), Color(hexString: "#1d1815")], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else if bgKind == .lightPhoto {
                LinearGradient(colors: [Color(hexString: "#f1ece2"), Color(hexString: "#dcd4c6"), Color(hexString: "#cfc4b2")], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                CheckerboardPatternView()
            }

            VStack(spacing: 6) {
                if store.photologo.ornament == .aperture {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(inkColor.opacity(0.85))
                } else if store.photologo.ornament == .line {
                    Rectangle().fill(inkColor.opacity(0.55)).frame(width: 72, height: 1)
                }

                if let img = store.cachedCalligraphyImage {
                    Image(nsImage: img)
                        .renderingMode(.template)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .foregroundStyle(inkColor)
                        .frame(maxWidth: 260, maxHeight: 74)
                }

                if !store.photologo.subtitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text(store.photologo.subtitle.uppercased())
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(2.8)
                        .foregroundStyle(inkColor.opacity(0.86))
                }
            }
            .padding(store.photologo.ornament == .frame ? 16 : 4)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(store.photologo.ornament == .frame ? inkColor.opacity(0.45) : Color.clear, lineWidth: 1)
            )
            .opacity(store.photologo.opacityPercent / 100.0)
            .padding(24)
        }
        .aspectRatio(16.0 / 10.0, contentMode: .fit)
        .frame(maxWidth: 660)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.sep, lineWidth: 0.6))
        .padding(18)
    }
}

private struct CheckerboardPatternView: View {
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 14
            for y in stride(from: 0, to: size.height, by: step) {
                for x in stride(from: 0, to: size.width, by: step) {
                    let odd = (Int(x / step) + Int(y / step)) % 2 == 1
                    ctx.fill(Path(CGRect(x: x, y: y, width: step, height: step)), with: .color(odd ? Color(hexString: "#c2c2c8") : Color(hexString: "#dddddf")))
                }
            }
        }
    }
}

// MARK: - Barre de lecture d'animation live (avant export GIF)

struct LiveAnimationPlayerBar: View {
    @ObservedObject var store: AppStore

    var body: some View {
        let estKB = Int((13.0 + store.motion.duration * 2.2).rounded())
        HStack(spacing: 8) {
            Button {
                if store.stageMode != .zoomAnim { store.stageMode = .zoomAnim }
                else { store.toggleLiveAnimation() }
            } label: {
                Label(store.animPlaying ? L.t("anim.player.pause") : L.t("anim.player.play"),
                      systemImage: store.animPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .frame(height: 27)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.violet))
            }
            .buttonStyle(.plain)

            Slider(value: Binding(
                get: { store.animProgress },
                set: { v in
                    if store.stageMode != .zoomAnim { store.stageMode = .zoomAnim }
                    store.scrubLiveAnimation(v)
                }
            ), in: 0...1)
            .tint(Theme.violet)

            Text(store.animOutlookF1 ? "F1" : "\(Int((store.animProgress * 100).rounded())) %")
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.accentText)
                .frame(width: 38, alignment: .trailing)

            Button(L.t("anim.player.outlook")) {
                store.toggleOutlookFrame1Preview()
            }
            .buttonStyle(FlatButtonStyle(prominent: store.animOutlookF1, compact: true))

            Text(L.t("anim.player.budget", estKB))
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.ok)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(Capsule().fill(Theme.ok.opacity(0.15)))

            Button(L.t("anim.player.export")) {
                store.exportCalligraphyGIF()
            }
            .buttonStyle(FlatButtonStyle(prominent: true, compact: true))
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .matSurface(radius: 11, fill: Theme.surface)
    }
}

// MARK: - Sous-composants internes autonomes

private struct StudioSegmentedPill<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, pair in
                let active = selection == pair.0
                Button { selection = pair.0 } label: {
                    Text(pair.1)
                        .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Theme.textStrong : Theme.textMuted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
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

private struct StudioOptionGrid<T: Hashable>: View {
    let title: String
    let columns: Int
    let items: [(T, String)]
    @Binding var selection: T

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !title.isEmpty {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: columns), spacing: 5) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, pair in
                    let active = selection == pair.0
                    Button { selection = pair.0 } label: {
                        Text(pair.1)
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? Theme.accentText : Theme.textMuted)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .frame(height: 29)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(active ? Theme.accent.opacity(0.15) : Theme.control))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(active ? Theme.accent.opacity(0.45) : Color.clear, lineWidth: 1))
                            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct StudioSlider: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textMuted)
                Spacer()
                Text(valueText).font(.system(size: 10.5, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.accentText)
            }
            Slider(value: $value, in: range).tint(Theme.accent)
        }
    }
}

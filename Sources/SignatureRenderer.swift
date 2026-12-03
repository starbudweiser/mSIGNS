// mSIGNS — Moteur de rendu HTML inline (22 modèles), assainissement XSS/URL et contrôle qualité Exclaimer.
import Foundation

enum SignatureRenderer {
    // MARK: - Sécurité : échappement HTML & validation stricte des URLs

    static func escapeHTML(_ raw: String) -> String {
        var out = ""
        out.reserveCapacity(raw.count + 8)
        for ch in raw {
            switch ch {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&#39;"
            default: out.append(ch)
            }
        }
        return out
    }

    static func sanitizeHex(_ hex: String) -> String {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet(charactersIn: "0123456789abcdefABCDEF")
        let body = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard body.count == 6, body.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return "#c6362f"
        }
        return "#\(body.lowercased())"
    }

    static func sanitizeURL(_ raw: String, allowMailto: Bool = false) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "#" }
        let lower = s.lowercased()
        if lower.hasPrefix("https://") || lower.hasPrefix("http://") {
            return escapeHTML(s)
        }
        if allowMailto && lower.hasPrefix("mailto:") {
            return escapeHTML(s)
        }
        if lower.contains(":") {
            // Bloque javascript:, data:, vbscript:, file:, etc.
            return "#"
        }
        return escapeHTML("https://\(s)")
    }

    static func initials(of name: String) -> String {
        let parts = name.split(whereSeparator: { $0.isWhitespace })
        let a = parts.first?.first.map(String.init) ?? "M"
        let b = (parts.count > 1 ? parts[1].first : parts.first?.dropFirst().first).map(String.init) ?? "S"
        return (a + b).uppercased()
    }

    // MARK: - Visuels démo intégrés (zéro requête réseau)

    static let demoPhotoDataURI: String = {
        let svg = """
        <svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 200 240'><defs><linearGradient id='bg' x1='0' y1='0' x2='1' y2='1'><stop offset='0%' stop-color='#2b303a'/><stop offset='100%' stop-color='#171a21'/></linearGradient><linearGradient id='coat' x1='0' y1='0' x2='0' y2='1'><stop offset='0%' stop-color='#383e4b'/><stop offset='100%' stop-color='#1e222b'/></linearGradient><linearGradient id='skin' x1='0' y1='0' x2='0' y2='1'><stop offset='0%' stop-color='#e9c8ae'/><stop offset='100%' stop-color='#d4a686'/></linearGradient></defs><rect width='200' height='240' fill='url(#bg)'/><circle cx='155' cy='48' r='76' fill='#ffffff' opacity='.04'/><path d='M24 240 C30 182, 60 166, 100 166 C140 166, 170 182, 176 240 Z' fill='url(#coat)'/><path d='M84 164 L100 198 L116 164 Z' fill='#f2efe9'/><path d='M82 146 L118 146 L114 176 C108 182, 92 182, 86 176 Z' fill='#c99a7b'/><ellipse cx='100' cy='108' rx='34' ry='42' fill='url(#skin)'/><path d='M64 102 C63 68, 82 54, 102 54 C124 54, 138 69, 136 102 C131 86, 121 77, 100 77 C81 77, 71 86, 64 102 Z' fill='#23252c'/><path d='M78 104 Q86 101 92 104 M108 104 Q114 101 122 104' stroke='#3a2f2a' stroke-width='2.4' fill='none' stroke-linecap='round'/><circle cx='86' cy='112' r='2.7' fill='#23252c'/><circle cx='114' cy='112' r='2.7' fill='#23252c'/><rect x='75' y='106' width='21' height='13' rx='5' fill='none' stroke='#18191d' stroke-width='2'/><rect x='104' y='106' width='21' height='13' rx='5' fill='none' stroke='#18191d' stroke-width='2'/><line x1='96' y1='112' x2='104' y2='112' stroke='#18191d' stroke-width='2'/><path d='M90 132 Q100 138 110 132' stroke='#8a5a44' stroke-width='2.2' fill='none' stroke-linecap='round'/></svg>
        """
        return "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()
    }()

    static func demoLogoDataURI(accent: String) -> String {
        let c = sanitizeHex(accent)
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 160'><rect x='18' y='18' width='124' height='124' rx='24' fill='none' stroke='\(c)' stroke-width='10'/><path d='M46 112 L46 48 L80 86 L114 48 L114 112' fill='none' stroke='\(c)' stroke-width='12' stroke-linecap='round' stroke-linejoin='round'/><circle cx='80' cy='46' r='8' fill='\(c)'/></svg>"
        return "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()
    }

    // MARK: - Rendu du bloc signature (HTML inline email)

    static func renderSignatureFragment(
        templateId: String,
        info: SignatureInfo,
        visual: VisualConfig,
        motion: MotionConfig,
        style: StyleConfig,
        customImageDataURI: String?,
        isDarkMail: Bool,
        outlookFrame1: Bool = false,
        calligraphyDataURI: String? = nil,
        calligraphyHeightPx: Int = 54,
        addons: AddonsConfig = AddonsConfig()
    ) -> String {
        let core = renderCoreTemplate(
            templateId: templateId,
            info: info,
            visual: visual,
            motion: motion,
            style: style,
            customImageDataURI: customImageDataURI,
            isDarkMail: isDarkMail,
            outlookFrame1: outlookFrame1,
            calligraphyDataURI: calligraphyDataURI,
            calligraphyHeightPx: calligraphyHeightPx,
            addons: addons
        )
        let mw = max(320, min(640, style.maxWidth))
        let ff = style.font.cssStack
        let ink = isDarkMail ? "#f3f4f6" : "#18181b"
        let muted = isDarkMail ? "#a1a1aa" : "#52525b"
        let border = isDarkMail ? "#32343d" : "#e4e4e7"

        var topParts = ""
        if addons.signoffEnabled, !addons.signoffText.trimmingCharacters(in: .whitespaces).isEmpty {
            topParts += "<div style=\"font-family:Georgia,'Times New Roman',serif;font-style:italic;font-size:14px;color:\(muted);margin-bottom:4px;\">\(escapeHTML(addons.signoffText))</div>"
        }
        // Le modèle Paraphe intègre déjà la calligraphie en point focal (évite le doublon au-dessus)
        if templateId != "design-paraphe", let calURI = calligraphyDataURI, !calURI.isEmpty {
            let h = max(30, min(110, calligraphyHeightPx))
            let alt = escapeHTML(info.name.isEmpty ? "Signature" : info.name)
            topParts += "<div style=\"margin-bottom:8px;\"><img src=\"\(calURI)\" alt=\"\(alt)\" height=\"\(h)\" style=\"display:block;height:\(h)px;width:auto;max-width:100%;border:0;\"></div>"
        }

        var bottomParts = ""
        let validCustomFields = addons.customFields.filter {
            !$0.label.trimmingCharacters(in: .whitespaces).isEmpty || !$0.value.trimmingCharacters(in: .whitespaces).isEmpty
        }
        if !validCustomFields.isEmpty {
            let joined = validCustomFields.map { f in
                let lbl = escapeHTML(f.label)
                let val = escapeHTML(f.value)
                return lbl.isEmpty ? val : "<strong style=\"color:\(ink);\">\(lbl) :</strong> \(val)"
            }.joined(separator: " &nbsp;&middot;&nbsp; ")
            bottomParts += "<div style=\"margin-top:7px;font-family:\(ff);font-size:11px;color:\(muted);\">\(joined)</div>"
        }

        if addons.videoEnabled, !addons.videoText.trimmingCharacters(in: .whitespaces).isEmpty {
            let href = sanitizeURL(addons.videoURL)
            let vBg = isDarkMail ? "rgba(48,176,199,0.18)" : "rgba(14,122,140,0.11)"
            let vFg = isDarkMail ? "#67e8f9" : "#0e7a8c"
            bottomParts += "<div style=\"margin-top:8px;\"><a href=\"\(href)\" style=\"display:inline-block;padding:5px 11px;border-radius:999px;background:\(vBg);color:\(vFg);font-family:\(ff);font-size:11px;font-weight:600;text-decoration:none;\">&#9654; \(escapeHTML(addons.videoText))</a></div>"
        }

        if addons.badgesEnabled {
            let cleanBadges = addons.badgeLabels.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if !cleanBadges.isEmpty {
                let rad: String = {
                    switch addons.socialShape {
                    case .circle: return "999px"
                    case .square: return "2px"
                    case .rounded, .outline: return "6px"
                    }
                }()
                let pills = cleanBadges.map { b in
                    "<span style=\"display:inline-block;margin:0 6px 4px 0;padding:3px 9px;border-radius:\(rad);border:1px solid \(border);background:\(isDarkMail ? "#22242c" : "#faf8f4");color:\(muted);font-family:\(ff);font-size:10px;font-weight:600;\">&#9670; \(escapeHTML(b))</span>"
                }.joined()
                bottomParts += "<div style=\"margin-top:8px;\">\(pills)</div>"
            }
        }

        if addons.greenEnabled {
            let gText = addons.greenText.trimmingCharacters(in: .whitespaces).isEmpty ? L.t("add.green.default") : addons.greenText
            let gCol = isDarkMail ? "#4ade80" : "#276038"
            bottomParts += "<div style=\"margin-top:8px;font-family:\(ff);font-size:10.5px;color:\(gCol);\">&#127807; \(escapeHTML(gText))</div>"
        }

        if topParts.isEmpty && bottomParts.isEmpty { return core }
        return "<div style=\"max-width:\(mw)px;width:100%;\">\(topParts)\(core)\(bottomParts)</div>"
    }

    private static func renderCoreTemplate(
        templateId: String,
        info: SignatureInfo,
        visual: VisualConfig,
        motion: MotionConfig,
        style: StyleConfig,
        customImageDataURI: String?,
        isDarkMail: Bool,
        outlookFrame1: Bool,
        calligraphyDataURI: String?,
        calligraphyHeightPx: Int,
        addons: AddonsConfig
    ) -> String {
        let resolvedId = TemplateCatalog.byId(templateId).id
        let c = sanitizeHex(style.colorHex)
        let mw = max(320, min(640, style.maxWidth))
        let ff = style.font.cssStack
        let pad = style.density.pad
        let ink = isDarkMail ? "#f3f4f6" : "#18181b"
        let muted = isDarkMail ? "#a1a1aa" : "#52525b"
        let subtle = "#71717a"
        let border = isDarkMail ? "#32343d" : "#e4e4e7"
        let cardBg = isDarkMail ? "#22242c" : "#faf8f4"

        let sepStyle: String = {
            switch style.sep {
            case .solid: return "1px solid \(border)"
            case .doubleLine: return "3px double \(c)"
            case .dashed: return "1px dashed \(c)"
            case .accent: return "3px solid \(c)"
            }
        }()

        let animOn = motion.enabled && !outlookFrame1
        let ctaCls = (animOn && motion.ctaPulse) ? " sig-cta-anim" : ""
        let ctaHtml: String = (style.showCta && !info.cta.trimmingCharacters(in: .whitespaces).isEmpty)
            ? "<a href=\"\(sanitizeURL(info.ctaURL))\" class=\"\(ctaCls)\" style=\"display:inline-block;margin-top:9px;padding:6px 12px;border-radius:5px;background:\(c);color:#ffffff;font-size:11.5px;font-weight:600;text-decoration:none;\">\(escapeHTML(info.cta)) &rarr;</a>"
            : ""

        let bannerHtml = buildBannerHTML(info: info, color: c, isDarkMail: isDarkMail, style: style, motion: motion, forceDyn: false, outlookFrame1: outlookFrame1)
        let legalText: String = {
            switch addons.legalPreset {
            case .confid: return L.t("add.legal.text.confid")
            case .rgpd: return L.t("add.legal.text.rgpd")
            case .resp: return L.t("add.legal.text.resp")
            case .custom: return addons.legalCustomText.trimmingCharacters(in: .whitespaces).isEmpty ? L.t("prev.legal.text") : addons.legalCustomText
            }
        }()
        let legalHtml = style.showLegal
            ? "<div style=\"margin-top:10px;padding-top:7px;border-top:1px solid \(border);font-size:10px;line-height:1.4;color:\(subtle);\">\(escapeHTML(legalText))</div>"
            : ""
        let socialHtml = buildSocialHTML(style: style, color: c, center: false, shape: addons.socialShape)
        // Zéro overrideSize bloquant : tous les modèles respectent désormais le curseur Taille (visual.size) !
        let visSize = max(40, min(124, Int(visual.size.rounded())))
        let visHtml = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: nil, forceDarkBg: isDarkMail, allowShimmer: animOn)
        let visDarkHtml = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: nil, forceDarkBg: true, allowShimmer: animOn)
        let visRawSrc = visualImageSource(info: info, visual: visual, style: style, customURI: customImageDataURI)
        let visTransform = visualTransformCSS(visual, extraZoom: 1.0)
        let visFit = visual.type == .logo ? "contain" : "cover"
        let visFilter: String = {
            switch visual.filter {
            case .none: return ""
            case .bw: return "filter:grayscale(100%) contrast(1.08);"
            case .warm: return "filter:sepia(28%) saturate(1.12);"
            case .crisp: return "filter:contrast(1.16) saturate(1.08);"
            }
        }()

        let eName = escapeHTML(info.name)
        let eRole = escapeHTML(info.role)
        let eCompany = escapeHTML(info.company)
        let eEmail = escapeHTML(info.email)
        let ePhone = escapeHTML(info.phone)
        let eWeb = escapeHTML(info.web)
        let eWebHref = sanitizeURL(info.web)
        let fullLocation = [info.address, info.city]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " | ")
        let eCity = escapeHTML(fullLocation)
        let eTagline = escapeHTML(info.tagline)
        let eInitials = escapeHTML(initials(of: info.name))
        let roleCompanyLine = [eRole, eCompany].filter { !$0.isEmpty }.joined(separator: " &middot; ")
        let (firstNameRaw, lastNameRaw) = splitFirstAndLastName(info.name)
        let eFirst = escapeHTML(firstNameRaw)
        let eLast = escapeHTML(lastNameRaw)

        switch resolvedId {

        // =========================================================================
        // 10 MODÈLES CLASSIQUES (Corporate) — tous respectent désormais visual.size
        // =========================================================================

        case "exec-minimal":
            let badge = "<img src=\"\(demoLogoDataURI(accent: c))\" alt=\"\(eCompany)\" width=\"34\" height=\"34\" style=\"display:block;width:34px;height:34px;\">"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                <td valign="top">
                  <div style="font-size:17px;font-weight:700;letter-spacing:-.01em;color:\(ink);">\(eName)</div>
                  <div style="font-size:10.5px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:\(c);margin-top:3px;">\(roleCompanyLine)</div>
                  <div style="border-top:\(sepStyle);margin:\(pad)px 0;"></div>
                  <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                    <td valign="middle" style="font-size:12px;color:\(muted);line-height:1.6;">
                      <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </td>
                    <td valign="middle" align="right" width="44">\(badge)</td>
                  </tr></table>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "finance-matrix":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                <td valign="top">
                  <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                    <td valign="bottom">
                      <div style="font-size:17px;font-weight:700;color:\(ink);">\(eName)</div>
                      <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole)</div>
                    </td>
                    \(eCompany.isEmpty ? "" : "<td valign=\"bottom\" align=\"right\"><span style=\"display:inline-block;padding:4px 10px;border:1.5px solid \(c);font-size:11px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:\(c);\">\(eCompany)</span></td>")
                  </tr></table>
                  <div style="border-top:3px double \(c);margin:\(pad)px 0;"></div>
                  <table cellpadding="0" cellspacing="0" border="0" style="font-size:11.5px;color:\(muted);line-height:1.65;">
                    <tr><td style="padding-right:18px;"><strong style="color:\(c);">T</strong> &nbsp;\(ePhone)</td><td><strong style="color:\(c);">E</strong> &nbsp;<a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a></td></tr>
                    <tr><td style="padding-right:18px;"><strong style="color:\(c);">W</strong> &nbsp;<a href="\(eWebHref)" style="color:\(ink);text-decoration:none;">\(eWeb)</a></td><td><strong style="color:\(c);">L</strong> &nbsp;\(eCity)</td></tr>
                  </table>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "duo-photo-logo":
            let colW = visSize + 18
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td valign="top" align="center" width="\(colW)" style="padding-right:14px;">
                  \(visHtml)
                  \(eCompany.isEmpty ? "" : "<div style=\"margin-top:7px;font-size:9.5px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:\(c);\">\(eCompany)</div>")
                </td>
                <td valign="top" style="border-left:\(sepStyle);padding-left:15px;">
                  <div style="font-size:16px;font-weight:700;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole)</div>
                  <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.6;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a><br>
                    \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a><br>
                    <span style="font-size:11.5px;color:\(subtle);">\(eCity)</span>
                  </div>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "sales-cta":
            let promoBg = isDarkMail ? "\(c)24" : "\(c)12"
            let promoTxt = info.banner.isEmpty ? eTagline : escapeHTML(info.banner)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                <td valign="top">
                  <div style="font-size:16px;font-weight:700;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(muted);margin-top:1px;">\(eRole)\(eCompany.isEmpty ? "" : " &mdash; <strong style=\"color:\(c);\">\(eCompany)</strong>")</div>
                  <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                  <div style="font-size:12px;color:\(muted);line-height:1.55;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                  </div>
                  \(socialHtml)\(ctaHtml)
                  \(promoTxt.isEmpty ? "" : "<div style=\"margin-top:10px;padding:7px 11px;border-radius:6px;background:\(promoBg);border:1px solid \(c)44;font-size:11.5px;color:\(ink);font-weight:500;\">\(promoTxt) &rarr;</div>")
                  \(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "legal-counsel":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <div style="border-top:2px solid \(c);margin-bottom:\(pad - 2)px;"></div>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                  <td valign="top">
                    <div style="font-size:18px;font-weight:700;letter-spacing:.02em;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;font-style:italic;color:\(muted);margin-top:2px;">\(eRole)\(eCompany.isEmpty ? "" : " &mdash; <span style=\"font-style:normal;font-weight:700;color:\(c);\">\(eCompany)</span>")</div>
                    <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.6;">
                      \(eEmail) &nbsp;|&nbsp; \(ePhone) &nbsp;|&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;|&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)\(bannerHtml)
                  </td>
                </tr></table>
                <div style="margin-top:10px;padding-top:7px;border-top:1px solid \(border);font-size:10px;line-height:1.4;color:\(subtle);">\(escapeHTML(L.t("prev.legal.counsel")))</div>
              </td></tr>
            </table>
            """

        case "tech-split":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td valign="top" width="52%" style="padding-right:16px;border-right:\(sepStyle);">
                  <table cellpadding="0" cellspacing="0" border="0"><tr>
                    \(visHtml.isEmpty ? "" : "<td valign=\"middle\" style=\"padding-right:11px;\">\(visHtml)</td>")
                    <td valign="middle">
                      <div style="font-size:15.5px;font-weight:700;color:\(ink);">\(eName)</div>
                      <div style="font-size:11.5px;color:\(c);font-weight:600;margin-top:2px;">\(eCompany)</div>
                    </td>
                  </tr></table>
                  <div style="font-size:11.5px;color:\(muted);margin-top:7px;line-height:1.4;">\(eRole)</div>
                  \(ctaHtml)
                </td>
                <td valign="top" width="48%" style="padding-left:16px;font-size:11.5px;color:\(muted);line-height:1.7;">
                  <div><a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a></div>
                  <div>\(ePhone)</div>
                  <div><a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a></div>
                  <div style="color:\(subtle);">\(eCity)</div>
                  \(socialHtml)
                </td>
              </tr>
            </table>\(bannerHtml)\(legalHtml)
            """

        case "horizontal-bar":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 12)\" style=\"padding-right:10px;\">\(visHtml)</td>")
                  <td valign="middle">
                    <div style="font-size:15px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:11.5px;color:\(muted);">\(eRole)</div>
                  </td>
                  <td valign="middle" align="right" style="font-size:11.5px;font-weight:700;color:\(c);white-space:nowrap;">\(eCompany)</td>
                </tr></table>
                <div style="border-top:\(sepStyle);margin:8px 0;"></div>
                <div style="font-size:11.5px;color:\(muted);">
                  <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                </div>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "advisory-card":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;background:\(cardBg);border:1px solid \(border);border-radius:10px;">
              <tr><td style="padding:\(pad + 2)px \(pad + 4)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                  <td valign="top">
                    <div style="font-size:16.5px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(c);font-weight:600;margin-top:2px;">\(eRole)</div>
                    <div style="font-size:11.5px;color:\(muted);margin-top:2px;">\([eCompany, eCity].filter { !$0.isEmpty }.joined(separator: " &mdash; "))</div>
                    <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                    <div style="font-size:12px;color:\(muted);line-height:1.6;">
                      <strong style="color:\(ink);">\(ePhone)</strong> &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a><br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                    </div>
                    \(socialHtml)\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "executive-reply":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"middle\" style=\"padding-right:12px;\">\(visHtml)</td>")
                <td valign="middle">
                  <div style="font-size:14.5px;color:\(ink);"><strong>\(eName)</strong> <span style="color:\(muted);font-weight:400;">&mdash; \(eRole)\(eCompany.isEmpty ? "" : ", <strong style=\"color:\(c);\">\(eCompany)</strong>")</span></div>
                  <div style="width:36px;height:2px;background:\(c);margin:7px 0;"></div>
                  <div style="font-size:11.5px;color:\(muted);">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                  </div>
                  \(legalHtml)
                </td>
              </tr>
            </table>
            """

        // =========================================================================
        // 12 MODÈLES DESIGN D'AUTEUR (concepts originaux haute tenue)
        // =========================================================================

        case "design-filmstrip":
            let sprocket = ImageProcessor.filmSprocketsPNGDataURI
            let socAmber = buildCircleSocials(style: style, bgHex: c, fgHex: "#141416", vertical: false)
            let tcCls = animOn ? " sig-rec-blink" : ""
            let darkBgCss = "background-color:#111113;color-scheme:only light;-apple-color-filter:none;"
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" bgcolor="#111113" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;max-width:\(mw)px;width:100%;\(darkBgCss)color:#f4f4f5;border-collapse:collapse;border-radius:4px;overflow:hidden;">
              <tr><td colspan="2" bgcolor="#111113" height="14" style="height:14px;max-height:14px;line-height:0;font-size:0;\(darkBgCss)"><img src="\(sprocket)" alt="" width="\(mw)" height="14" style="display:block;width:100%;height:14px;max-height:14px;border:0;"></td></tr>
              <tr>
                \(visDarkHtml.isEmpty ? "" : "<td valign=\"middle\" bgcolor=\"#111113\" width=\"\(visSize + 24)\" style=\"\(darkBgCss)padding:12px 0 10px 14px;\">\(visDarkHtml)</td>")
                <td valign="middle" bgcolor="#111113" style="\(darkBgCss)padding:12px 16px 10px 14px;">
                  <div style="font-size:17px;font-weight:700;letter-spacing:.11em;text-transform:uppercase;color:#ffffff;">\(eName)</div>
                  <div style="font-size:10px;font-weight:700;letter-spacing:.16em;text-transform:uppercase;color:\(c);margin-top:3px;">\(eRole)</div>
                  <div style="margin-top:8px;font-size:11px;color:#e4e4e7;line-height:1.65;">
                    \(ePhone.isEmpty ? "" : "<div><strong style=\"color:\(c);font-family:Menlo,monospace;\">M</strong> &nbsp;\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><strong style=\"color:\(c);font-family:Menlo,monospace;\">E</strong> &nbsp;<a href=\"mailto:\(eEmail)\" style=\"color:#ffffff;text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><strong style=\"color:\(c);font-family:Menlo,monospace;\">W</strong> &nbsp;<a href=\"\(eWebHref)\" style=\"color:#ffffff;text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div><strong style=\"color:\(c);font-family:Menlo,monospace;\">A</strong> &nbsp;\(eCity)</div>")
                  </div>
                </td>
              </tr>
              <tr>
                <td colspan="2" bgcolor="#111113" style="\(darkBgCss)padding:4px 14px 8px;">
                  <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                    <td valign="middle" style="font-family:Menlo,Consolas,monospace;font-size:10px;letter-spacing:.08em;color:\(c);">
                      <span class="\(tcCls)">&#9654;</span> 00:12:06:24 &nbsp;&nbsp; 24 fps &nbsp;&nbsp; REEL 01
                    </td>
                    <td valign="middle" align="right">\(socAmber)</td>
                  </tr></table>
                </td>
              </tr>
              <tr><td colspan="2" bgcolor="#111113" style="height:14px;line-height:0;\(darkBgCss)"><img src="\(sprocket)" alt="" width="\(mw)" height="14" style="display:block;width:100%;height:14px;"></td></tr>
            </table>\(ctaHtml)\(bannerHtml)\(legalHtml)
            """

        case "design-viewfinder":
            let vfInk = isDarkMail ? "#f3f4f6" : "#18181b"
            let vfCorner = isDarkMail ? "#d4d4d8" : "#18181b"
            let vfMuted = isDarkMail ? "#a1a1aa" : "#52525b"
            let socVert = buildCircleSocials(style: style, bgHex: isDarkMail ? "#f3f4f6" : "#18181b", fgHex: isDarkMail ? "#18181b" : "#ffffff", vertical: true)
            let recCls = animOn ? " sig-rec-blink" : ""
            let vfBoxH = visual.shape == .portrait ? Int((Double(visSize) * 1.2).rounded()) : visSize
            let vfFrame: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 24)" style="padding-right:16px;">
              <table cellpadding="0" cellspacing="0" border="0" style="border-collapse:collapse;">
                <tr>
                  <td width="10" height="10" style="border-top:2px solid \(vfCorner);border-left:2px solid \(vfCorner);font-size:1px;line-height:1px;">&nbsp;</td>
                  <td style="font-size:1px;line-height:1px;">&nbsp;</td>
                  <td width="10" height="10" style="border-top:2px solid \(vfCorner);border-right:2px solid \(vfCorner);font-size:1px;line-height:1px;">&nbsp;</td>
                </tr>
                <tr>
                  <td></td>
                  <td style="padding:2px;position:relative;">
                    <div style="position:relative;width:\(visSize)px;height:\(vfBoxH)px;overflow:hidden;">
                      <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(vfBoxH)" style="display:block;width:\(visSize)px;height:\(vfBoxH)px;object-fit:\(visFit);\(visTransform)\(visFilter)border:1.5px solid \(c);box-sizing:border-box;">
                      <div style="position:absolute;top:4px;left:4px;background:\(c);color:#ffffff;font-family:Menlo,monospace;font-size:8px;font-weight:700;padding:1px 4px;border-radius:2px;line-height:1.2;"><span class="\(recCls)">&#9679;</span> REC</div>
                    </div>
                  </td>
                  <td></td>
                </tr>
                <tr>
                  <td width="10" height="10" style="border-bottom:2px solid \(vfCorner);border-left:2px solid \(vfCorner);font-size:1px;line-height:1px;">&nbsp;</td>
                  <td style="font-size:1px;line-height:1px;">&nbsp;</td>
                  <td width="10" height="10" style="border-bottom:2px solid \(vfCorner);border-right:2px solid \(vfCorner);font-size:1px;line-height:1px;">&nbsp;</td>
                </tr>
              </table>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(vfInk);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(vfFrame)
                <td valign="middle">
                  <div style="font-size:17.5px;font-weight:700;letter-spacing:-.01em;color:\(vfInk);">\(eName)</div>
                  <div style="font-size:11.5px;font-weight:600;color:\(c);margin-top:2px;">\(eRole)</div>
                  <div style="margin-top:7px;font-size:11.5px;color:\(vfMuted);line-height:1.6;">
                    \(ePhone.isEmpty ? "" : "<div>\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><a href=\"mailto:\(eEmail)\" style=\"color:\(vfInk);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><a href=\"\(eWebHref)\" style=\"color:\(vfInk);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div>\(eCity)</div>")
                  </div>
                  <div style="margin-top:9px;font-family:Menlo,Consolas,monospace;font-size:9.5px;letter-spacing:.08em;color:#9ca3af;">f/2.8 &nbsp;&nbsp; 1/50 &nbsp;&nbsp; ISO 400 &nbsp;&nbsp; 35 mm</div>
                  \(ctaHtml)\(bannerHtml)
                </td>
                \(socVert.isEmpty ? "" : "<td valign=\"middle\" align=\"right\" width=\"30\" style=\"padding-left:10px;\">\(socVert)</td>")
              </tr>
            </table>\(legalHtml)
            """

        case "design-magazine-cover":
            let socDark = buildCircleSocials(style: style, bgHex: isDarkMail ? "#f3f4f6" : "#18181b", fgHex: isDarkMail ? "#18181b" : "#ffffff", vertical: false)
            let magPicH = Int((Double(visSize) * 1.18).rounded())
            let magPic: String = visual.type == .none ? "" : """
            <td valign="top" width="\(visSize + 18)" style="padding-right:15px;">
              <div style="width:\(visSize)px;height:\(magPicH)px;border:2px solid \(c);border-radius:4px;overflow:hidden;background:#f4f4f5;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(magPicH)" style="display:block;width:\(visSize)px;height:\(magPicH)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td style="padding-bottom:6px;">
                <div style="font-size:32px;font-weight:400;letter-spacing:.12em;text-transform:uppercase;color:\(ink);line-height:1.05;">\(eLast)</div>
              </td></tr>
              <tr><td style="border-top:1.5px solid \(ink);border-bottom:1px solid \(ink);padding:4px 0;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  <td style="font-family:-apple-system,sans-serif;font-size:10px;font-weight:700;letter-spacing:.16em;text-transform:uppercase;color:\(ink);">\(eFirst)</td>
                  <td align="right" style="font-family:Menlo,monospace;font-size:10px;font-weight:700;letter-spacing:.1em;color:\(c);">N&deg; 01</td>
                </tr></table>
              </td></tr>
              <tr><td style="padding-top:11px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(magPic)
                  <td valign="top">
                    <div style="font-size:15px;font-weight:400;color:\(c);margin-bottom:7px;">\(eRole)</div>
                    <div style="font-family:-apple-system,sans-serif;font-size:11.5px;color:\(muted);line-height:1.68;">
                      \(ePhone.isEmpty ? "" : "<div><strong style=\"color:\(ink);\">M</strong> &nbsp;\(ePhone)</div>")
                      \(eEmail.isEmpty ? "" : "<div><strong style=\"color:\(ink);\">E</strong> &nbsp;<a href=\"mailto:\(eEmail)\" style=\"color:\(ink);text-decoration:none;\">\(eEmail)</a></div>")
                      \(eWeb.isEmpty ? "" : "<div><strong style=\"color:\(ink);\">W</strong> &nbsp;<a href=\"\(eWebHref)\" style=\"color:\(ink);text-decoration:none;\">\(eWeb)</a></div>")
                      \(eCity.isEmpty ? "" : "<div><strong style=\"color:\(ink);\">A</strong> &nbsp;\(eCity)</div>")
                    </div>
                    <div style="margin-top:8px;">\(socDark)</div>
                    \(ctaHtml)\(bannerHtml)
                  </td>
                </tr></table>
              </td></tr>
            </table>\(legalHtml)
            """

        case "design-ticket":
            let paperBg = isDarkMail ? "#23211e" : "#f5ede0"
            let paperInk = isDarkMail ? "#f5efe6" : "#2d241c"
            let paperMut = isDarkMail ? "#c4b6a4" : "#5c4d3e"
            let barcode = ImageProcessor.ticketBarcodePNGDataURI
            let socWhite = buildCircleSocials(style: style, bgHex: "#ffffff", fgHex: c, vertical: false)
            let paperCss = "background-color:\(paperBg);color-scheme:only light;-apple-color-filter:none;"
            let stubCss = "background-color:\(c);color-scheme:only light;-apple-color-filter:none;"
            let ticketAvatar: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 14)" style="padding-right:12px;">
              <div style="width:\(visSize)px;height:\(visSize)px;border-radius:999px;border:2px solid \(c);overflow:hidden;background:#ffffff;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(visSize)" style="display:block;width:\(visSize)px;height:\(visSize)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" style="font-family:Menlo,Consolas,monospace;max-width:\(mw)px;width:100%;border-collapse:separate;border-spacing:0;border-radius:10px;overflow:hidden;color-scheme:only light;-apple-color-filter:none;">
              <tr>
                <td valign="middle" bgcolor="\(paperBg)" style="\(paperCss)color:\(paperInk);padding:14px 16px;border-right:2px dashed \(isDarkMail ? "#131316" : "#ffffff");">
                  <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                    \(ticketAvatar)
                    <td valign="middle">
                      <div style="font-family:Georgia,'Times New Roman',serif;font-size:16.5px;font-weight:700;color:\(paperInk);">\(eName)</div>
                      <div style="font-family:-apple-system,sans-serif;font-size:9.5px;font-weight:700;letter-spacing:.12em;text-transform:uppercase;color:\(c);margin-top:3px;">\(eRole)</div>
                    </td>
                  </tr></table>
                  <div style="margin-top:10px;font-size:10.5px;color:\(paperMut);line-height:1.7;">
                    \(ePhone.isEmpty ? "" : "<div><strong style=\"color:\(c);\">M</strong> &nbsp;\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><strong style=\"color:\(c);\">E</strong> &nbsp;<a href=\"mailto:\(eEmail)\" style=\"color:\(paperInk);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><strong style=\"color:\(c);\">W</strong> &nbsp;<a href=\"\(eWebHref)\" style=\"color:\(paperInk);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div><strong style=\"color:\(c);\">A</strong> &nbsp;\(eCity)</div>")
                  </div>
                </td>
                <td valign="middle" align="center" width="126" bgcolor="\(c)" style="\(stubCss)color:#ffffff;padding:14px 12px;">
                  <div style="font-family:Georgia,serif;font-size:20px;font-weight:800;letter-spacing:.08em;color:#ffffff;">\(eInitials)</div>
                  <div style="margin:10px 0;"><img src="\(barcode)" alt="" width="88" height="34" style="display:block;margin:0 auto;border:0;"></div>
                  <div>\(socWhite)</div>
                </td>
              </tr>
            </table>\(ctaHtml)\(bannerHtml)\(legalHtml)
            """

        case "design-clapperboard":
            let stripesPNG = ImageProcessor.clapStripesPNGDataURI
            let socGold = buildCircleSocials(style: style, bgHex: c, fgHex: "#15161a", vertical: false)
            let clapBg = "background-color:#18191d;color-scheme:only light;-apple-color-filter:none;"
            let clapPic: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 14)" style="padding-right:12px;">
              <div style="width:\(visSize)px;height:\(visSize)px;border-radius:6px;border:2px solid \(c);overflow:hidden;background:#ffffff;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(visSize)" style="display:block;width:\(visSize)px;height:\(visSize)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" bgcolor="#18191d" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;max-width:\(mw)px;width:100%;\(clapBg)color:#f4f4f5;border-radius:8px;overflow:hidden;border-collapse:collapse;">
              <tr><td bgcolor="#18191d" height="16" style="height:16px;max-height:16px;line-height:0;font-size:0;\(clapBg)"><img src="\(stripesPNG)" alt="" width="\(mw)" height="16" style="display:block;width:100%;height:16px;max-height:16px;border:0;"></td></tr>
              <tr><td bgcolor="#18191d" style="\(clapBg)padding:13px 15px 10px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(clapPic)
                  <td valign="middle">
                    <div style="font-size:17px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:#ffffff;">\(eName)</div>
                    <div style="font-size:11.5px;font-weight:600;color:\(c);margin-top:3px;">\(eRole)</div>
                  </td>
                  <td valign="middle" align="right">\(socGold)</td>
                </tr></table>
              </td></tr>
              <tr><td bgcolor="#18191d" style="\(clapBg)padding:0 15px 10px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%" style="border-top:1px solid #3f3f46;border-bottom:1px solid #3f3f46;border-collapse:collapse;font-family:Menlo,monospace;">
                  <tr>
                    <td width="34%" style="padding:5px 8px 6px 0;border-right:1px solid #3f3f46;">
                      <div style="font-size:8px;letter-spacing:.12em;color:#71717a;">PROD.</div>
                      <div style="font-size:11px;font-weight:700;color:#ffffff;margin-top:2px;">\(eCompany.isEmpty ? "STUDIO" : eCompany)</div>
                    </td>
                    <td width="33%" style="padding:5px 8px 6px;border-right:1px solid #3f3f46;">
                      <div style="font-size:8px;letter-spacing:.12em;color:#71717a;">ROLL</div>
                      <div style="font-size:11px;font-weight:700;color:#ffffff;margin-top:2px;">A 001</div>
                    </td>
                    <td width="33%" style="padding:5px 0 6px 8px;">
                      <div style="font-size:8px;letter-spacing:.12em;color:#71717a;">TAKE</div>
                      <div style="font-size:11px;font-weight:700;color:\(c);margin-top:2px;">01</div>
                    </td>
                  </tr>
                </table>
              </td></tr>
              <tr><td bgcolor="#18191d" style="\(clapBg)padding:0 15px 12px;font-size:11px;color:#d4d4d8;line-height:1.55;">
                \(ePhone) &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:#ffffff;text-decoration:none;">\(eEmail)</a><br>
                <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
              </td></tr>
            </table>\(ctaHtml)\(bannerHtml)\(legalHtml)
            """

        case "design-contact-sheet":
            let frameSz = max(44, min(116, visSize))
            let socDark = buildCircleSocials(style: style, bgHex: isDarkMail ? "#f3f4f6" : "#18181b", fgHex: isDarkMail ? "#18181b" : "#ffffff", vertical: false)
            let stripHtml: String = visual.type == .none ? "" : """
            <div style="display:inline-block;background:#16171b;padding:5px 6px;border-radius:5px;margin-bottom:10px;">
              <table cellpadding="0" cellspacing="0" border="0" style="border-collapse:separate;border-spacing:5px 0;"><tr>
                <td>
                  <div style="width:\(frameSz)px;height:\(frameSz)px;border:2px solid \(c);border-radius:4px;overflow:hidden;background:#ffffff;">
                    <img src="\(visRawSrc)" alt="\(eName)" width="\(frameSz)" height="\(frameSz)" style="display:block;width:\(frameSz)px;height:\(frameSz)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
                  </div>
                </td>
                <td>
                  <div style="width:\(frameSz)px;height:\(frameSz)px;border:1px solid #3f3f46;border-radius:4px;overflow:hidden;background:#ffffff;">
                    <img src="\(visRawSrc)" alt="\(eName)" width="\(frameSz)" height="\(frameSz)" style="display:block;width:\(frameSz)px;height:\(frameSz)px;object-fit:\(visFit);\(visualTransformCSS(visual, extraZoom: 1.18))filter:grayscale(100%) contrast(1.1);">
                  </div>
                </td>
                <td>
                  <div style="width:\(frameSz)px;height:\(frameSz)px;border:1px solid #3f3f46;border-radius:4px;overflow:hidden;background:#ffffff;">
                    <img src="\(visRawSrc)" alt="\(eName)" width="\(frameSz)" height="\(frameSz)" style="display:block;width:\(frameSz)px;height:\(frameSz)px;object-fit:\(visFit);\(visualTransformCSS(visual, extraZoom: 1.44))\(visFilter)">
                  </div>
                </td>
              </tr></table>
            </div>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                \(stripHtml)
                <div style="font-size:17.5px;font-weight:800;letter-spacing:.02em;text-transform:uppercase;color:\(ink);">\(eName)</div>
                <div style="font-size:12px;font-weight:600;color:\(c);margin-top:2px;">\(eRole)</div>
                <table cellpadding="0" cellspacing="0" border="0" width="100%" style="margin-top:7px;"><tr>
                  <td valign="bottom" style="font-size:11.5px;color:\(muted);line-height:1.55;">
                    \(ePhone) &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a><br>
                    <a href="\(eWebHref)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                  </td>
                  <td valign="bottom" align="right" style="padding-left:10px;">\(socDark)</td>
                </tr></table>
                \(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "design-polaroid":
            let socBlue = buildCircleSocials(style: style, bgHex: c, fgHex: "#ffffff", vertical: false)
            let polCard: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 36)" style="padding:10px 20px 10px 6px;">
              <div style="position:relative;display:inline-block;background:#ffffff;padding:6px 6px 20px 6px;box-shadow:0 6px 18px rgba(0,0,0,.18);border:1px solid rgba(0,0,0,.08);transform:rotate(-3deg);">
                <div style="position:absolute;top:-7px;left:50%;margin-left:-18px;width:36px;height:13px;background:\(c)44;border-radius:2px;"></div>
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(visSize)" style="display:block;width:\(visSize)px;height:\(visSize)px;object-fit:\(visFit);\(visTransform)\(visFilter)border:1.5px solid \(c);">
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(polCard)
                <td valign="middle">
                  <div style="font-family:'Bradley Hand','Snell Roundhand','Apple Chancery',Georgia,cursive;font-size:22px;font-weight:400;color:\(ink);line-height:1.15;">\(eName)</div>
                  <div style="font-size:12px;font-weight:700;color:\(c);margin-top:3px;">\(eRole)</div>
                  <div style="margin-top:8px;font-size:11.5px;color:\(muted);line-height:1.62;">
                    \(ePhone.isEmpty ? "" : "<div>\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><a href=\"mailto:\(eEmail)\" style=\"color:\(ink);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><a href=\"\(eWebHref)\" style=\"color:\(ink);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div>\(eCity)</div>")
                  </div>
                  <div style="margin-top:9px;">\(socBlue)</div>
                  \(ctaHtml)\(bannerHtml)
                </td>
              </tr>
            </table>\(legalHtml)
            """

        case "design-swiss-poster":
            let inChars = Array(initials(of: info.name))
            let c1 = escapeHTML(inChars.first.map(String.init) ?? "M")
            let c2 = escapeHTML((inChars.count > 1 ? inChars[1] : "S").description)
            let swPicH = Int((Double(visSize) * 1.18).rounded())
            let swPic: String = visual.type == .none ? "" : """
            <td valign="top" width="\(visSize + 14)" style="padding:0 14px 0 0;">
              <div style="width:\(visSize)px;height:\(swPicH)px;border:1.5px solid \(c);overflow:hidden;background:#f4f4f5;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(swPicH)" style="display:block;width:\(visSize)px;height:\(swPicH)px;object-fit:\(visFit);\(visTransform)filter:grayscale(100%) contrast(1.16);">
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;color:\(ink);max-width:\(mw)px;width:100%;border-top:2.5px solid \(ink);border-collapse:collapse;">
              <tr>
                <td valign="middle" align="center" width="60" style="background:\(c);color:#ffffff;padding:10px 8px;">
                  <div style="font-size:32px;font-weight:900;line-height:.96;letter-spacing:-.02em;">\(c1)<br>\(c2)</div>
                </td>
                \(swPic)
                <td valign="middle" style="padding:8px 0 8px 6px;">
                  <div style="font-size:18px;font-weight:800;letter-spacing:-.01em;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;font-weight:700;color:\(c);margin-top:2px;">\(eRole)</div>
                  <div style="border-top:1px solid \(ink);margin:8px 0;"></div>
                  <div style="font-size:11.5px;color:\(muted);line-height:1.6;">
                    \(ePhone.isEmpty ? "" : "<div>\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><a href=\"mailto:\(eEmail)\" style=\"color:\(ink);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><a href=\"\(eWebHref)\" style=\"color:\(ink);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div>\(eCity)</div>")
                  </div>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)
                </td>
              </tr>
            </table>\(legalHtml)
            """

        case "design-geometric":
            let geoBg = isDarkMail ? "#1d1f26" : "#faf6ee"
            let socVert = buildCircleSocials(style: style, bgHex: c, fgHex: "#ffffff", vertical: true)
            let archH = Int((Double(visSize) * 1.18).rounded())
            let geoArch: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 36)" style="padding:12px 14px 12px 18px;">
              <div style="position:relative;width:\(visSize + 14)px;height:\(archH + 10)px;">
                <div style="position:absolute;top:0;left:0;width:\(max(30, Int(Double(visSize)*0.56)))px;height:\(max(30, Int(Double(visSize)*0.56)))px;border-radius:999px;background:#f5c518;"></div>
                <div style="position:absolute;top:8px;left:10px;width:\(visSize)px;height:\(archH)px;border-radius:999px 999px 0 0;border:2px solid \(c);overflow:hidden;background:#ffffff;">
                  <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(archH)" style="display:block;width:\(visSize)px;height:\(archH)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
                </div>
                <div style="position:absolute;bottom:0;right:0;width:0;height:0;border-left:20px solid transparent;border-right:20px solid transparent;border-bottom:34px solid #ef4444;"></div>
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;background:\(geoBg);border-radius:10px;border-collapse:collapse;">
              <tr>
                \(geoArch)
                <td valign="middle" style="padding:14px 10px;">
                  <div style="font-size:17.5px;font-weight:700;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;font-weight:700;color:\(c);margin-top:2px;">\(eRole)</div>
                  <div style="margin-top:8px;font-size:11.5px;color:\(muted);line-height:1.62;">
                    \(ePhone.isEmpty ? "" : "<div>\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><a href=\"mailto:\(eEmail)\" style=\"color:\(ink);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><a href=\"\(eWebHref)\" style=\"color:\(ink);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div>\(eCity)</div>")
                  </div>
                  \(ctaHtml)\(bannerHtml)
                </td>
                \(socVert.isEmpty ? "" : "<td valign=\"middle\" align=\"right\" width=\"36\" style=\"padding:12px 14px 12px 4px;\">\(socVert)</td>")
              </tr>
            </table>\(legalHtml)
            """

        case "design-monogram":
            let monoBg = isDarkMail ? "#1b1a17" : "#fdfbf6"
            let monoInk = isDarkMail ? "#f3efe6" : "#27221b"
            let monoMut = isDarkMail ? "#b5aa98" : "#5e5344"
            let gold = c
            let monoPicH = Int((Double(visSize) * 1.15).rounded())
            let monoPic: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 18)" style="padding-right:16px;border-right:1px solid \(gold)88;">
              <div style="width:\(visSize)px;height:\(monoPicH)px;border-radius:999px 999px 4px 4px;border:1.5px solid \(gold);overflow:hidden;background:#ffffff;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(monoPicH)" style="display:block;width:\(visSize)px;height:\(monoPicH)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;color:\(monoInk);max-width:\(mw)px;width:100%;background:\(monoBg);border:1px solid \(gold);padding:3px;border-collapse:separate;">
              <tr><td style="border:1px solid \(gold)99;padding:16px 20px;">
                <div style="text-align:center;">
                  <div style="font-size:26px;font-style:italic;letter-spacing:.08em;color:\(gold);line-height:1;">\(eInitials)</div>
                  <div style="font-size:17px;letter-spacing:.14em;text-transform:uppercase;color:\(monoInk);margin-top:8px;">\(eName)</div>
                  <div style="font-size:12px;font-style:italic;color:\(gold);margin-top:4px;">\(eRole)</div>
                </div>
                <table cellpadding="0" cellspacing="0" border="0" align="center" style="margin:14px auto 0;border-collapse:collapse;"><tr>
                  \(monoPic)
                  <td valign="middle" style="padding-left:16px;font-size:11.5px;color:\(monoMut);line-height:1.7;">
                    \(ePhone.isEmpty ? "" : "<div>\(ePhone)</div>")
                    \(eEmail.isEmpty ? "" : "<div><a href=\"mailto:\(eEmail)\" style=\"color:\(monoInk);text-decoration:none;\">\(eEmail)</a></div>")
                    \(eWeb.isEmpty ? "" : "<div><a href=\"\(eWebHref)\" style=\"color:\(gold);text-decoration:none;\">\(eWeb)</a></div>")
                    \(eCity.isEmpty ? "" : "<div>\(eCity)</div>")
                  </td>
                </tr></table>
                \(buildSocialHTML(style: style, color: gold, center: true, shape: addons.socialShape))\(ctaHtml)\(bannerHtml)
              </td></tr>
            </table>\(legalHtml)
            """

        case "design-paraphe":
            let heroSignature: String = {
                if let calURI = calligraphyDataURI, !calURI.isEmpty {
                    let h = max(44, min(110, calligraphyHeightPx))
                    return "<img src=\"\(calURI)\" alt=\"\(eName)\" height=\"\(h)\" style=\"display:block;height:\(h)px;width:auto;max-width:100%;border:0;\">"
                }
                return """
                <div style="font-family:'Snell Roundhand','Apple Chancery','Brush Script MT',Georgia,cursive;font-size:34px;font-weight:400;color:\(c);line-height:1.12;letter-spacing:.01em;">\(eName)</div>
                <div style="margin-top:2px;">\(buildParapheFlourishSVG(color: c, animated: animOn, duration: motion.duration, loop: motion.loopInfinite))</div>
                """
            }()
            let roundPic: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 14)" style="padding-right:13px;">
              <div style="width:\(visSize)px;height:\(visSize)px;border-radius:999px;border:2px solid \(c);overflow:hidden;background:#ffffff;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(visSize)" style="display:block;width:\(visSize)px;height:\(visSize)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td style="padding-bottom:10px;">\(heroSignature)</td></tr>
              <tr><td>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(roundPic)
                  <td valign="middle">
                    <div style="font-size:12.5px;font-weight:700;color:\(ink);">\(eRole)\(eCompany.isEmpty ? "" : " &middot; <span style=\"color:\(c);\">\(eCompany)</span>")</div>
                    <div style="font-size:11.5px;color:\(muted);line-height:1.62;margin-top:3px;">
                      \(ePhone) &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a><br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)\(bannerHtml)
                  </td>
                </tr></table>
              </td></tr>
            </table>\(legalHtml)
            """

        case "design-terminal":
            let termBg = "background-color:#0f172a;color-scheme:only light;-apple-color-filter:none;"
            let termBar = "background-color:#1e293b;color-scheme:only light;-apple-color-filter:none;"
            let termPic: String = visual.type == .none ? "" : """
            <td valign="middle" width="\(visSize + 18)" style="padding-right:16px;">
              <div style="width:\(visSize)px;height:\(visSize)px;border-radius:10px;border:2px solid \(c);overflow:hidden;background:#0f172a;">
                <img src="\(visRawSrc)" alt="\(eName)" width="\(visSize)" height="\(visSize)" style="display:block;width:\(visSize)px;height:\(visSize)px;object-fit:\(visFit);\(visTransform)\(visFilter)">
              </div>
            </td>
            """
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" bgcolor="#0f172a" style="font-family:'SF Mono',Menlo,Consolas,'Courier New',monospace;max-width:\(mw)px;width:100%;\(termBg)color:#e2e8f0;border-radius:10px;overflow:hidden;border:1px solid #1e293b;border-collapse:collapse;">
              <tr><td bgcolor="#1e293b" style="\(termBar)padding:7px 12px;line-height:1;">
                <span style="display:inline-block;width:9px;height:9px;border-radius:50%;background:#ff5f56;margin-right:5px;"></span>
                <span style="display:inline-block;width:9px;height:9px;border-radius:50%;background:#ffbd2e;margin-right:5px;"></span>
                <span style="display:inline-block;width:9px;height:9px;border-radius:50%;background:#27c93f;"></span>
              </td></tr>
              <tr><td bgcolor="#0f172a" style="\(termBg)padding:14px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(termPic)
                  <td valign="middle">
                    <div style="font-size:10.5px;color:\(c);">$ whoami</div>
                    <div style="font-size:17px;font-weight:700;color:#ffffff;margin-top:2px;">\(eName)</div>
                    <div style="font-size:11.5px;color:\(c);margin-top:2px;">\(eRole)</div>
                    <div style="margin-top:8px;font-size:11px;color:#cbd5e1;line-height:1.68;">
                      \(ePhone.isEmpty ? "" : "<div><strong style=\"color:\(c);\">M</strong> &nbsp;\(ePhone)</div>")
                      \(eEmail.isEmpty ? "" : "<div><strong style=\"color:\(c);\">E</strong> &nbsp;<a href=\"mailto:\(eEmail)\" style=\"color:#ffffff;text-decoration:none;\">\(eEmail)</a></div>")
                      \(eWeb.isEmpty ? "" : "<div><strong style=\"color:\(c);\">W</strong> &nbsp;<a href=\"\(eWebHref)\" style=\"color:#ffffff;text-decoration:none;\">\(eWeb)</a></div>")
                      \(eCity.isEmpty ? "" : "<div><strong style=\"color:\(c);\">A</strong> &nbsp;\(eCity)</div>")
                    </div>
                    \(buildCircleSocials(style: style, bgHex: c, fgHex: "#0f172a", vertical: false))
                  </td>
                </tr></table>
              </td></tr>
            </table>\(ctaHtml)\(bannerHtml)\(legalHtml)
            """

        // =========================================================================
        // 8 MODÈLES MÉTIERS D'AUTEUR (.trades) — tous respectent visual.size
        // =========================================================================

        case "pro-realestate":
            let bg = isDarkMail ? "#161920" : "#fdfbf7"
            let rInk = isDarkMail ? "#f4f4f5" : "#182230"
            let rMut = isDarkMail ? "#9ca3af" : "#566070"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;max-width:\(mw)px;width:100%;background:\(bg);color:\(rInk);border:1px solid \(c);border-radius:4px;border-collapse:collapse;">
              <tr><td style="padding:14px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 18)\" style=\"padding-right:15px;\">\(visHtml)</td>")
                  <td valign="middle">
                    <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                      <td>
                        \(eCompany.isEmpty ? "" : "<div style=\"font-family:-apple-system,sans-serif;font-size:10px;font-weight:700;letter-spacing:.18em;text-transform:uppercase;color:\(c);\">\(eCompany)</div>")
                        <div style="font-size:18px;font-weight:700;color:\(rInk);margin-top:2px;">\(eName)</div>
                        <div style="font-size:12px;font-style:italic;color:\(rMut);">\(eRole)</div>
                      </td>
                      <td align="right" valign="top" width="34"><img src="\(tradeIconSVGURI("key", color: c))" alt="" width="28" height="28" style="display:block;"></td>
                    </tr></table>
                    <div style="border-top:1px solid \(c)55;margin:8px 0;"></div>
                    <div style="font-family:-apple-system,sans-serif;font-size:11.5px;color:\(rMut);line-height:1.6;">
                      <strong style="color:\(rInk);">\(ePhone)</strong> &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:\(rInk);text-decoration:none;">\(eEmail)</a><br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "pro-chef":
            let bg = isDarkMail ? "#1a1715" : "#fbf7ef"
            let cInk = isDarkMail ? "#f5efe6" : "#261e1a"
            let cMut = isDarkMail ? "#b5a898" : "#6b5c52"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;max-width:\(mw)px;width:100%;background:\(bg);color:\(cInk);border:3px double \(c);border-collapse:collapse;">
              <tr><td style="padding:14px 18px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 18)\" style=\"padding-right:16px;\">\(visHtml)</td>")
                  <td valign="middle">
                    <table cellpadding="0" cellspacing="0" border="0"><tr>
                      <td valign="middle" style="padding-right:7px;"><img src="\(tradeIconSVGURI("toque", color: c))" alt="" width="22" height="22" style="display:block;"></td>
                      <td valign="middle" style="font-family:-apple-system,sans-serif;font-size:9.5px;font-weight:700;letter-spacing:.18em;text-transform:uppercase;color:\(c);">\(eCompany.isEmpty ? "TABLE D'AUTEUR" : eCompany)</td>
                    </tr></table>
                    <div style="font-size:19px;font-weight:700;color:\(cInk);margin-top:4px;">\(eName)</div>
                    <div style="font-size:12px;font-style:italic;color:\(cMut);">\(eRole)</div>
                    <div style="border-top:1px solid \(c)44;margin:8px 0;"></div>
                    <div style="font-family:-apple-system,sans-serif;font-size:11.5px;color:\(cMut);line-height:1.6;">
                      <a href="mailto:\(eEmail)" style="color:\(cInk);text-decoration:none;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "pro-automotive":
            let autoBg = "background-color:#121318;color-scheme:only light;-apple-color-filter:none;"
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" bgcolor="#121318" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;max-width:\(mw)px;width:100%;\(autoBg)color:#f4f4f5;border-radius:10px;overflow:hidden;border-left:5px solid \(c);border-collapse:collapse;">
              <tr><td bgcolor="#121318" style="\(autoBg)padding:14px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visDarkHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 16)\" style=\"padding-right:14px;\">\(visDarkHtml)</td>")
                  <td valign="middle">
                    <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                      <td>
                        <div style="font-size:10px;font-weight:800;letter-spacing:.16em;text-transform:uppercase;color:\(c);">\(eCompany.isEmpty ? "AUTOMOBILE · GT" : eCompany)</div>
                        <div style="font-size:17.5px;font-weight:800;font-style:italic;color:#ffffff;margin-top:2px;">\(eName)</div>
                        <div style="font-size:11.5px;color:#a1a1aa;">\(eRole)</div>
                      </td>
                      <td align="right" valign="top" width="46"><img src="\(tradeIconSVGURI("tach", color: c))" alt="" width="44" height="26" style="display:block;"></td>
                    </tr></table>
                    <div style="border-top:1px solid #27272a;margin:8px 0;"></div>
                    <div style="font-size:11.5px;color:#d4d4d8;line-height:1.6;">
                      <strong style="color:#ffffff;">\(ePhone)</strong> &nbsp;|&nbsp; <a href="mailto:\(eEmail)" style="color:#ffffff;text-decoration:none;">\(eEmail)</a><br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(buildCircleSocials(style: style, bgHex: c, fgHex: "#ffffff", vertical: false))\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "pro-florist":
            let bg = isDarkMail ? "#181d1a" : "#f7f5ee"
            let fInk = isDarkMail ? "#edf2ee" : "#223127"
            let fMut = isDarkMail ? "#9fb3a5" : "#586b5e"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;max-width:\(mw)px;width:100%;background:\(bg);color:\(fInk);border:1px solid \(c)55;border-radius:12px;border-collapse:collapse;">
              <tr>
                <td width="34" valign="middle" align="center" style="padding:10px 4px 10px 10px;border-right:1px dashed \(c)55;">
                  <img src="\(tradeIconSVGURI("botanical", color: c))" alt="" width="26" height="70" style="display:block;">
                </td>
                \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 18)\" style=\"padding:14px 0 14px 14px;\">\(visHtml)</td>")
                <td valign="middle" style="padding:14px 16px;">
                  \(eCompany.isEmpty ? "" : "<div style=\"font-family:-apple-system,sans-serif;font-size:9.5px;font-weight:700;letter-spacing:.18em;text-transform:uppercase;color:\(c);\">\(eCompany)</div>")
                  <div style="font-size:18px;font-weight:700;color:\(fInk);margin-top:2px;">\(eName)</div>
                  <div style="font-size:12px;font-style:italic;color:\(fMut);">\(eRole)</div>
                  <div style="font-family:-apple-system,sans-serif;font-size:11.5px;color:\(fMut);margin-top:8px;line-height:1.6;">
                    <a href="mailto:\(eEmail)" style="color:\(fInk);text-decoration:none;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                  </div>
                  \(socialHtml)\(ctaHtml)
                </td>
              </tr>
            </table>\(bannerHtml)\(legalHtml)
            """

        case "pro-lawyer":
            let bg = isDarkMail ? "#171920" : "#ffffff"
            let lInk = isDarkMail ? "#f3f4f6" : "#141c2b"
            let lMut = isDarkMail ? "#9ca3af" : "#4b5563"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Georgia,'Times New Roman',serif;max-width:\(mw)px;width:100%;background:\(bg);color:\(lInk);border-left:4px solid \(c);border-top:1px solid \(c)33;border-right:1px solid \(c)22;border-bottom:1px solid \(c)22;border-collapse:collapse;">
              <tr><td style="padding:13px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"top\" width=\"\(visSize + 18)\" style=\"padding-right:14px;\">\(visHtml)</td>")
                  <td valign="top">
                    <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                      <td>
                        <div style="font-size:17px;font-weight:700;color:\(lInk);">\(eName)</div>
                        <div style="font-family:-apple-system,sans-serif;font-size:10.5px;font-weight:700;letter-spacing:.12em;text-transform:uppercase;color:\(c);margin-top:2px;">\(eRole)</div>
                        \(eCompany.isEmpty ? "" : "<div style=\"font-size:11.5px;font-style:italic;color:\(lMut);\">\(eCompany)</div>")
                      </td>
                      <td align="right" valign="top" width="32"><img src="\(tradeIconSVGURI("scales", color: c))" alt="" width="28" height="28" style="display:block;"></td>
                    </tr></table>
                    <div style="border-top:2px double \(c)66;margin:8px 0;"></div>
                    <div style="font-family:-apple-system,sans-serif;font-size:11.5px;color:\(lMut);line-height:1.6;">
                      <a href="mailto:\(eEmail)" style="color:\(lInk);text-decoration:none;">\(eEmail)</a> &nbsp;|&nbsp; \(ePhone)<br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;|&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)
                  </td>
                </tr></table>
                <div style="margin-top:9px;padding-top:6px;border-top:1px solid \(c)22;font-family:-apple-system,sans-serif;font-size:9.5px;color:\(subtle);">\(escapeHTML(L.t("prev.legal.counsel")))</div>
              </td></tr>
            </table>\(bannerHtml)
            """

        case "pro-architect":
            let bg = isDarkMail ? "#0f1b2d" : "#f0f5fc"
            let aInk = isDarkMail ? "#eaf2ff" : "#102442"
            let line = "\(c)66"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:Menlo,Consolas,monospace;max-width:\(mw)px;width:100%;background:\(bg);color:\(aInk);border:1.5px solid \(c);border-collapse:collapse;">
              <tr><td colspan="2" style="padding:5px 12px;border-bottom:1px solid \(line);font-size:9.5px;color:\(c);letter-spacing:.08em;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr><td>&larr; \(mw) mm &rarr;</td><td align="right">ECH. 1:100 &middot; PLAN A4</td></tr></table>
              </td></tr>
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 24)\" style=\"padding:12px;border-right:1px solid \(line);\">\(visHtml)</td>")
                <td valign="middle" style="padding:12px 14px;">
                  <div style="font-family:-apple-system,sans-serif;font-size:16.5px;font-weight:800;letter-spacing:.04em;text-transform:uppercase;color:\(aInk);">\(eName)</div>
                  <div style="font-size:11px;color:\(c);margin-top:2px;">\(roleCompanyLine)</div>
                  <div style="border-top:1px dashed \(line);margin:8px 0;"></div>
                  <div style="font-size:11px;line-height:1.65;">
                    <a href="mailto:\(eEmail)" style="color:\(aInk);text-decoration:none;">\(eEmail)</a> &middot; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &middot; \(eCity)")
                  </div>
                  \(socialHtml)\(ctaHtml)
                </td>
              </tr>
            </table>\(bannerHtml)\(legalHtml)
            """

        case "pro-audio":
            let audioBg = "background-color:#15131c;color-scheme:only light;-apple-color-filter:none;"
            return """
            <table class="msigns-lock" cellpadding="0" cellspacing="0" border="0" bgcolor="#15131c" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;max-width:\(mw)px;width:100%;\(audioBg)color:#f5f3ff;border-radius:12px;border:1px solid #2e2940;border-collapse:collapse;">
              <tr><td bgcolor="#15131c" style="\(audioBg)padding:14px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visDarkHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 16)\" style=\"padding-right:14px;\">\(visDarkHtml)</td>")
                  <td valign="middle">
                    <div style="margin-bottom:6px;"><img src="\(tradeIconSVGURI("wave", color: c))" alt="" width="120" height="20" style="display:block;"></div>
                    <div style="font-size:17px;font-weight:800;color:#ffffff;letter-spacing:.02em;">\(eName)</div>
                    <div style="font-size:11.5px;color:\(c);font-weight:600;margin-top:1px;">\(roleCompanyLine)</div>
                    <div style="font-size:11.5px;color:#a1a1aa;margin-top:7px;line-height:1.6;">
                      <a href="mailto:\(eEmail)" style="color:#ffffff;text-decoration:none;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">&#9835; \(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(buildCircleSocials(style: style, bgHex: c, fgHex: "#ffffff", vertical: false))\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "pro-medical":
            let bg = isDarkMail ? "#161e1e" : "#f6fbfa"
            let mInk = isDarkMail ? "#ecfdf5" : "#132a27"
            let mMut = isDarkMail ? "#99b8b3" : "#4a6b66"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;max-width:\(mw)px;width:100%;background:\(bg);color:\(mInk);border:1px solid \(c)44;border-radius:14px;border-collapse:collapse;">
              <tr><td style="padding:14px 16px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"middle\" width=\"\(visSize + 16)\" style=\"padding-right:14px;\">\(visHtml)</td>")
                  <td valign="middle">
                    <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                      <td>
                        <div style="font-size:16.5px;font-weight:700;color:\(mInk);">\(eName)</div>
                        <div style="font-size:12px;font-weight:600;color:\(c);margin-top:2px;">\(roleCompanyLine)</div>
                      </td>
                      <td align="right" valign="top" width="32"><img src="\(tradeIconSVGURI("medical", color: c))" alt="" width="28" height="28" style="display:block;"></td>
                    </tr></table>
                    <div style="font-size:11.5px;color:\(mMut);margin-top:7px;line-height:1.6;">
                      <strong style="color:\(mInk);">\(ePhone)</strong> &nbsp;&middot;&nbsp; <a href="mailto:\(eEmail)" style="color:\(mInk);text-decoration:none;">\(eEmail)</a><br>
                      <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                    </div>
                    \(socialHtml)\(ctaHtml)
                  </td>
                </tr></table>
                \(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        default: // swiss-minimal
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                <td valign="top" style="border-left:\(sepStyle);padding-left:14px;">
                  <div style="font-size:16px;font-weight:700;letter-spacing:-.01em;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole)\(eCompany.isEmpty ? "" : " &mdash; <strong style=\"color:\(c);\">\(eCompany)</strong>")</div>
                  <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.55;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>\(eCity.isEmpty ? "" : " &nbsp;&middot;&nbsp; \(eCity)")
                  </div>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """
        }
    }

    /// Enveloppe HTML complète et sécurisée (CSP stricte, zéro JS) pour le WKWebView d'aperçu.
    static func renderPreviewDocument(
        signatureHTML: String,
        info: SignatureInfo,
        isDarkMail: Bool,
        isMobile: Bool,
        outlookFrame1: Bool,
        stageBgHex: String
    ) -> String {
        let sheetBg = isDarkMail ? "#18191d" : "#ffffff"
        let sheetInk = isDarkMail ? "#f1f2f6" : "#1d1d1f"
        let maxW = isMobile ? "372px" : "620px"
        let freezeRule = outlookFrame1 ? "*{animation:none !important;}" : ""
        let outlookNotice = outlookFrame1
            ? "<div style=\"margin-bottom:11px;padding:6px 10px;border-radius:6px;background:rgba(255,159,10,.16);color:#d97706;font-size:11px;font-weight:600;\">\(escapeHTML(L.t("prev.outlook.banner")))</div>"
            : ""

        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src data:;">
        <style>
          *{box-sizing:border-box;margin:0;padding:0}
          html,body{height:100%;background:\(stageBgHex);font:12.5px/1.45 -apple-system,'SF Pro Text',sans-serif;-webkit-font-smoothing:antialiased}
          body{display:flex;justify-content:center;align-items:center;padding:16px}
          .sheet{width:100%;max-width:\(maxW);background:\(sheetBg);color:\(sheetInk);border-radius:10px;border:1px solid rgba(128,128,128,.20);overflow:hidden;margin:auto 0}
          .meta{padding:10px 16px;border-bottom:1px solid rgba(128,128,128,.16);font-size:11.5px;display:flex;flex-direction:column;gap:2px}
          .meta-row{display:flex;gap:8px;align-items:baseline}
          .meta-row .k{opacity:.55;width:44px;flex:none}
          .meta-row .v{font-weight:500;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
          .body{padding:15px 18px 18px}
          .prose{font-size:12.5px;line-height:1.48;opacity:.72;margin-bottom:14px}
          .sig{padding-top:12px;border-top:1px dashed rgba(128,128,128,.22);overflow-x:auto}
          @keyframes pulseDot{0%,100%{opacity:1;transform:scale(1)}50%{opacity:.35;transform:scale(.8)}}
          .sig-live-dot{display:inline-block;width:7px;height:7px;border-radius:50%;vertical-align:middle;margin-right:5px;animation:pulseDot 1.8s ease-in-out infinite}
          @keyframes recBlink{0%,49%{opacity:1}50%,100%{opacity:.22}}
          .sig-rec-blink{animation:recBlink 1.3s ease-in-out infinite}
          @keyframes drawInk{0%,12%{stroke-dashoffset:0}13%{stroke-dashoffset:420}76%,100%{stroke-dashoffset:0}}
          .sig-ink-anim{stroke-dasharray:420;stroke-dashoffset:0;animation:drawInk var(--anim-dur,2.6s) cubic-bezier(.35,.02,.22,1) var(--anim-iter,infinite)}
          @keyframes shimmerSweep{0%{transform:translateX(-140%) skewX(-20deg)}45%,100%{transform:translateX(220%) skewX(-20deg)}}
          .sig-shimmer-wrap{position:relative;overflow:hidden}
          .sig-shimmer-wrap::after{content:'';position:absolute;inset:0;width:45%;background:linear-gradient(90deg,transparent,rgba(255,255,255,.42),transparent);animation:shimmerSweep var(--anim-dur,2.8s) ease-in-out var(--anim-iter,infinite);pointer-events:none}
          @keyframes ctaPulse{0%,100%{transform:scale(1);filter:brightness(1)}50%{transform:scale(1.03);filter:brightness(1.12)}}
          .sig-cta-anim{animation:ctaPulse 2.4s ease-in-out infinite}
          @keyframes bannerSwapA{0%,44%{opacity:1;transform:translateY(0)}50%,94%{opacity:0;transform:translateY(-6px)}100%{opacity:1;transform:translateY(0)}}
          @keyframes bannerSwapB{0%,44%{opacity:0;transform:translateY(6px)}50%,94%{opacity:1;transform:translateY(0)}100%{opacity:0;transform:translateY(6px)}}
          .dyn-banner{position:relative;height:30px;overflow:hidden}
          .dyn-banner .slide-a,.dyn-banner .slide-b{position:absolute;inset:0;display:flex;align-items:center;padding:0 11px}
          .dyn-banner .slide-a{animation:bannerSwapA 4.6s ease-in-out infinite}
          .dyn-banner .slide-b{animation:bannerSwapB 4.6s ease-in-out infinite}
          \(freezeRule)
        </style>
        </head>
        <body>
          <div class="sheet">
            <div class="meta">
              <div class="meta-row"><span class="k">\(escapeHTML(L.t("prev.mail.from")))</span><span class="v">\(escapeHTML(info.name)) &lt;\(escapeHTML(info.email))&gt;</span></div>
              <div class="meta-row"><span class="k">\(escapeHTML(L.t("prev.mail.to")))</span><span class="v">Camille Moreau &lt;camille@studio-rivage.fr&gt;</span></div>
              <div class="meta-row"><span class="k">\(escapeHTML(L.t("prev.mail.subject")))</span><span class="v">\(escapeHTML(L.t("prev.mail.subject.val")))</span></div>
            </div>
            <div class="body">
              \(outlookNotice)
              <p class="prose">\(escapeHTML(L.t("prev.mail.body")))</p>
              <div class="sig">\(signatureHTML)</div>
            </div>
          </div>
        </body>
        </html>
        """
    }

    // MARK: - Contrôle qualité Exclaimer & Anti-spam

    static func evaluateHealth(info: SignatureInfo, style: StyleConfig, signatureHTML: String) -> HealthReport {
        let socCount = style.activeSocials.count
        let hasCore = !info.name.trimmingCharacters(in: .whitespaces).isEmpty
            && !info.role.trimmingCharacters(in: .whitespaces).isEmpty
            && !info.company.trimmingCharacters(in: .whitespaces).isEmpty
            && (!info.email.trimmingCharacters(in: .whitespaces).isEmpty || !info.phone.trimmingCharacters(in: .whitespaces).isEmpty)
        let widthOk = style.maxWidth <= 600
        let socOk = socCount <= 4
        let bytes = estimatedHostedHTMLBytes(signatureHTML)
        let kbStr = String(format: "%.1f", Double(bytes) / 1024.0)

        let items: [HealthCheckItem] = [
            HealthCheckItem(ok: hasCore, title: L.t("health.c1.title"), detail: L.t(hasCore ? "health.c1.ok" : "health.c1.ko"), pill: L.t(hasCore ? "health.c1.pill.ok" : "health.c1.pill.ko")),
            HealthCheckItem(ok: widthOk, title: L.t("health.c2.title", style.maxWidth), detail: L.t("health.c2.body"), pill: widthOk ? "≤ 600 px" : "> 600 px"),
            HealthCheckItem(ok: socOk, title: L.t("health.c3.title", socCount), detail: L.t("health.c3.body"), pill: socOk ? "\(socCount)/4" : "\(socCount) > 4"),
            HealthCheckItem(ok: true, title: L.t("health.c4.title"), detail: L.t("health.c4.body"), pill: L.t("health.c4.pill")),
            HealthCheckItem(ok: bytes < 45_000, title: L.t("health.c5.title", kbStr), detail: L.t("health.c5.body"), pill: "< 50 Ko")
        ]
        return HealthReport(items: items, htmlSizeBytes: bytes, socialCount: socCount)
    }

    // MARK: - Sous-composants HTML

    private static func buildVisualHTML(
        info: SignatureInfo,
        visual: VisualConfig,
        motion: MotionConfig,
        style: StyleConfig,
        customURI: String?,
        overrideSize: Int?,
        forceDarkBg: Bool,
        allowShimmer: Bool
    ) -> String {
        guard visual.type != .none else { return "" }
        let w = overrideSize ?? Int(visual.size)
        let h = visual.shape == .portrait ? Int((Double(w) * 1.24).rounded()) : w
        let c = sanitizeHex(style.colorHex)

        let radiusCss: String = {
            switch visual.shape {
            case .circle: return "50%"
            case .squircle: return "\(Int((Double(w) * 0.28).rounded()))px"
            case .rounded: return "\(Int((visual.radiusPercent / 100.0 * Double(w)).rounded()))px"
            case .square: return "2px"
            case .portrait: return "\(min(18, Int((visual.radiusPercent / 100.0 * Double(w)).rounded())))px"
            case .hex: return "0px"
            }
        }()
        let clipCss = visual.shape == .hex ? "clip-path:polygon(50% 0%, 95% 25%, 95% 75%, 50% 100%, 5% 75%, 5% 25%);" : ""
        let bColor: String = {
            switch visual.borderColor {
            case .accent: return c
            case .neutral: return "#9ca3af"
            case .gold: return "#b08a4f"
            case .contrast: return forceDarkBg ? "#f3f4f6" : "#18181b"
            }
        }()
        let borderCss: String = {
            switch visual.border {
            case .none: return ""
            case .thin: return "border:1.5px solid \(bColor);"
            case .thick: return "border:3px solid \(bColor);"
            case .doubleRing: return "border:2px solid \(bColor);padding:2px;box-sizing:border-box;"
            }
        }()
        let filterCss: String = {
            switch visual.filter {
            case .none: return ""
            case .bw: return "filter:grayscale(100%) contrast(1.06);"
            case .warm: return "filter:sepia(28%) saturate(1.12);"
            case .crisp: return "filter:contrast(1.16) saturate(1.08);"
            }
        }()

        let inner: String
        let bgStyle: String
        if visual.type == .mono {
            bgStyle = "background:\(c);"
            inner = "<div style=\"width:100%;height:100%;display:flex;align-items:center;justify-content:center;color:#ffffff;font-weight:700;font-size:\(Int(Double(w) * 0.36))px;letter-spacing:.04em;font-family:\(style.font.cssStack);\(filterCss)\">\(escapeHTML(initials(of: info.name)))</div>"
        } else {
            let isLogo = visual.type == .logo
            let src = customURI ?? (isLogo ? demoLogoDataURI(accent: visual.logoBg == .accent ? "#ffffff" : c) : demoPhotoDataURI)
            if isLogo {
                switch visual.logoBg {
                case .light: bgStyle = "background:#ffffff;"
                case .dark: bgStyle = "background:#16171b;"
                case .accent: bgStyle = "background:\(c);"
                case .auto: bgStyle = forceDarkBg ? "background:#22242c;" : "background:#f7f5f0;"
                }
            } else {
                bgStyle = "background:#1e222b;"
            }
            let fit = isLogo ? "contain" : "cover"
            let padLogo = isLogo ? "padding:6px;" : ""
            inner = "<img src=\"\(src)\" alt=\"\(escapeHTML(isLogo ? info.company : info.name))\" style=\"display:block;width:100%;height:100%;object-fit:\(fit);\(padLogo)\(visualTransformCSS(visual, extraZoom: 1.0))\(filterCss)\">"
        }

        let innerRad = (visual.border == .doubleRing && visual.shape == .circle) ? "50%" : radiusCss
        let shimCls = (allowShimmer && motion.logo == .shimmer) ? "sig-shimmer-wrap" : ""
        let iter = motion.loopInfinite ? "infinite" : "1"
        return "<div class=\"\(shimCls)\" style=\"width:\(w)px;height:\(h)px;border-radius:\(radiusCss);\(borderCss)\(clipCss)overflow:hidden;display:inline-block;vertical-align:top;--anim-dur:\(String(format: "%.1f", motion.duration))s;--anim-iter:\(iter);\"><div style=\"width:100%;height:100%;border-radius:\(innerRad);\(bgStyle)overflow:hidden;\">\(inner)</div></div>"
    }

    private static func buildSocialHTML(style: StyleConfig, color c: String, center: Bool, shape: SocialIconShape = .rounded) -> String {
        let ordered = SocialNetwork.allCases.filter { style.activeSocials.contains($0) }
        guard !ordered.isEmpty else { return "" }
        let radius: String = {
            switch shape {
            case .circle: return "999px"
            case .square: return "2px"
            case .rounded, .outline: return "6px"
            }
        }()
        let iconBg = shape == .outline ? "transparent" : "\(c)18"
        let iconBorder = shape == .outline ? "border:1.2px solid \(c);" : ""
        let items = ordered.map { net -> String in
            let href = sanitizeURL(style.socialURLs[net.rawValue] ?? net.defaultURL)
            let label = escapeHTML(net.displayName)
            switch style.socStyle {
            case .icons:
                return "<a href=\"\(href)\" title=\"\(label)\" style=\"display:inline-flex;align-items:center;justify-content:center;width:24px;height:24px;border-radius:\(radius);background:\(iconBg);\(iconBorder)color:\(c);text-decoration:none;margin:0 5px 3px 0;vertical-align:middle;\"><svg width=\"13\" height=\"13\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\(socialSVGPath(net))</svg></a>"
            case .pills:
                return "<a href=\"\(href)\" style=\"display:inline-block;padding:3px 9px;margin:0 5px 4px 0;border-radius:\(radius);background:\(iconBg);\(iconBorder)color:\(c);text-decoration:none;font-size:11px;font-weight:600;\">\(label)</a>"
            case .links:
                return "<a href=\"\(href)\" style=\"color:\(c);text-decoration:none;font-size:11.5px;font-weight:600;margin-right:10px;\">\(label)</a>"
            }
        }.joined()
        return "<div style=\"margin-top:8px;\(center ? "text-align:center;" : "")\">\(items)</div>"
    }

    private static func socialSVGPath(_ net: SocialNetwork) -> String {
        switch net {
        case .linkedin: return "<path d=\"M16 8a6 6 0 0 1 6 6v7h-4v-7a2 2 0 0 0-4 0v7h-4v-7a6 6 0 0 1 6-6z\"/><rect x=\"2\" y=\"9\" width=\"4\" height=\"12\"/><circle cx=\"4\" cy=\"4\" r=\"2\"/>"
        case .github: return "<path d=\"M9 19c-4.3 1.4-4.3-2.5-6-3m12 5v-3.5c0-1 .1-1.4-.5-2 2.8-.3 5.5-1.4 5.5-6a4.6 4.6 0 0 0-1.3-3.2 4.2 4.2 0 0 0-.1-3.2s-1.1-.3-3.5 1.3a12.3 12.3 0 0 0-6.2 0C6.5 2.8 5.4 3.1 5.4 3.1a4.2 4.2 0 0 0-.1 3.2A4.6 4.6 0 0 0 4 9.5c0 4.6 2.7 5.7 5.5 6-.6.6-.6 1.2-.5 2V21\"/>"
        case .instagram: return "<rect x=\"2\" y=\"2\" width=\"20\" height=\"20\" rx=\"5\"/><circle cx=\"12\" cy=\"12\" r=\"4\"/><circle cx=\"17.5\" cy=\"6.5\" r=\"1\"/>"
        case .flickr: return "<circle cx=\"8\" cy=\"12\" r=\"3.4\" fill=\"currentColor\" stroke=\"none\"/><circle cx=\"16\" cy=\"12\" r=\"3.4\" fill=\"currentColor\" opacity=\".55\" stroke=\"none\"/>"
        case .vimeo: return "<path d=\"M22 7.4c-.1 2.1-1.6 5-4.4 8.7-2.9 3.8-5.4 5.7-7.4 5.7-1.2 0-2.3-1.1-3.2-3.4l-1.7-6.3c-.6-2.3-1.3-3.4-2-3.4-.2 0-.7.3-1.6.9L1 8.4c1-.9 2-1.8 3-2.6 1.3-1.1 2.3-1.7 3-1.8 1.6-.2 2.6.9 3 3.3.4 2.6.7 4.2.9 4.9.5 2.3 1 3.4 1.6 3.4.5 0 1.2-.7 2.1-2.2.9-1.5 1.4-2.6 1.5-3.4.1-1.3-.4-1.9-1.5-1.9-.5 0-1.1.1-1.7.4 1.1-3.6 3.2-5.4 6.3-5.3 2.3.1 3.4 1.5 3.3 4.2z\" fill=\"currentColor\" stroke=\"none\"/>"
        case .youtube: return "<rect x=\"2\" y=\"5\" width=\"20\" height=\"14\" rx=\"4\"/><polygon points=\"10 9 15 12 10 15\" fill=\"currentColor\" stroke=\"none\"/>"
        case .whatsapp: return "<path d=\"M21 11.5a8.4 8.4 0 0 1-12.5 7.3L3 20l1.3-5.2A8.4 8.4 0 1 1 21 11.5z\"/><path d=\"M9.5 9.2c.2-.4.5-.4.8-.4h.6c.2 0 .4.1.5.4l.7 1.6c.1.2 0 .5-.1.6l-.5.5c.5.9 1.2 1.6 2.1 2.1l.5-.5c.2-.2.4-.2.6-.1l1.6.7c.3.1.4.3.4.5v.6c0 .3-.1.6-.4.8-.6.4-1.6.6-3.1-.1-1.5-.7-3.4-2.4-4-4-.6-1.4-.4-2.4.3-2.7z\"/>"
        case .x: return "<path d=\"M4 4l16 16M20 4L4 20\"/>"
        case .portfolio: return "<circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"M2 12h20M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18\"/>"
        }
    }

    private static func buildCalligraphySVG(color: String, width: Int, style: StyleConfig, motion: MotionConfig, animated: Bool) -> String {
        guard style.signStyle != .none, motion.ink != .none else { return "" }
        let h = Int((Double(width) * 0.22).rounded())
        let animCls = (animated && motion.ink == .draw) ? "sig-ink-anim" : ""
        let iter = motion.loopInfinite ? "infinite" : "1"
        let vars = "style=\"--anim-dur:\(String(format: "%.1f", motion.duration))s;--anim-iter:\(iter);\""
        if style.signStyle == .pinceau {
            return "<svg width=\"\(width)\" height=\"\(h)\" viewBox=\"0 0 190 42\" role=\"img\" aria-label=\"Signature\" xmlns=\"http://www.w3.org/2000/svg\"><path class=\"\(animCls)\" \(vars) d=\"M8 31 C24 5, 39 36, 59 12 C72 2, 82 32, 102 18 C118 7, 134 28, 160 11 C170 6, 178 14, 184 9\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"3.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"
        }
        return "<svg width=\"\(width)\" height=\"\(h)\" viewBox=\"0 0 180 38\" role=\"img\" aria-label=\"Signature\" xmlns=\"http://www.w3.org/2000/svg\"><path class=\"\(animCls)\" \(vars) d=\"M6 28 C22 6, 36 32, 54 14 C64 4, 72 28, 88 18 C102 9, 114 27, 134 14 C146 6, 158 18, 174 9\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"2.05\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/><path d=\"M18 33 C68 29, 116 28, 166 31\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"1.05\" stroke-linecap=\"round\" opacity=\"0.52\"/></svg>"
    }

    private static func buildBannerHTML(info: SignatureInfo, color c: String, isDarkMail: Bool, style: StyleConfig, motion: MotionConfig, forceDyn: Bool, outlookFrame1: Bool) -> String {
        let isDyn = (forceDyn || (motion.enabled && motion.dynBanner)) && !outlookFrame1
        guard isDyn || (style.showBanner && !info.banner.trimmingCharacters(in: .whitespaces).isEmpty) else { return "" }
        let bg = isDarkMail ? "\(c)29" : "\(c)14"
        let txt = isDarkMail ? "#f5f5f7" : "#1c180e"
        if isDyn {
            let m2 = info.banner2.isEmpty ? info.tagline : info.banner2
            return "<div class=\"dyn-banner\" style=\"margin-top:10px;border-radius:6px;background:\(bg);border-left:3px solid \(c);font-size:11.5px;color:\(txt);font-weight:600;\"><div class=\"slide-a\">\(escapeHTML(info.banner)) &rarr;</div><div class=\"slide-b\">\(escapeHTML(m2)) &rarr;</div></div>"
        }
        return "<div style=\"margin-top:10px;padding:7px 11px;border-radius:6px;background:\(bg);border-left:3px solid \(c);font-size:11.5px;color:\(txt);font-weight:500;\">\(escapeHTML(info.banner)) &rarr;</div>"
    }

    // MARK: - Helpers graphiques Design d'Auteur & Métiers

    private static func splitFirstAndLastName(_ full: String) -> (String, String) {
        let parts = full.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard parts.count >= 2 else {
            let single = parts.first ?? "SIGNATURE"
            return (single, single)
        }
        return (parts[0], parts.dropFirst().joined(separator: " "))
    }

    /// Calcule la taille HTML sans les payloads base64 data:image/... en un seul passage linéaire (zéro regex coûteuse).
    private static func estimatedHostedHTMLBytes(_ html: String) -> Int {
        let marker = "data:image/"
        let placeholderLen = 34 // longueur de "https://cdn.example.com/avatar.png"
        var total = html.utf8.count
        var searchStart = html.startIndex
        while let r = html.range(of: marker, range: searchStart..<html.endIndex) {
            if let quote = html[r.upperBound...].firstIndex(of: "\"") {
                let dataLen = html[r.lowerBound..<quote].utf8.count
                total = total - dataLen + placeholderLen
                searchStart = quote
            } else {
                break
            }
        }
        return max(0, total)
    }

    private static func visualTransformCSS(_ visual: VisualConfig, extraZoom: Double) -> String {
        // Zéro redimensionnement involontaire lors du déplacement X/Y : le zoom reste strictement fidèle à zoomPercent
        let effZoom = max(1.0, min(1.8, visual.zoomPercent / 100.0)) * extraZoom
        let ox = max(-45.0, min(45.0, visual.offsetX))
        let oy = max(-45.0, min(45.0, visual.offsetY))
        if abs(ox) < 0.05 && abs(oy) < 0.05 {
            return String(format: "transform:scale(%.2f);", effZoom)
        }
        return String(format: "transform:translate(%.1f%%,%.1f%%) scale(%.2f);", ox, oy, effZoom)
    }

    private static func visualImageSource(info: SignatureInfo, visual: VisualConfig, style: StyleConfig, customURI: String?) -> String {
        if let customURI = customURI, !customURI.isEmpty { return customURI }
        let c = sanitizeHex(style.colorHex)
        switch visual.type {
        case .logo:
            return demoLogoDataURI(accent: visual.logoBg == .accent ? "#ffffff" : c)
        case .mono:
            let ini = escapeHTML(initials(of: info.name))
            let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 160'><rect width='160' height='160' fill='\(c)'/><text x='80' y='98' text-anchor='middle' font-family='-apple-system,Helvetica,Arial,sans-serif' font-size='60' font-weight='800' fill='#ffffff'>\(ini)</text></svg>"
            return "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()
        case .photo, .none:
            return demoPhotoDataURI
        }
    }

    private static func buildCircleSocials(style: StyleConfig, bgHex: String, fgHex: String, vertical: Bool) -> String {
        let ordered = SocialNetwork.allCases.filter { style.activeSocials.contains($0) }
        guard !ordered.isEmpty else { return "" }
        let items = ordered.map { net -> String in
            let href = sanitizeURL(style.socialURLs[net.rawValue] ?? net.defaultURL)
            let label = escapeHTML(net.displayName)
            let margin = vertical ? "margin:0 0 5px 0;display:flex;" : "margin:0 0 0 5px;display:inline-flex;"
            return "<a href=\"\(href)\" title=\"\(label)\" style=\"\(margin)align-items:center;justify-content:center;width:22px;height:22px;border-radius:999px;background:\(bgHex);color:\(fgHex);text-decoration:none;vertical-align:middle;\"><svg width=\"11\" height=\"11\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\(socialSVGPath(net))</svg></a>"
        }.joined()
        return vertical ? "<div style=\"display:inline-block;\">\(items)</div>" : "<span style=\"white-space:nowrap;\">\(items)</span>"
    }

    private static func svgDataURI(_ svg: String) -> String {
        "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()
    }

    private static func filmSprocketSVGURI() -> String {
        var rects = ""
        for i in 0..<26 {
            rects += "<rect x='\(8 + i * 20)' y='3' width='10' height='8' rx='1.5' fill='#e4e4e7'/>"
        }
        return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 530 14' preserveAspectRatio='none'><rect width='530' height='14' fill='#111113'/>\(rects)</svg>")
    }

    private static func clapStripesSVGURI() -> String {
        var polys = ""
        for i in 0..<9 {
            let x = i * 64
            polys += "<polygon points='\(x),16 \(x + 16),0 \(x + 42),0 \(x + 26),16' fill='#f4f4f5'/>"
        }
        return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 540 16' preserveAspectRatio='none'><rect width='540' height='16' fill='#18191d'/>\(polys)</svg>")
    }

    private static func ticketBarcodeSVGURI() -> String {
        let widths = [3, 1, 2, 1, 4, 2, 1, 3, 1, 2, 3, 1, 2, 1, 4, 1, 2, 3, 1, 2]
        var x = 2
        var bars = ""
        for (idx, w) in widths.enumerated() {
            if idx % 2 == 0 {
                bars += "<rect x='\(x)' y='0' width='\(w * 2)' height='34' fill='#ffffff' opacity='.92'/>"
            }
            x += w * 2 + 2
        }
        return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 \(x + 2) 34'>\(bars)</svg>")
    }

    private static func buildParapheFlourishSVG(color: String, animated: Bool, duration: Double, loop: Bool) -> String {
        let cls = animated ? "sig-ink-anim" : ""
        let iter = loop ? "infinite" : "1"
        return "<svg width=\"290\" height=\"18\" viewBox=\"0 0 290 18\" xmlns=\"http://www.w3.org/2000/svg\"><path class=\"\(cls)\" style=\"--anim-dur:\(String(format: "%.1f", duration))s;--anim-iter:\(iter);\" d=\"M2 12 C72 3, 168 3, 286 9\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"1.8\" stroke-linecap=\"round\"/><path d=\"M64 15 C135 11, 212 10, 274 13\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"1\" stroke-linecap=\"round\" opacity=\".55\"/></svg>"
    }

    private static func tradeIconSVGURI(_ kind: String, color c: String) -> String {
        switch kind {
        case "key":
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><path d='M4 15 L16 5 L28 15' fill='none' stroke='\(c)' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/><path d='M8 13 V26 H24 V13' fill='none' stroke='\(c)' stroke-width='1.8'/><circle cx='16' cy='18.5' r='2.4' fill='none' stroke='\(c)' stroke-width='1.6'/><line x1='16' y1='21' x2='16' y2='24.5' stroke='\(c)' stroke-width='1.6' stroke-linecap='round'/></svg>")
        case "toque":
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><path d='M9 17 C6 17 5 13 7.5 11 C7 7.5 11 5 14 7 C15.5 4.5 19.5 5 20.5 7.5 C24 6.5 27 9.5 25.5 12.5 C27.5 14.5 25.5 17.5 23 17.5 V25 H9 Z' fill='none' stroke='\(c)' stroke-width='1.8' stroke-linejoin='round'/><line x1='9' y1='21' x2='23' y2='21' stroke='\(c)' stroke-width='1.5'/></svg>")
        case "tach":
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 44 26'><path d='M5 23 A17 17 0 0 1 39 23' fill='none' stroke='#52525b' stroke-width='3' stroke-linecap='round'/><path d='M29 8.5 A17 17 0 0 1 39 23' fill='none' stroke='\(c)' stroke-width='3.2' stroke-linecap='round'/><line x1='22' y1='22' x2='33' y2='11' stroke='\(c)' stroke-width='2.2' stroke-linecap='round'/><circle cx='22' cy='22' r='2.6' fill='\(c)'/></svg>")
        case "botanical":
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 36 86'><path d='M18 82 C17 58 19 34 18 6' fill='none' stroke='\(c)' stroke-width='1.4' stroke-linecap='round'/><path d='M18 64 C9 60 5 52 7 45 C13 48 17 54 18 64 Z' fill='none' stroke='\(c)' stroke-width='1.3'/><path d='M18 50 C27 46 31 38 29 31 C23 34 19 40 18 50 Z' fill='none' stroke='\(c)' stroke-width='1.3'/><path d='M18 34 C10 30 7 22 9 16 C14 19 17 25 18 34 Z' fill='none' stroke='\(c)' stroke-width='1.3'/><path d='M18 20 C24 16 26 10 24 6 C20 9 18 14 18 20 Z' fill='none' stroke='\(c)' stroke-width='1.3'/></svg>")
        case "scales":
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><line x1='16' y1='5' x2='16' y2='26' stroke='\(c)' stroke-width='1.8' stroke-linecap='round'/><line x1='10' y1='26' x2='22' y2='26' stroke='\(c)' stroke-width='2' stroke-linecap='round'/><line x1='6' y1='10' x2='26' y2='10' stroke='\(c)' stroke-width='1.7' stroke-linecap='round'/><path d='M6 10 L3 18 H9 Z M26 10 L23 18 H29 Z' fill='none' stroke='\(c)' stroke-width='1.4' stroke-linejoin='round'/></svg>")
        case "wave":
            let heights = [4, 9, 16, 8, 20, 13, 6, 18, 11, 19, 7, 14, 20, 9, 12, 5, 17, 10, 6, 13]
            var bars = ""
            for (i, h) in heights.enumerated() {
                let y = (22 - h) / 2
                let fill = (i % 3 == 0) ? c : "#71717a"
                bars += "<rect x='\(i * 6)' y='\(y)' width='3' height='\(h)' rx='1.5' fill='\(fill)'/>"
            }
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 120 22'>\(bars)</svg>")
        default: // medical
            return svgDataURI("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 30 30'><rect x='2' y='2' width='26' height='26' rx='8' fill='\(c)' opacity='.16'/><path d='M15 8 V22 M8 15 H22' stroke='\(c)' stroke-width='3' stroke-linecap='round'/></svg>")
        }
    }
}

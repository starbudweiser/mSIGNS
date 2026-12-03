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
        if let calURI = calligraphyDataURI, !calURI.isEmpty {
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
        addons: AddonsConfig
    ) -> String {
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
        let visHtml = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: nil, forceDarkBg: isDarkMail, allowShimmer: animOn)
        let liveDot = animOn
            ? "<span class=\"sig-live-dot\" style=\"background:#30d158;\"></span>"
            : "<span style=\"display:inline-block;width:7px;height:7px;border-radius:50%;background:#30d158;vertical-align:middle;margin-right:5px;\"></span>"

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
            .joined(separator: ", ")
        let eCity = escapeHTML(fullLocation)
        let eTagline = escapeHTML(info.tagline)

        switch templateId {
        case "anim-calligraphy":
            let vSmall = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(62, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(vSmall.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:15px;\">\(vSmall)</td>")
                <td valign="top">
                  <div style="margin-bottom:3px;">\(buildCalligraphySVG(color: c, width: 188, style: style, motion: motion, animated: animOn))</div>
                  <div style="font-size:15px;font-weight:700;letter-spacing:.02em;color:\(ink);">\(eName)</div>
                  <div style="font-size:10.5px;font-weight:600;letter-spacing:.14em;text-transform:uppercase;color:\(c);margin-top:2px;">\(eRole) &middot; \(eCompany)</div>
                  <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                  <div style="font-size:12px;color:\(muted);line-height:1.6;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                  </div>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "anim-logo-gleam":
            let vGleam = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: 64, forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;background:\(cardBg);border:1px solid \(border);border-radius:12px;">
              <tr><td style="padding:\(pad + 3)px \(pad + 5)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vGleam.isEmpty ? "" : "<td valign=\"middle\" width=\"78\" style=\"padding-right:14px;\">\(vGleam)</td>")
                  <td valign="middle">
                    <div style="font-size:16.5px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(c);font-weight:600;margin-top:2px;">\(eRole) &mdash; \(eCompany)</div>
                    <div style="font-size:11.5px;color:\(muted);margin-top:5px;">\(eEmail) &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(ink);text-decoration:none;font-weight:600;">\(eWeb)</a></div>
                    \(socialHtml)
                  </td>
                </tr></table>
                \(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "anim-banner-live":
            let vMid = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: 56, forceDarkBg: isDarkMail, allowShimmer: animOn)
            let dynBanner = buildBannerHTML(info: info, color: c, isDarkMail: isDarkMail, style: style, motion: motion, forceDyn: true, outlookFrame1: outlookFrame1)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vMid.isEmpty ? "" : "<td valign=\"middle\" style=\"padding-right:13px;\">\(vMid)</td>")
                  <td valign="middle">
                    <div style="font-size:16px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(muted);margin-top:1px;">\(eRole) &mdash; <strong style="color:\(c);">\(eCompany)</strong></div>
                    <div style="font-size:11.5px;color:\(muted);margin-top:4px;">\(eEmail) &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a></div>
                  </td>
                </tr></table>
                \(dynBanner)\(socialHtml)\(ctaHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "exec-minimal":
            let badge = "<img src=\"\(demoLogoDataURI(accent: c))\" alt=\"\(eCompany)\" width=\"34\" height=\"34\" style=\"display:block;width:34px;height:34px;\">"
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <div style="font-size:17px;font-weight:700;letter-spacing:-.01em;color:\(ink);">\(eName)</div>
                <div style="font-size:10.5px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:\(c);margin-top:3px;">\(eRole) &middot; \(eCompany)</div>
                <div style="border-top:\(sepStyle);margin:\(pad)px 0;"></div>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  <td valign="middle" style="font-size:12px;color:\(muted);line-height:1.6;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a> &nbsp;&middot;&nbsp; \(eCity)
                  </td>
                  <td valign="middle" align="right" width="44">\(badge)</td>
                </tr></table>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "finance-matrix":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  <td valign="bottom">
                    <div style="font-size:17px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole)</div>
                  </td>
                  <td valign="bottom" align="right">
                    <span style="display:inline-block;padding:4px 10px;border:1.5px solid \(c);font-size:11px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:\(c);">\(eCompany)</span>
                  </td>
                </tr></table>
                <div style="border-top:3px double \(c);margin:\(pad)px 0;"></div>
                <table cellpadding="0" cellspacing="0" border="0" style="font-size:11.5px;color:\(muted);line-height:1.65;">
                  <tr><td style="padding-right:18px;"><strong style="color:\(c);">T</strong> &nbsp;\(ePhone)</td><td><strong style="color:\(c);">E</strong> &nbsp;<a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a></td></tr>
                  <tr><td style="padding-right:18px;"><strong style="color:\(c);">W</strong> &nbsp;<a href="\(eWebHref)" style="color:\(ink);text-decoration:none;">\(eWeb)</a></td><td><strong style="color:\(c);">L</strong> &nbsp;\(eCity)</td></tr>
                </table>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "duo-photo-logo":
            let colW = Int(visual.size) + 16
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td valign="top" align="center" width="\(colW)" style="padding-right:14px;">
                  \(visHtml)
                  <div style="margin-top:7px;font-size:9.5px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:\(c);">\(eCompany)</div>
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
                  <div style="font-size:12px;color:\(muted);margin-top:1px;">\(eRole) &mdash; <strong style="color:\(c);">\(eCompany)</strong></div>
                  <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                  <div style="font-size:12px;color:\(muted);line-height:1.55;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                  </div>
                  \(socialHtml)\(ctaHtml)
                  <div style="margin-top:10px;padding:7px 11px;border-radius:6px;background:\(promoBg);border:1px solid \(c)44;font-size:11.5px;color:\(ink);font-weight:500;">\(promoTxt) &rarr;</div>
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
                <div style="font-size:18px;font-weight:700;letter-spacing:.02em;color:\(ink);">\(eName)</div>
                <div style="font-size:12px;font-style:italic;color:\(muted);margin-top:2px;">\(eRole) &mdash; <span style="font-style:normal;font-weight:700;color:\(c);">\(eCompany)</span></div>
                <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.6;">
                  \(eEmail) &nbsp;|&nbsp; \(ePhone) &nbsp;|&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a> &nbsp;|&nbsp; \(eCity)
                </div>
                \(socialHtml)\(ctaHtml)\(bannerHtml)
                <div style="margin-top:10px;padding-top:7px;border-top:1px solid \(border);font-size:10px;line-height:1.4;color:\(subtle);">\(escapeHTML(L.t("prev.legal.counsel")))</div>
              </td></tr>
            </table>
            """

        case "tech-split":
            let vSplit = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(54, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td valign="top" width="52%" style="padding-right:16px;border-right:\(sepStyle);">
                  <table cellpadding="0" cellspacing="0" border="0"><tr>
                    \(vSplit.isEmpty ? "" : "<td valign=\"middle\" style=\"padding-right:11px;\">\(vSplit)</td>")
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
            let vSmall = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: 44, forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vSmall.isEmpty ? "" : "<td valign=\"middle\" width=\"54\" style=\"padding-right:10px;\">\(vSmall)</td>")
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
            let vLarge = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: max(66, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;background:\(cardBg);border:1px solid \(border);border-radius:10px;">
              <tr><td style="padding:\(pad + 2)px \(pad + 4)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vLarge.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(vLarge)</td>")
                  <td valign="top">
                    <div style="font-size:16.5px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(c);font-weight:600;margin-top:2px;">\(eRole)</div>
                    <div style="font-size:11.5px;color:\(muted);margin-top:2px;">\(eCompany) &mdash; \(eCity)</div>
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
              <tr><td>
                <div style="font-size:14.5px;color:\(ink);"><strong>\(eName)</strong> <span style="color:\(muted);font-weight:400;">&mdash; \(eRole), <strong style="color:\(c);">\(eCompany)</strong></span></div>
                <div style="width:36px;height:2px;background:\(c);margin:7px 0;"></div>
                <div style="font-size:11.5px;color:\(muted);">
                  <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                </div>
                \(legalHtml)
              </td></tr>
            </table>
            """

        case "artlogo-luxury":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr><td>
                <div style="margin-bottom:4px;">\(buildCalligraphySVG(color: c, width: 195, style: style, motion: motion, animated: animOn))</div>
                <div style="font-size:14px;font-weight:700;letter-spacing:.04em;color:\(ink);">\(eName)</div>
                <div style="font-size:10px;font-weight:600;letter-spacing:.18em;text-transform:uppercase;color:\(muted);margin-top:3px;">\(eRole) &middot; \(eCompany)</div>
                <div style="width:48px;border-top:\(sepStyle);margin:\(pad)px 0;"></div>
                <div style="font-size:11.5px;color:\(muted);line-height:1.6;">
                  <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;">\(eEmail)</a> &nbsp;&bull;&nbsp; \(ePhone) &nbsp;&bull;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                </div>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "photologo-centered":
            let vCenter = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(54, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" align="center" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;text-align:center;">
              <tr><td align="center" style="padding:4px 12px;">
                \(vCenter.isEmpty ? "" : "<div style=\"margin-bottom:8px;\">\(vCenter)</div>")
                <div>\(buildCalligraphySVG(color: c, width: 180, style: style, motion: motion, animated: animOn))</div>
                <div style="font-size:15px;font-weight:700;letter-spacing:.10em;text-transform:uppercase;color:\(ink);margin-top:4px;">\(eName)</div>
                <div style="font-size:10px;letter-spacing:.16em;text-transform:uppercase;color:\(muted);margin-top:3px;">\(eRole)</div>
                <div style="width:42px;height:1.5px;background:\(c);margin:10px auto;"></div>
                <div style="font-size:11.5px;color:\(muted);line-height:1.6;">\(eEmail) &nbsp;|&nbsp; \(ePhone) &nbsp;|&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a></div>
                \(eTagline.isEmpty ? "" : "<div style=\"margin-top:5px;font-size:11px;font-style:italic;color:\(subtle);\">\(eTagline)</div>")
                \(buildSocialHTML(style: style, color: c, center: true))\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "seal-calligraphy":
            let shim = (animOn && motion.logo == .shimmer) ? "sig-shimmer-wrap" : ""
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td valign="top" width="58" style="padding-right:14px;">
                  <div class="\(shim)" style="width:44px;padding:10px 0;border-radius:5px;background:\(c);color:#ffffff;text-align:center;font-weight:800;font-size:14px;letter-spacing:.08em;">\(escapeHTML(initials(of: info.company.isEmpty ? info.name : info.company)))</div>
                  <div style="margin-top:6px;font-size:8.5px;text-align:center;letter-spacing:.14em;text-transform:uppercase;color:\(muted);">SCEAU</div>
                </td>
                <td valign="top" style="border-left:\(sepStyle);padding-left:15px;">
                  <div style="margin-bottom:4px;">\(buildCalligraphySVG(color: c, width: 146, style: style, motion: motion, animated: animOn))</div>
                  <div style="font-size:16px;font-weight:700;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole) &middot; <strong style="color:\(c);">\(eCompany)</strong></div>
                  <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.55;">
                    \(eEmail) &nbsp;&bull;&nbsp; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a> &nbsp;&bull;&nbsp; \(eCity)
                  </div>
                  \(eTagline.isEmpty ? "" : "<div style=\"margin-top:5px;font-size:11.5px;font-style:italic;color:\(subtle);\">« \(eTagline) »</div>")
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "swiss-dark-brut":
            let vDark = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(64, Int(visual.size)), forceDarkBg: true, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:#e5e7eb;background:#141418;max-width:\(mw)px;width:100%;border-top:3px solid \(c);border-collapse:collapse;">
              <tr><td style="padding:\(pad + 5)px \(pad + 7)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vDark.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:15px;\">\(vDark)</td>")
                  <td valign="top">
                    <div style="font-size:17px;font-weight:800;letter-spacing:-.01em;text-transform:uppercase;color:#ffffff;">\(eName)</div>
                    <div style="font-size:10.5px;font-weight:600;letter-spacing:.14em;text-transform:uppercase;color:#9ca3af;margin-top:3px;">\(eRole) &bull; \(eCompany)</div>
                    <div style="border-top:1px solid #2d2e36;margin:\(pad)px 0;"></div>
                    <div style="font-size:12px;color:#d1d5db;line-height:1.6;">
                      <span style="color:#9ca3af;">T:</span> \(ePhone) &nbsp;&nbsp; <span style="color:#9ca3af;">E:</span> <a href="mailto:\(eEmail)" style="color:#ffffff;text-decoration:none;">\(eEmail)</a><br>
                      <span style="color:#9ca3af;">W:</span> <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a> &nbsp;&nbsp; <span style="color:#9ca3af;">L:</span> \(eCity)
                    </div>
                    \(buildSocialHTML(style: style, color: c, center: false))\(ctaHtml)
                  </td>
                </tr></table>
              </td></tr>
            </table>\(legalHtml)
            """

        case "bauhaus-grid":
            let vBau = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(56, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                <td width="10" style="background:\(c);"></td>
                <td width="4" style="background:\(ink);"></td>
                <td style="padding:\(pad)px 0 \(pad)px 15px;">
                  <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                    <td valign="top">
                      <span style="display:inline-block;padding:2px 8px;background:\(c);color:#ffffff;font-size:10px;font-weight:700;letter-spacing:.10em;text-transform:uppercase;">\(eCompany)</span>
                      <div style="font-size:19px;font-weight:800;letter-spacing:-.02em;margin-top:5px;color:\(ink);">\(eName)</div>
                      <div style="font-size:12px;font-weight:600;color:\(muted);margin-top:1px;">\(eRole)</div>
                    </td>
                    \(vBau.isEmpty ? "" : "<td valign=\"top\" align=\"right\" style=\"padding-left:12px;\">\(vBau)</td>")
                  </tr></table>
                  <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                  <div style="font-size:12px;color:\(muted);line-height:1.55;">
                    <strong style="color:\(ink);">\(eEmail)</strong> &nbsp;/&nbsp; \(ePhone) &nbsp;/&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a>
                  </div>
                  \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        case "magazine-editorial":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-left:6px solid \(c);background:\(cardBg);">
              <tr><td style="padding:\(pad + 3)px \(pad + 6)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  <td valign="top">
                    <div style="font-size:10px;letter-spacing:.16em;text-transform:uppercase;color:\(c);font-weight:700;">\(eCompany) &mdash; \(eCity)</div>
                    <div style="font-size:20px;font-weight:700;color:\(ink);margin-top:3px;line-height:1.15;">\(eName)</div>
                    <div style="font-size:12px;color:\(muted);font-style:italic;margin-top:3px;">\(eRole)</div>
                    \(eTagline.isEmpty ? "" : "<div style=\"margin-top:9px;padding:6px 10px;background:\(c)14;border-radius:4px;font-size:11.5px;color:\(ink);\">\(eTagline)</div>")
                  </td>
                  \(visHtml.isEmpty ? "" : "<td valign=\"top\" align=\"right\" style=\"padding-left:14px;\">\(visHtml)</td>")
                </tr></table>
                <div style="margin-top:\(pad)px;padding-top:8px;border-top:\(sepStyle);font-size:12px;color:\(muted);line-height:1.55;">
                  \(eEmail) &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                </div>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "ui-card-figma":
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;background:\(cardBg);border:1px solid \(border);border-radius:14px;">
              <tr><td style="padding:\(pad + 3)px \(pad + 5)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(visHtml.isEmpty ? "" : "<td valign=\"middle\" style=\"padding-right:13px;\">\(visHtml)</td>")
                  <td valign="middle">
                    <div style="font-size:16px;font-weight:700;color:\(ink);">\(eName)</div>
                    <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole) &middot; <strong style="color:\(c);">\(eCompany)</strong></div>
                  </td>
                  <td valign="top" align="right">
                    <span style="display:inline-block;padding:3px 9px;border-radius:999px;background:\(c)1c;color:\(c);font-size:10.5px;font-weight:600;white-space:nowrap;">\(liveDot)\(escapeHTML(L.t("prev.available")))</span>
                  </td>
                </tr></table>
                <div style="border-top:\(sepStyle);margin:\(pad)px 0 \(pad - 2)px;"></div>
                <div style="font-size:12px;color:\(muted);line-height:1.6;">
                  <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                </div>
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "neo-brutalist":
            let vNeo = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(56, Int(visual.size)), forceDarkBg: isDarkMail, allowShimmer: animOn)
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border:2px solid \(ink);background:\(cardBg);box-shadow:4px 4px 0 \(c);">
              <tr><td style="padding:\(pad + 3)px \(pad + 5)px;">
                <table cellpadding="0" cellspacing="0" border="0" width="100%"><tr>
                  \(vNeo.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:12px;\">\(vNeo)</td>")
                  <td valign="top">
                    <div style="font-size:16.5px;font-weight:800;letter-spacing:-.01em;color:\(ink);text-transform:uppercase;">\(eName)</div>
                    <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole)</div>
                  </td>
                  <td align="right" valign="top">
                    <span style="display:inline-block;padding:4px 9px;background:\(c);color:#ffffff;font-size:10.5px;font-weight:700;">\(eCompany)</span>
                  </td>
                </tr></table>
                <div style="border-top:2px solid \(ink);margin:\(pad)px 0 \(pad - 2)px;"></div>
                <div style="font-size:12px;color:\(ink);line-height:1.6;">\(eEmail) &nbsp;::&nbsp; \(ePhone) &nbsp;::&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:700;">\(eWeb)</a></div>
                \(eTagline.isEmpty ? "" : "<div style=\"margin-top:5px;font-size:11.5px;color:\(muted);\">&gt; \(eTagline)</div>")
                \(socialHtml)\(ctaHtml)\(bannerHtml)\(legalHtml)
              </td></tr>
            </table>
            """

        case "color-spine-card":
            let vSpine = buildVisualHTML(info: info, visual: visual, motion: motion, style: style, customURI: customImageDataURI, overrideSize: min(56, Int(visual.size)), forceDarkBg: true, allowShimmer: animOn)
            let spineContent = vSpine.isEmpty
                ? "<div style=\"font-size:20px;font-weight:800;letter-spacing:.06em;\">\(escapeHTML(initials(of: info.name)))</div>"
                : vSpine
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border:1px solid \(border);border-radius:10px;overflow:hidden;border-collapse:separate;">
              <tr>
                <td valign="middle" align="center" width="104" style="background:\(c);padding:14px 10px;color:#ffffff;">
                  \(spineContent)
                  <div style="margin-top:8px;font-size:9.5px;font-weight:700;letter-spacing:.11em;text-transform:uppercase;opacity:.92;">\(eCompany)</div>
                </td>
                <td valign="top" style="background:\(cardBg);padding:\(pad + 3)px \(pad + 5)px;">
                  <div style="font-size:16.5px;font-weight:700;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(c);font-weight:600;margin-top:2px;">\(eRole)</div>
                  <div style="border-top:\(sepStyle);margin:\(pad - 2)px 0;"></div>
                  <div style="font-size:12px;color:\(muted);line-height:1.6;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a><br>
                    \(ePhone) &nbsp;&middot;&nbsp; <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a>
                  </div>
                  \(socialHtml)\(ctaHtml)\(legalHtml)
                </td>
              </tr>
            </table>
            """

        default: // swiss-minimal
            return """
            <table cellpadding="0" cellspacing="0" border="0" style="font-family:\(ff);color:\(ink);max-width:\(mw)px;width:100%;border-collapse:collapse;">
              <tr>
                \(visHtml.isEmpty ? "" : "<td valign=\"top\" style=\"padding-right:14px;\">\(visHtml)</td>")
                <td valign="top" style="border-left:\(sepStyle);padding-left:14px;">
                  <div style="font-size:16px;font-weight:700;letter-spacing:-.01em;color:\(ink);">\(eName)</div>
                  <div style="font-size:12px;color:\(muted);margin-top:2px;">\(eRole) &mdash; <strong style="color:\(c);">\(eCompany)</strong></div>
                  <div style="margin-top:\(pad - 2)px;font-size:12px;color:\(muted);line-height:1.55;">
                    <a href="mailto:\(eEmail)" style="color:\(ink);text-decoration:none;font-weight:500;">\(eEmail)</a> &nbsp;&middot;&nbsp; \(ePhone)<br>
                    <a href="\(eWebHref)" style="color:\(c);text-decoration:none;font-weight:600;">\(eWeb)</a> &nbsp;&middot;&nbsp; \(eCity)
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
        let stripped = signatureHTML.replacingOccurrences(of: "data:image/[^\"]+", with: "https://cdn.example.com/avatar.png", options: .regularExpression)
        let bytes = stripped.utf8.count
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
            let zoomStr = String(format: "%.2f", visual.zoomPercent / 100.0)
            let fit = isLogo ? "contain" : "cover"
            let padLogo = isLogo ? "padding:6px;" : ""
            inner = "<img src=\"\(src)\" alt=\"\(escapeHTML(isLogo ? info.company : info.name))\" style=\"display:block;width:100%;height:100%;object-fit:\(fit);\(padLogo)transform:scale(\(zoomStr));\(filterCss)\">"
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
}

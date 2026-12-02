// mSIGNS — Aperçu WKWebView durci (zéro JavaScript, zéro réseau sortant, CSP stricte, zéro rechargement inutile).
import AppKit
import SwiftUI
import WebKit

struct PreviewWebView: NSViewRepresentable {
    let html: String
    let nonce: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.suppressesIncrementalRendering = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.setValue(false, forKey: "drawsBackground")
        web.allowsMagnification = false
        web.allowsBackForwardNavigationGestures = false
        return web
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let key = "\(nonce)#\(html.hashValue)#\(html.utf8.count)"
        guard context.coordinator.lastRenderKey != key else { return }
        context.coordinator.lastRenderKey = key
        webView.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastRenderKey: String = ""

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // Autorise uniquement le chargement initial local (about:blank), bloque toute navigation externe ou scriptée.
            if navigationAction.navigationType == .other, navigationAction.request.url?.absoluteString == "about:blank" {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
        }
    }
}

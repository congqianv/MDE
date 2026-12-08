import AppKit
import SwiftUI
import WebKit

struct JSONWebCanvas: NSViewRepresentable {
    @ObservedObject var store: DocumentStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "jsonBridge")
        config.userContentController = contentController

        let webView = SeamlessWKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.setValue(false, forKey: "drawsBackground")
        if #available(macOS 12.0, *) {
            webView.underPageBackgroundColor = store.theme.nsBackgroundColor
        }

        context.coordinator.attach(webView: webView)

        let html = JSONHTMLBuilder.buildHTML(
            initialTheme: store.theme,
            initialMode: store.jsonMode
        )
        webView.loadHTMLString(html, baseURL: nil)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if #available(macOS 12.0, *) {
            webView.underPageBackgroundColor = store.theme.nsBackgroundColor
        }
        context.coordinator.syncIfNeeded(
            theme: store.theme,
            mode: store.jsonMode,
            revision: store.externalContentRevision,
            text: store.markdownText
        )
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private let store: DocumentStore
        private weak var webView: WKWebView?
        private var isEngineReady = false

        private var lastSyncedTheme: AppTheme?
        private var lastSyncedMode: JSONViewMode?
        private var lastSyncedRevision: Int = -1

        init(store: DocumentStore) {
            self.store = store
            super.init()

            store.onJSONFormatRequested = { [weak self] in
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.formatPretty();")
            }
            store.onJSONMinifyRequested = { [weak self] in
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.minifyJSON();")
            }
            store.onJSONExpandAllRequested = { [weak self] in
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.expandAll();")
            }
            store.onJSONCollapseAllRequested = { [weak self] in
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.collapseAll();")
            }
            store.onJSONSearchUpdated = { [weak self] query in
                let enc = Self.jsonLiteral(for: query)
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.search(\(enc));")
            }
            store.onJSONSearchStep = { [weak self] delta in
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.stepSearch(\(delta));")
            }
            store.onJSONScrollToPath = { [weak self] path in
                let enc = Self.jsonLiteral(for: path)
                self?.evaluateJS("window.MDEJSON && window.MDEJSON.scrollToPath(\(enc));")
            }
        }

        func attach(webView: WKWebView) {
            self.webView = webView
        }

        func syncIfNeeded(
            theme: AppTheme,
            mode: JSONViewMode,
            revision: Int,
            text: String
        ) {
            guard isEngineReady else { return }

            if lastSyncedTheme != theme {
                lastSyncedTheme = theme
                evaluateJS("window.MDEJSON && window.MDEJSON.setTheme('\(theme.rawValue)');")
            }

            if lastSyncedRevision != revision {
                lastSyncedRevision = revision
                let enc = Self.jsonLiteral(for: text)
                evaluateJS("window.MDEJSON && window.MDEJSON.setDocument(\(enc));")
            }

            if lastSyncedMode != mode {
                lastSyncedMode = mode
                evaluateJS("window.MDEJSON && window.MDEJSON.setMode('\(mode.rawValue)');")
            }
        }

        private func evaluateJS(_ script: String) {
            webView?.evaluateJavaScript(script, completionHandler: nil)
        }

        private static func jsonLiteral(for string: String) -> String {
            if let data = try? JSONEncoder().encode(string),
               let json = String(data: data, encoding: .utf8) {
                return json
            }
            return "\"\""
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "jsonBridge",
                  let dict = message.body as? [String: Any],
                  let type = dict["type"] as? String else {
                return
            }

            switch type {
            case "ready":
                isEngineReady = true
                lastSyncedTheme = store.theme
                lastSyncedMode = store.jsonMode
                lastSyncedRevision = store.externalContentRevision
                evaluateJS("window.MDEJSON.setTheme('\(store.theme.rawValue)');")
                let enc = Self.jsonLiteral(for: store.markdownText)
                evaluateJS("window.MDEJSON.setDocument(\(enc));")
                evaluateJS("window.MDEJSON.setMode('\(store.jsonMode.rawValue)');")

            case "contentChanged":
                if let text = dict["text"] as? String {
                    store.updateJSONFromEditor(text)
                }

            case "jsonValidation":
                let valid = (dict["valid"] as? Bool) ?? true
                let line = (dict["errorLine"] as? Int) ?? 0
                let msg = (dict["errorMessage"] as? String) ?? ""
                store.updateJSONValidation(isValid: valid, errorLine: line, errorMessage: msg)

            case "jsonOutline":
                if let rawItems = dict["items"] as? [[String: Any]] {
                    let parsed: [JSONOutlineItem] = rawItems.compactMap { item in
                        guard let path = item["path"] as? String,
                              let label = item["label"] as? String else { return nil }
                        let meta = (item["meta"] as? String) ?? ""
                        let level = (item["level"] as? Int) ?? 0
                        return JSONOutlineItem(id: path, path: path, label: label, meta: meta, level: level)
                    }
                    store.updateJSONOutline(parsed)
                }

            case "searchMatches":
                let total = (dict["total"] as? Int) ?? 0
                let current = (dict["current"] as? Int) ?? 0
                store.jsonSearchMatchCount = total
                store.jsonSearchCurrentIndex = current

            case "requestCodeMode":
                store.jsonMode = .code

            case "copyText":
                if let text = dict["text"] as? String {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(text, forType: .string)
                }

            default:
                break
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
                return
            }
            if let url = navigationAction.request.url, url.isFileURL {
                store.openURL(url)
            }
            decisionHandler(.cancel)
        }
    }
}

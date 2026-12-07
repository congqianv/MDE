import AppKit
import SwiftUI
import WebKit

final class SeamlessWKWebView: WKWebView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Let app-level menu shortcuts (⌘O, ⌘S, ⌘E, ⌘1/2/3, ⌘⇧L, ⌘\, ⌘N, ⌘Q, ⌘W) pass straight to NSMenu
        if event.modifierFlags.contains(.command) {
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            let appShortcuts: Set<String> = ["o", "s", "n", "e", "1", "2", "3", "l", "\\", "q", "w", "h", "m", "b", "i", "k"]
            if appShortcuts.contains(chars) {
                if NSApp.mainMenu?.performKeyEquivalent(with: event) == true {
                    return true
                }
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct MarkdownWebCanvas: NSViewRepresentable {
    @ObservedObject var store: DocumentStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "mdeBridge")
        config.userContentController = contentController

        let webView = SeamlessWKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false

        // Eliminate white flash before HTML paints by hiding default WebKit background
        webView.setValue(false, forKey: "drawsBackground")
        if #available(macOS 12.0, *) {
            webView.underPageBackgroundColor = store.theme.nsBackgroundColor
        }

        context.coordinator.attach(webView: webView)

        let html = EditorHTMLBuilder.buildHTML(initialTheme: store.theme, initialMode: store.mode)
        webView.loadHTMLString(html, baseURL: store.currentFileURL?.deletingLastPathComponent())
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if #available(macOS 12.0, *) {
            webView.underPageBackgroundColor = store.theme.nsBackgroundColor
        }
        context.coordinator.syncIfNeeded(
            theme: store.theme,
            mode: store.mode,
            revision: store.externalContentRevision,
            markdown: store.markdownText,
            fileURL: store.currentFileURL
        )
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private let store: DocumentStore
        private weak var webView: WKWebView?
        private var isEngineReady = false

        private var lastSyncedTheme: AppTheme?
        private var lastSyncedMode: EditorMode?
        private var lastSyncedRevision: Int = -1

        init(store: DocumentStore) {
            self.store = store
            super.init()

            store.onScrollToHeadingRequested = { [weak self] headingIdx in
                self?.evaluateJS("window.MDE && window.MDE.scrollToHeading(\(headingIdx));")
            }
            store.onFormattingCommandRequested = { [weak self] command in
                self?.evaluateJS("window.MDE && window.MDE.applyFormat('\(command.rawValue)');")
            }
        }

        func attach(webView: WKWebView) {
            self.webView = webView
        }

        func syncIfNeeded(
            theme: AppTheme,
            mode: EditorMode,
            revision: Int,
            markdown: String,
            fileURL: URL?
        ) {
            guard isEngineReady else { return }

            if lastSyncedTheme != theme {
                lastSyncedTheme = theme
                evaluateJS("window.MDE && window.MDE.setTheme('\(theme.rawValue)');")
            }

            if lastSyncedRevision != revision {
                lastSyncedRevision = revision
                pushDocument(markdown: markdown, fileURL: fileURL)
            }

            if lastSyncedMode != mode {
                lastSyncedMode = mode
                evaluateJS("window.MDE && window.MDE.setMode('\(mode.rawValue)');")
            }
        }

        private func pushDocument(markdown: String, fileURL: URL?) {
            let encodedMD = Self.jsonLiteral(for: markdown)
            let baseHref: String
            if let dirURL = fileURL?.deletingLastPathComponent() {
                var str = dirURL.absoluteString
                if !str.hasSuffix("/") { str += "/" }
                baseHref = str
            } else {
                baseHref = ""
            }
            let encodedBase = Self.jsonLiteral(for: baseHref)
            evaluateJS("window.MDE && window.MDE.setDocument(\(encodedMD), \(encodedBase));")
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

        // MARK: - WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "mdeBridge",
                  let dict = message.body as? [String: Any],
                  let type = dict["type"] as? String else {
                return
            }

            switch type {
            case "ready":
                isEngineReady = true
                lastSyncedTheme = store.theme
                lastSyncedMode = store.mode
                lastSyncedRevision = store.externalContentRevision
                evaluateJS("window.MDE.setTheme('\(store.theme.rawValue)');")
                pushDocument(markdown: store.markdownText, fileURL: store.currentFileURL)
                evaluateJS("window.MDE.setMode('\(store.mode.rawValue)');")

            case "contentChanged":
                if let updated = dict["markdown"] as? String {
                    store.updateMarkdownFromEditor(updated)
                }

            case "openLink":
                if let raw = dict["url"] as? String,
                   let url = URL(string: raw),
                   let scheme = url.scheme?.lowercased(),
                   ["http", "https", "mailto"].contains(scheme) {
                    NSWorkspace.shared.open(url)
                }

            default:
                break
            }
        }

        // Prevent arbitrary navigation away from the editor canvas when files/links are dragged onto WebView
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
                return
            }
            if let url = navigationAction.request.url {
                if url.isFileURL {
                    store.openURL(url)
                } else if let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) {
                    NSWorkspace.shared.open(url)
                }
            }
            decisionHandler(.cancel)
        }
    }
}

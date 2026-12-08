import AppKit
import SwiftUI
import WebKit

final class SeamlessWKWebView: WKWebView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Let app-level menu shortcuts pass straight to NSMenu (including ⌘V so native image paste runs first!)
        if event.modifierFlags.contains(.command) {
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            let appShortcuts: Set<String> = ["o", "s", "n", "e", "1", "2", "3", "l", "\\", "q", "w", "h", "m", "b", "i", "k", "v", "r", ",", "f"]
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
        config.setURLSchemeHandler(LocalImageSchemeHandler(), forURLScheme: LocalImageSchemeHandler.scheme)

        let webView = SeamlessWKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false

        // Eliminate white flash before HTML paints by hiding default WebKit background
        webView.setValue(false, forKey: "drawsBackground")
        if #available(macOS 12.0, *) {
            webView.underPageBackgroundColor = store.theme.nsBackgroundColor
        }

        context.coordinator.attach(webView: webView)

        let html = EditorHTMLBuilder.buildHTML(
            initialTheme: store.theme,
            initialMode: store.mode,
            pendingDirPath: store.pendingAssetsDirectory.path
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
            store.onInsertImageRequested = { [weak self] markdownPath, displayURL, altText in
                let encMd = Self.jsonLiteral(for: markdownPath)
                let encDisp = Self.jsonLiteral(for: displayURL)
                let encAlt = Self.jsonLiteral(for: altText)
                self?.evaluateJS("window.MDE && window.MDE.insertPastedImage(\(encMd), \(encDisp), \(encAlt));")
            }
            store.onBaseDirUpdatedAfterSave = { [weak self] baseDirPath, updatedMarkdown in
                let encDir = Self.jsonLiteral(for: baseDirPath)
                let encMd = Self.jsonLiteral(for: updatedMarkdown)
                self?.evaluateJS("window.MDE && window.MDE.setBaseDir(\(encDir), \(encMd));")
            }
            store.onExportPDFRequested = { [weak self] in
                self?.exportCurrentDocumentAsPDF()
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
            let baseDir = fileURL?.deletingLastPathComponent().path ?? ""
            let encodedBase = Self.jsonLiteral(for: baseDir)
            evaluateJS("window.MDE && window.MDE.setDocument(\(encodedMD), \(encodedBase));")
        }

        private func exportCurrentDocumentAsPDF() {
            guard let webView = self.webView else { return }
            webView.evaluateJavaScript("window.MDE ? window.MDE.renderPrintBody() : ''") { [weak self] result, _ in
                Task { @MainActor in
                    guard let self = self else { return }
                    let bodyHTML = (result as? String) ?? ""
                    PDFExporter.promptAndExport(
                        bodyHTML: bodyHTML,
                        documentTitle: self.store.displayTitle,
                        hostWindow: self.webView?.window
                    )
                }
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

            case "savePastedImage":
                if let b64 = dict["base64"] as? String,
                   let data = Data(base64Encoded: b64) {
                    let ext = (dict["ext"] as? String) ?? "png"
                    if let saved = store.savePastedImageData(data, preferredExtension: ext) {
                        store.onInsertImageRequested?(saved.markdownPath, saved.displayURL, "image")
                    }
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

import AppKit
import Foundation
import UniformTypeIdentifiers
import WebKit

@MainActor
public final class PDFExporter: NSObject, WKNavigationDelegate {
    private static var activeExporter: PDFExporter?

    private var printWebView: WKWebView?
    private weak var hostWindow: NSWindow?
    private var targetURL: URL?

    public static func promptAndExport(
        bodyHTML: String,
        documentTitle: String,
        hostWindow: NSWindow?
    ) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let baseName = (documentTitle as NSString).deletingPathExtension
        let safeBase = baseName.isEmpty ? "MDE导出" : baseName
        panel.nameFieldStringValue = "\(safeBase).pdf"
        panel.canCreateDirectories = true
        panel.prompt = "导出 PDF"

        guard panel.runModal() == .OK, let destinationURL = panel.url else {
            return
        }

        let exporter = PDFExporter()
        Self.activeExporter = exporter
        exporter.startExport(
            bodyHTML: bodyHTML,
            title: safeBase,
            to: destinationURL,
            hostWindow: hostWindow
        )
    }

    private func startExport(
        bodyHTML: String,
        title: String,
        to destinationURL: URL,
        hostWindow: NSWindow?
    ) {
        self.hostWindow = hostWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        self.targetURL = destinationURL

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(LocalImageSchemeHandler(), forURLScheme: LocalImageSchemeHandler.scheme)

        // Standard A4 point dimensions (595.28 x 841.89)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 595, height: 842), configuration: config)
        webView.navigationDelegate = self
        self.printWebView = webView

        let printHTML = EditorHTMLBuilder.buildPrintHTML(bodyHTML: bodyHTML, title: title)
        webView.loadHTMLString(printHTML, baseURL: nil)
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Wait for all local/remote images to finish decoding before generating PDF (max 3s guard)
        let waitImagesJS = """
        (function() {
          const imgs = Array.from(document.images || []);
          if (!imgs.length) return true;
          return Promise.race([
            Promise.all(imgs.map(img => img.complete ? Promise.resolve() : new Promise(res => {
              img.addEventListener('load', res, { once: true });
              img.addEventListener('error', res, { once: true });
            }))),
            new Promise(res => setTimeout(res, 3000))
          ]).then(() => true);
        })();
        """

        webView.callAsyncJavaScript(waitImagesJS, in: nil, in: .page) { [weak self] _ in
            Task { @MainActor in
                self?.runPrintToPDF()
            }
        }
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finishWithError("加载 PDF 排版视图失败：\(error.localizedDescription)")
    }

    private func runPrintToPDF() {
        guard let webView = printWebView, let destURL = targetURL else {
            finishWithError("导出上下文无效")
            return
        }

        let printInfo = NSPrintInfo()
        printInfo.paperSize = NSSize(width: 595.28, height: 841.89) // A4
        printInfo.topMargin = 36
        printInfo.bottomMargin = 36
        printInfo.leftMargin = 36
        printInfo.rightMargin = 36
        printInfo.orientation = .portrait
        printInfo.isHorizontallyCentered = false
        printInfo.isVerticallyCentered = false
        printInfo.jobDisposition = .save
        printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = destURL

        let op = webView.printOperation(with: printInfo)
        op.showsPrintPanel = false
        op.showsProgressPanel = false

        if let window = hostWindow {
            op.runModal(
                for: window,
                delegate: self,
                didRun: #selector(printOperationDidRun(_:success:contextInfo:)),
                contextInfo: nil
            )
        } else {
            // Fallback using WKWebView.createPDF when no window is attached
            let pdfConfig = WKPDFConfiguration()
            webView.createPDF(configuration: pdfConfig) { [weak self] result in
                Task { @MainActor in
                    switch result {
                    case .success(let data):
                        do {
                            try data.write(to: destURL, options: .atomic)
                            self?.finishSuccess(url: destURL)
                        } catch {
                            self?.finishWithError("写入 PDF 文件失败：\(error.localizedDescription)")
                        }
                    case .failure(let error):
                        self?.finishWithError("生成 PDF 失败：\(error.localizedDescription)")
                    }
                }
            }
        }
    }

    @objc private func printOperationDidRun(
        _ printOperation: NSPrintOperation,
        success: Bool,
        contextInfo: UnsafeMutableRawPointer?
    ) {
        if success, let url = targetURL, FileManager.default.fileExists(atPath: url.path) {
            finishSuccess(url: url)
        } else {
            finishWithError("导出 PDF 未完成，请检查目标路径写入权限。")
        }
    }

    private func finishSuccess(url: URL) {
        cleanup()
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func finishWithError(_ message: String) {
        cleanup()
        let alert = NSAlert()
        alert.messageText = "导出 PDF 失败"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "好的")
        alert.runModal()
    }

    private func cleanup() {
        printWebView?.navigationDelegate = nil
        printWebView = nil
        Self.activeExporter = nil
    }
}

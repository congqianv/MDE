import AppKit
import Combine
import Foundation
import PDFKit
import UniformTypeIdentifiers

public enum AppTheme: String, CaseIterable {
    case dark
    case light

    public var hexString: String {
        switch self {
        case .dark: return "#272727"
        case .light: return "#FFFFFF"
        }
    }

    public var nsBackgroundColor: NSColor {
        switch self {
        case .dark:
            return NSColor(srgbRed: 0x27 / 255.0, green: 0x27 / 255.0, blue: 0x27 / 255.0, alpha: 1.0)
        case .light:
            return NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        }
    }

    public var isDark: Bool { self == .dark }
}

public enum EditorMode: String, CaseIterable {
    case read
    case wysiwyg
    case split

    public var label: String {
        switch self {
        case .read: return "阅读"
        case .wysiwyg: return "编辑"
        case .split: return "分栏"
        }
    }
}

public enum SidebarTab: String, CaseIterable {
    case outline
    case files

    public var label: String {
        switch self {
        case .outline: return "大纲"
        case .files: return "文件"
        }
    }
}

public struct OutlineItem: Identifiable, Equatable {
    public let id: String
    public let level: Int
    public let title: String
    public let headingIndex: Int

    public init(id: String, level: Int, title: String, headingIndex: Int) {
        self.id = id
        self.level = level
        self.title = title
        self.headingIndex = headingIndex
    }
}

public struct FileNode: Identifiable, Equatable {
    public let id: String
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let children: [FileNode]
}

public enum JSONViewMode: String, CaseIterable {
    case tree
    case code

    public var label: String {
        switch self {
        case .tree: return "树形"
        case .code: return "源码"
        }
    }
}

public struct JSONOutlineItem: Identifiable, Equatable {
    public let id: String
    public let path: String
    public let label: String
    public let meta: String
    public let level: Int
}

public struct PDFOutlineNode: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let level: Int
    public let pageIndex: Int?
}

public enum FormattingCommand: String {
    case bold
    case italic
    case inlineCode
    case link
}

public enum InitialWindowKind {
    case recentHome
    case blankDocument
    case blankJSON
    case welcomeGuide
    case convertedMarkdown(content: String, suggestedFilename: String)
}

@MainActor
public final class DocumentStore: ObservableObject {
    private static let themeDefaultsKey = "mde.preferredTheme"
    private nonisolated static let markdownExtensions: Set<String> = ["md", "markdown", "mdown", "mkd", "mkdn"]

    @Published public var theme: AppTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Self.themeDefaultsKey)
            onThemeChanged?(theme)
        }
    }

    /// Opens in Pure Read mode by default, per product specification.
    @Published public var mode: EditorMode = .read
    /// Sidebar is hidden by default, only shown on demand (⌘\).
    @Published public var isSidebarVisible: Bool = false
    @Published public var sidebarTab: SidebarTab = .outline
    @Published public var isHoveringTopZone: Bool = false

    /// When true, this window displays the Recent Files startup screen instead of an editor/reader.
    @Published public var isShowingRecentHome: Bool = false
    /// When true, displays the floating Recent Files picker overlay above the current document.
    @Published public var isRecentPopoverVisible: Bool = false

    /// Measured directly from NSWindow's standard traffic-light buttons so title & controls align perfectly.
    @Published public var titlebarHeight: CGFloat = 28
    @Published public var trafficLightClearance: CGFloat = 76

    @Published public private(set) var currentFileURL: URL?
    @Published public private(set) var workspaceFolderURL: URL?
    @Published public private(set) var markdownText: String
    @Published public private(set) var outlineItems: [OutlineItem] = []
    @Published public private(set) var folderNodes: [FileNode] = []
    @Published public private(set) var isDirty: Bool = false
    @Published public private(set) var wordCount: Int = 0

    // PDF Reader & PDF-to-Markdown state
    @Published public private(set) var pdfDocument: PDFDocument?
    @Published public private(set) var pdfOutlineItems: [PDFOutlineNode] = []
    @Published public var pdfCurrentPageIndex: Int = 0
    @Published public private(set) var pdfPageCount: Int = 0
    @Published public var pdfInvertColorsInDark: Bool = false
    @Published public private(set) var isConvertingPDF: Bool = false
    @Published public private(set) var pdfConversionProgress: Double = 0
    @Published public var isPDFSearchVisible: Bool = false
    @Published public var pdfSearchQuery: String = "" {
        didSet {
            onPDFSearchUpdated?(pdfSearchQuery)
        }
    }
    @Published public var pdfSearchMatchCount: Int = 0
    @Published public var pdfSearchCurrentIndex: Int = 0

    public var isShowingPDF: Bool {
        pdfDocument != nil && !isShowingRecentHome
    }

    // JSON Preview & Editor state
    @Published public private(set) var isShowingJSON: Bool = false
    @Published public var jsonMode: JSONViewMode = .tree
    @Published public private(set) var jsonIsValid: Bool = true
    @Published public private(set) var jsonErrorLine: Int = 0
    @Published public private(set) var jsonErrorMessage: String = ""
    @Published public private(set) var jsonOutlineItems: [JSONOutlineItem] = []
    @Published public var isJSONSearchVisible: Bool = false
    @Published public var jsonSearchQuery: String = "" {
        didSet {
            onJSONSearchUpdated?(jsonSearchQuery)
        }
    }
    @Published public var jsonSearchMatchCount: Int = 0
    @Published public var jsonSearchCurrentIndex: Int = 0

    /// Revision counter incremented only when Swift loads/replaces external content (open/new),
    /// preventing feedback loops while typing inside the WebView.
    @Published public private(set) var externalContentRevision: Int = 0

    public var onThemeChanged: ((AppTheme) -> Void)?
    public var onDirtyStateChanged: ((Bool) -> Void)?
    public var onTitleChanged: ((String) -> Void)?
    public var onScrollToHeadingRequested: ((Int) -> Void)?
    public var onFormattingCommandRequested: ((FormattingCommand) -> Void)?
    public var onInsertImageRequested: ((String, String, String) -> Void)?
    public var onBaseDirUpdatedAfterSave: ((String, String) -> Void)?
    public var onExportPDFRequested: (() -> Void)?
    public var onNewWindowRequested: (() -> Void)?
    public var onOpenRecentInNewWindow: ((URL) -> Void)?
    public var onOpenSettingsRequested: (() -> Void)?
    public var onOpenConvertedMarkdownWindow: ((String, String) -> Void)?

    // PDFView control callbacks
    public var onPDFZoomIn: (() -> Void)?
    public var onPDFZoomOut: (() -> Void)?
    public var onPDFZoomReset: (() -> Void)?
    public var onPDFGoToPage: ((Int) -> Void)?
    public var onPDFSearchUpdated: ((String) -> Void)?
    public var onPDFSearchStep: ((Int) -> Void)?

    // JSONWebCanvas control callbacks
    public var onJSONFormatRequested: (() -> Void)?
    public var onJSONMinifyRequested: (() -> Void)?
    public var onJSONExpandAllRequested: (() -> Void)?
    public var onJSONCollapseAllRequested: (() -> Void)?
    public var onJSONSearchUpdated: ((String) -> Void)?
    public var onJSONSearchStep: ((Int) -> Void)?
    public var onJSONScrollToPath: ((String) -> Void)?

    public let pendingAssetsDirectory: URL

    private var savedBaselineText: String
    private var isShowingWelcomeGuide: Bool = true
    private var suggestedUntitledFilename: String?

    public var isUntouchedLauncherOrGuide: Bool {
        (isShowingRecentHome || isShowingWelcomeGuide) && currentFileURL == nil && !isDirty
    }

    public var isUntouchedWelcomeGuide: Bool {
        isShowingWelcomeGuide && currentFileURL == nil && !isDirty
    }

    public static let welcomeMarkdown = """
    # MDE

    极简、纯粹的原生 Markdown 阅读与编辑工具。打开即进入无干扰的**纯净阅读**模式。

    > 界面平时不展示任何工具栏与侧边栏；将鼠标移至窗口顶部即可浮现模式与深浅色控制。

    ## 常用快捷键

    | 快捷键 | 功能说明 |
    | :--- | :--- |
    | `⌘O` / `⌘⇧O` | 打开 `.md` 文件 / 打开文件夹目录 |
    | `⌘E` | 在 **纯净阅读** 与 **所见即所得编辑** 之间切换 |
    | `⌘1` / `⌘2` / `⌘3` | 纯净阅读 / 所见即所得 / 源码分栏 |
    | `⌘S` / `⌘⇧S` | 保存当前修改 / 另存为 |
    | `⌘⇧L` | 一键切换深色 `#272727` 与浅色 `#FFFFFF` |
    | `⌘\\` | 按需呼出或收起大纲与文件列表 |

    ## 排版预览

    - [x] 默认纯净阅读模式，锁定只读防误触
    - [x] 深色 `#272727` 与浅色 `#FFFFFF` 全窗一体无边框画布
    - [x] 支持拖拽 `.md` 文件或文件夹直接打开

    ```bash
    # 通过命令行或右键“打开方式”直接用 MDE 阅读
    open -a MDE README.md
    ```
    """

    public convenience init(blankDocument: Bool = false) {
        self.init(initialKind: blankDocument ? .blankDocument : .welcomeGuide)
    }

    public init(initialKind: InitialWindowKind) {
        if let raw = UserDefaults.standard.string(forKey: Self.themeDefaultsKey),
           let savedTheme = AppTheme(rawValue: raw) {
            self.theme = savedTheme
        } else {
            self.theme = .dark
        }
        self.pendingAssetsDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("mde-pending-assets", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: self.pendingAssetsDirectory,
            withIntermediateDirectories: true
        )

        switch initialKind {
        case .recentHome:
            self.isShowingRecentHome = true
            self.isShowingWelcomeGuide = false
            self.mode = .read
            self.markdownText = ""
            self.savedBaselineText = ""
            self.outlineItems = []
            self.wordCount = 0

        case .blankDocument:
            self.isShowingRecentHome = false
            self.isShowingWelcomeGuide = false
            self.isShowingJSON = false
            self.mode = .wysiwyg
            self.markdownText = ""
            self.savedBaselineText = ""
            self.outlineItems = []
            self.wordCount = 0

        case .blankJSON:
            let starter = "{\n  \n}"
            self.isShowingRecentHome = false
            self.isShowingWelcomeGuide = false
            self.isShowingJSON = true
            self.jsonMode = .code
            self.suggestedUntitledFilename = "未命名.json"
            self.markdownText = starter
            self.savedBaselineText = starter
            self.outlineItems = []
            self.wordCount = 0

        case .welcomeGuide:
            let initial = Self.welcomeMarkdown
            self.isShowingRecentHome = false
            self.isShowingWelcomeGuide = true
            self.mode = .read
            self.markdownText = initial
            self.savedBaselineText = initial
            self.outlineItems = Self.extractOutline(from: initial)
            self.wordCount = Self.computeWordCount(for: initial)

        case .convertedMarkdown(let content, let suggestedFilename):
            self.isShowingRecentHome = false
            self.isShowingWelcomeGuide = false
            self.suggestedUntitledFilename = suggestedFilename
            self.mode = .wysiwyg
            self.markdownText = content
            self.savedBaselineText = ""
            self.outlineItems = Self.extractOutline(from: content)
            self.wordCount = Self.computeWordCount(for: content)
            self.isDirty = !content.isEmpty
        }
    }

    public var displayTitle: String {
        if let url = currentFileURL {
            return url.lastPathComponent
        }
        if isShowingRecentHome {
            return "最近打开"
        }
        if let suggested = suggestedUntitledFilename, !suggested.isEmpty {
            return suggested
        }
        return isShowingWelcomeGuide ? "MDE 指南" : "未命名.md"
    }

    public func toggleTheme() {
        theme = (theme == .dark) ? .light : .dark
    }

    public func toggleReadEdit() {
        if isShowingJSON {
            jsonMode = (jsonMode == .tree) ? .code : .tree
            return
        }
        mode = (mode == .read) ? .wysiwyg : .read
    }

    // MARK: - JSON Actions

    public func updateJSONFromEditor(_ newText: String) {
        guard newText != markdownText else { return }
        markdownText = newText
        refreshDirtyFlag()
    }

    public func updateJSONValidation(isValid: Bool, errorLine: Int, errorMessage: String) {
        jsonIsValid = isValid
        jsonErrorLine = errorLine
        jsonErrorMessage = errorMessage
    }

    public func updateJSONOutline(_ items: [JSONOutlineItem]) {
        jsonOutlineItems = items
    }

    public func formatJSON() {
        guard isShowingJSON else { return }
        onJSONFormatRequested?()
    }

    public func minifyJSON() {
        guard isShowingJSON else { return }
        onJSONMinifyRequested?()
    }

    public func expandAllJSON() {
        guard isShowingJSON else { return }
        onJSONExpandAllRequested?()
    }

    public func collapseAllJSON() {
        guard isShowingJSON else { return }
        onJSONCollapseAllRequested?()
    }

    public func toggleJSONSearch() {
        guard isShowingJSON else { return }
        isJSONSearchVisible.toggle()
        if !isJSONSearchVisible {
            jsonSearchQuery = ""
        }
    }

    public func stepJSONSearch(delta: Int) {
        onJSONSearchStep?(delta)
    }

    public func scrollToJSONPath(_ path: String) {
        onJSONScrollToPath?(path)
    }

    public func toggleSidebar() {
        isSidebarVisible.toggle()
    }

    public func scrollToHeading(_ item: OutlineItem) {
        onScrollToHeadingRequested?(item.headingIndex)
    }

    public func triggerFormatting(_ command: FormattingCommand) {
        if mode == .read { return }
        onFormattingCommandRequested?(command)
    }

    public func requestExportPDF() {
        onExportPDFRequested?()
    }

    public func requestOpenSettings() {
        onOpenSettingsRequested?()
    }

    public func requestNewWindow() {
        if let openWindow = onNewWindowRequested {
            openWindow()
        } else {
            newDocument()
        }
    }

    public func toggleRecentPopover() {
        if isShowingRecentHome { return }
        isRecentPopoverVisible.toggle()
    }

    public func requestOpenRecentInNewWindow(_ url: URL) {
        if let handler = onOpenRecentInNewWindow {
            handler(url)
        } else {
            openURL(url)
        }
    }

    public func showWelcomeGuide() {
        pdfDocument = nil
        pdfOutlineItems = []
        pdfPageCount = 0
        isPDFSearchVisible = false
        isShowingJSON = false
        isJSONSearchVisible = false
        jsonOutlineItems = []
        suggestedUntitledFilename = nil
        isShowingRecentHome = false
        isShowingWelcomeGuide = true
        currentFileURL = nil
        markdownText = Self.welcomeMarkdown
        savedBaselineText = Self.welcomeMarkdown
        outlineItems = Self.extractOutline(from: Self.welcomeMarkdown)
        wordCount = Self.computeWordCount(for: Self.welcomeMarkdown)
        mode = .read
        refreshDirtyFlag()
        onTitleChanged?(displayTitle)
        externalContentRevision &+= 1
    }

    // MARK: - PDF Navigation & PDF-to-Markdown Conversion

    public func pdfZoomIn() { onPDFZoomIn?() }
    public func pdfZoomOut() { onPDFZoomOut?() }
    public func pdfZoomReset() { onPDFZoomReset?() }
    public func goToPDFPage(_ index: Int) { onPDFGoToPage?(index) }

    public func togglePDFSearch() {
        guard isShowingPDF else { return }
        isPDFSearchVisible.toggle()
        if !isPDFSearchVisible {
            pdfSearchQuery = ""
        }
    }

    public func stepPDFSearch(delta: Int) {
        onPDFSearchStep?(delta)
    }

    public func convertPDFToMarkdownInNewWindow() {
        guard let doc = pdfDocument, !isConvertingPDF else { return }
        let sourceURL = currentFileURL
        let baseName = sourceURL?.deletingPathExtension().lastPathComponent ?? "PDF导出"
        let suggestedName = "\(baseName).md"

        isConvertingPDF = true
        pdfConversionProgress = 0.05

        let progressHandler: @Sendable (Double) -> Void = { [weak self] ratio in
            Task { @MainActor in
                self?.pdfConversionProgress = ratio
            }
        }

        Task { @MainActor [weak self] in
            let markdown = await PDFToMarkdownConverter.convert(
                pdfURL: sourceURL,
                document: doc,
                progress: progressHandler
            )
            guard let self = self else { return }
            self.isConvertingPDF = false
            self.pdfConversionProgress = 0

            if markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.presentErrorAlert(
                    title: "未能从 PDF 提取到文字",
                    message: "该 PDF 可能受加密保护或未包含可识别的文字内容。"
                )
                return
            }

            if let openConverted = self.onOpenConvertedMarkdownWindow {
                openConverted(markdown, suggestedName)
            } else {
                self.pdfDocument = nil
                self.suggestedUntitledFilename = suggestedName
                self.replaceContent(markdown, fileURL: nil, resetModeToRead: false)
                self.mode = .wysiwyg
            }
        }
    }

    public func exportPDFToMarkdownFile() {
        guard let doc = pdfDocument, !isConvertingPDF else { return }
        let sourceURL = currentFileURL
        let baseName = sourceURL?.deletingPathExtension().lastPathComponent ?? "PDF导出"

        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = "\(baseName).md"
        panel.canCreateDirectories = true
        panel.prompt = "导出 Markdown"
        guard panel.runModal() == .OK, let destURL = panel.url else { return }

        isConvertingPDF = true
        pdfConversionProgress = 0.05

        let progressHandler: @Sendable (Double) -> Void = { [weak self] ratio in
            Task { @MainActor in
                self?.pdfConversionProgress = ratio
            }
        }

        Task { @MainActor [weak self] in
            let markdown = await PDFToMarkdownConverter.convert(
                pdfURL: sourceURL,
                document: doc,
                progress: progressHandler
            )
            guard let self = self else { return }
            self.isConvertingPDF = false
            self.pdfConversionProgress = 0

            do {
                try markdown.write(to: destURL, atomically: true, encoding: .utf8)
                RecentFilesStore.shared.record(destURL)
                self.requestOpenRecentInNewWindow(destURL)
            } catch {
                self.presentErrorAlert(title: "导出 Markdown 失败", message: error.localizedDescription)
            }
        }
    }

    private static func extractPDFOutline(from document: PDFDocument) -> [PDFOutlineNode] {
        guard let root = document.outlineRoot else { return [] }
        var nodes: [PDFOutlineNode] = []
        var counter = 0

        func walk(_ item: PDFOutline, level: Int) {
            for idx in 0..<item.numberOfChildren {
                guard let child = item.child(at: idx) else { continue }
                let label = (child.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !label.isEmpty {
                    let pageIdx: Int?
                    if let page = child.destination?.page {
                        let i = document.index(for: page)
                        pageIdx = (i == NSNotFound) ? nil : i
                    } else if let action = child.action as? PDFActionGoTo,
                              let page = action.destination.page {
                        let i = document.index(for: page)
                        pageIdx = (i == NSNotFound) ? nil : i
                    } else {
                        pageIdx = nil
                    }
                    nodes.append(
                        PDFOutlineNode(
                            id: "pdf-outline-\(counter)",
                            title: label,
                            level: level,
                            pageIndex: pageIdx
                        )
                    )
                    counter += 1
                }
                if child.numberOfChildren > 0 && level < 4 {
                    walk(child, level: level + 1)
                }
            }
        }

        walk(root, level: 0)
        return nodes
    }

    /// Persists a pasted image either directly to `<docDir>/assets/` (if the document has a file URL)
    /// or to `pendingAssetsDirectory` (`mde-pending://...`) until the new document is saved.
    public func savePastedImageData(
        _ data: Data,
        preferredExtension: String = "png"
    ) -> (markdownPath: String, displayURL: String)? {
        guard !data.isEmpty else { return nil }
        let ext = Self.sanitizedImageExtension(preferredExtension)
        let filename = Self.makeUniqueImageFilename(extension: ext)

        if let docURL = currentFileURL {
            let assetsDir = docURL.deletingLastPathComponent().appendingPathComponent("assets", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
                let destURL = assetsDir.appendingPathComponent(filename)
                try data.write(to: destURL, options: .atomic)
                let displayURL = LocalImageSchemeHandler.makeLocalURLString(forFilePath: destURL.path)
                return ("./assets/\(filename)", displayURL)
            } catch {
                presentErrorAlert(title: "保存粘贴图片失败", message: error.localizedDescription)
                return nil
            }
        } else {
            do {
                try FileManager.default.createDirectory(at: pendingAssetsDirectory, withIntermediateDirectories: true)
                let tempURL = pendingAssetsDirectory.appendingPathComponent(filename)
                try data.write(to: tempURL, options: .atomic)
                let displayURL = LocalImageSchemeHandler.makeLocalURLString(forFilePath: tempURL.path)
                return ("mde-pending://\(filename)", displayURL)
            } catch {
                presentErrorAlert(title: "缓存粘贴图片失败", message: error.localizedDescription)
                return nil
            }
        }
    }

    /// Moves pending pasted images (`mde-pending://...`) and any inline base64 data-URI images
    /// into `<targetDocumentDir>/assets/` and rewrites links to portable `./assets/<filename>`.
    public nonisolated static func materializePendingImages(
        in markdown: String,
        pendingDirectory: URL,
        targetDocumentURL: URL
    ) -> String {
        var result = markdown
        let assetsDir = targetDocumentURL.deletingLastPathComponent().appendingPathComponent("assets", isDirectory: true)
        var ensuredAssetsDir = false

        func ensureAssetsDir() -> Bool {
            if ensuredAssetsDir { return true }
            do {
                try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
                ensuredAssetsDir = true
                return true
            } catch {
                return false
            }
        }

        // 1. Materialize mde-pending://<filename>
        if let regex = try? NSRegularExpression(pattern: #"mde-pending://([A-Za-z0-9._-]+)"#) {
            let ns = result as NSString
            let matches = regex.matches(in: result, range: NSRange(location: 0, length: ns.length))
            // Replace in reverse order to preserve offsets
            for match in matches.reversed() {
                guard match.numberOfRanges >= 2 else { continue }
                let filename = ns.substring(with: match.range(at: 1))
                let sourceURL = pendingDirectory.appendingPathComponent(filename)
                guard FileManager.default.fileExists(atPath: sourceURL.path), ensureAssetsDir() else {
                    continue
                }
                let destURL = assetsDir.appendingPathComponent(filename)
                if !FileManager.default.fileExists(atPath: destURL.path) {
                    try? FileManager.default.copyItem(at: sourceURL, to: destURL)
                }
                if let swiftRange = Range(match.range, in: result) {
                    result.replaceSubrange(swiftRange, with: "./assets/\(filename)")
                }
            }
        }

        // 2. Materialize any inline data:image/<type>;base64,... URIs into ./assets/
        if let dataRegex = try? NSRegularExpression(pattern: #"data:image/([a-zA-Z0-9+.-]+);base64,([A-Za-z0-9+/=\s]+)"#) {
            let ns = result as NSString
            let matches = dataRegex.matches(in: result, range: NSRange(location: 0, length: ns.length))
            for match in matches.reversed() {
                guard match.numberOfRanges >= 3 else { continue }
                let rawType = ns.substring(with: match.range(at: 1)).lowercased()
                let rawBase64 = ns.substring(with: match.range(at: 2))
                    .replacingOccurrences(of: "\n", with: "")
                    .replacingOccurrences(of: "\r", with: "")
                    .replacingOccurrences(of: " ", with: "")
                guard let imgData = Data(base64Encoded: rawBase64), !imgData.isEmpty, ensureAssetsDir() else {
                    continue
                }
                let ext = sanitizedImageExtension(rawType)
                let filename = makeUniqueImageFilename(extension: ext)
                let destURL = assetsDir.appendingPathComponent(filename)
                if (try? imgData.write(to: destURL, options: .atomic)) != nil,
                   let swiftRange = Range(match.range, in: result) {
                    result.replaceSubrange(swiftRange, with: "./assets/\(filename)")
                }
            }
        }

        return result
    }

    private nonisolated static func sanitizedImageExtension(_ raw: String) -> String {
        let lower = raw.lowercased().replacingOccurrences(of: "jpeg", with: "jpg")
        let allowed: Set<String> = ["png", "jpg", "gif", "webp", "svg", "bmp"]
        return allowed.contains(lower) ? lower : "png"
    }

    private nonisolated static func makeUniqueImageFilename(extension ext: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let suffix = String(UUID().uuidString.prefix(6)).lowercased()
        return "image-\(stamp)-\(suffix).\(ext)"
    }

    /// Called when the user edits text inside WYSIWYG or Split view.
    public func updateMarkdownFromEditor(_ newText: String) {
        guard newText != markdownText else { return }
        if isShowingWelcomeGuide {
            isShowingWelcomeGuide = false
            savedBaselineText = ""
        }
        markdownText = newText
        outlineItems = Self.extractOutline(from: newText)
        wordCount = Self.computeWordCount(for: newText)
        refreshDirtyFlag()
    }

    /// Programmatically sets content (primarily for testing and file loading).
    public func replaceContent(_ text: String, fileURL: URL?, resetModeToRead: Bool = true) {
        pdfDocument = nil
        pdfOutlineItems = []
        pdfPageCount = 0
        isPDFSearchVisible = false
        isShowingJSON = false
        isJSONSearchVisible = false
        jsonOutlineItems = []
        if fileURL != nil {
            suggestedUntitledFilename = nil
        }
        currentFileURL = fileURL
        isShowingRecentHome = false
        isShowingWelcomeGuide = false
        isRecentPopoverVisible = false
        markdownText = text
        savedBaselineText = text
        outlineItems = Self.extractOutline(from: text)
        wordCount = Self.computeWordCount(for: text)
        if resetModeToRead {
            mode = .read
        }
        refreshDirtyFlag()
        onTitleChanged?(displayTitle)
        externalContentRevision &+= 1
    }

    private func refreshDirtyFlag() {
        let dirty: Bool
        if isShowingRecentHome || isShowingWelcomeGuide || isShowingPDF {
            dirty = false
        } else if currentFileURL != nil {
            dirty = (markdownText != savedBaselineText)
        } else {
            dirty = !markdownText.isEmpty
        }
        if dirty != isDirty {
            isDirty = dirty
            onDirtyStateChanged?(dirty)
        }
    }

    // MARK: - File & Folder Operations

    @discardableResult
    public func confirmDiscardIfNeeded() -> Bool {
        guard isDirty else { return true }
        let alert = NSAlert()
        alert.messageText = "文档「\(displayTitle)」有未保存的修改"
        alert.informativeText = "是否在继续前保存更改？"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "不保存")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            return saveDocument()
        case .alertSecondButtonReturn:
            return true
        default:
            return false
        }
    }

    public func newDocument() {
        guard confirmDiscardIfNeeded() else { return }
        currentFileURL = nil
        isShowingWelcomeGuide = false
        markdownText = ""
        savedBaselineText = ""
        outlineItems = []
        wordCount = 0
        mode = .wysiwyg
        refreshDirtyFlag()
        onTitleChanged?(displayTitle)
        externalContentRevision &+= 1
    }

    public func openFilePanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = Self.allowedMarkdownUTTypes()
        panel.prompt = "打开"
        if panel.runModal() == .OK, let url = panel.url {
            openURL(url)
        }
    }

    public func openFolderPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择文件夹"
        if panel.runModal() == .OK, let url = panel.url {
            loadWorkspaceFolder(url, revealSidebar: true)
        }
    }

    public func openURL(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
        if isDir.boolValue {
            loadWorkspaceFolder(url, revealSidebar: true)
            return
        }
        guard confirmDiscardIfNeeded() else { return }

        if url.pathExtension.lowercased() == "pdf" {
            guard let doc = PDFDocument(url: url) else {
                presentErrorAlert(title: "无法打开 PDF 文件", message: "文件可能已损坏或格式不受支持。")
                return
            }
            pdfDocument = doc
            pdfOutlineItems = Self.extractPDFOutline(from: doc)
            pdfPageCount = doc.pageCount
            pdfCurrentPageIndex = 0
            isPDFSearchVisible = false
            pdfSearchQuery = ""
            isShowingJSON = false
            isJSONSearchVisible = false
            jsonOutlineItems = []
            suggestedUntitledFilename = nil
            currentFileURL = url
            isShowingRecentHome = false
            isShowingWelcomeGuide = false
            isRecentPopoverVisible = false
            refreshDirtyFlag()
            onTitleChanged?(displayTitle)
            RecentFilesStore.shared.record(url)
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
            return
        }

        if Self.isJSONFile(url) {
            do {
                let data = try Data(contentsOf: url)
                let content = String(data: data, encoding: .utf8)
                    ?? String(data: data, encoding: .utf16)
                    ?? String(decoding: data, as: UTF8.self)

                pdfDocument = nil
                pdfOutlineItems = []
                pdfPageCount = 0
                isPDFSearchVisible = false
                isShowingJSON = true
                jsonMode = .tree
                isJSONSearchVisible = false
                jsonSearchQuery = ""
                suggestedUntitledFilename = nil
                currentFileURL = url
                isShowingRecentHome = false
                isShowingWelcomeGuide = false
                isRecentPopoverVisible = false
                markdownText = content
                savedBaselineText = content
                outlineItems = []
                wordCount = 0
                refreshDirtyFlag()
                onTitleChanged?(displayTitle)
                externalContentRevision &+= 1
                RecentFilesStore.shared.record(url)
                NSDocumentController.shared.noteNewRecentDocumentURL(url)

                let parentDir = url.deletingLastPathComponent()
                if workspaceFolderURL == nil || !url.path.hasPrefix(workspaceFolderURL!.path) {
                    loadWorkspaceFolder(parentDir, revealSidebar: false)
                }
            } catch {
                presentErrorAlert(title: "无法读取 JSON 文件", message: error.localizedDescription)
            }
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let content = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .utf16)
                ?? String(decoding: data, as: UTF8.self)

            replaceContent(content, fileURL: url, resetModeToRead: true)
            RecentFilesStore.shared.record(url)
            NSDocumentController.shared.noteNewRecentDocumentURL(url)

            let parentDir = url.deletingLastPathComponent()
            if workspaceFolderURL == nil || !url.path.hasPrefix(workspaceFolderURL!.path) {
                loadWorkspaceFolder(parentDir, revealSidebar: false)
            }
        } catch {
            presentErrorAlert(title: "无法读取文件", message: error.localizedDescription)
        }
    }

    public func loadWorkspaceFolder(_ folderURL: URL, revealSidebar: Bool) {
        workspaceFolderURL = folderURL
        folderNodes = Self.scanMarkdownTree(in: folderURL, depth: 0, maxDepth: 3)
        if revealSidebar {
            sidebarTab = .files
            isSidebarVisible = true
        }
    }

    @discardableResult
    public func saveDocument() -> Bool {
        if let url = currentFileURL {
            return writeCurrentContent(to: url)
        } else {
            return saveDocumentAs()
        }
    }

    @discardableResult
    public func saveDocumentAs() -> Bool {
        if isShowingPDF {
            exportPDFToMarkdownFile()
            return true
        }
        let panel = NSSavePanel()
        if isShowingJSON {
            panel.allowedContentTypes = [.json, .plainText]
            panel.nameFieldStringValue = currentFileURL?.lastPathComponent ?? suggestedUntitledFilename ?? "未命名.json"
        } else {
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
            panel.nameFieldStringValue = currentFileURL?.lastPathComponent ?? suggestedUntitledFilename ?? "未命名.md"
        }
        panel.canCreateDirectories = true
        panel.prompt = "保存"
        guard panel.runModal() == .OK, let targetURL = panel.url else {
            return false
        }
        return writeCurrentContent(to: targetURL)
    }

    private func writeCurrentContent(to url: URL) -> Bool {
        if isShowingJSON && !jsonIsValid {
            let alert = NSAlert()
            alert.messageText = "JSON 存在语法错误（第 \(jsonErrorLine) 行）"
            alert.informativeText = "\(jsonErrorMessage)\n\n是否仍按当前纯文本保存？"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "仍然保存")
            alert.addButton(withTitle: "取消")
            guard alert.runModal() == .alertFirstButtonReturn else {
                return false
            }
        }
        do {
            let finalMarkdown = isShowingJSON ? markdownText : Self.materializePendingImages(
                in: markdownText,
                pendingDirectory: pendingAssetsDirectory,
                targetDocumentURL: url
            )
            try finalMarkdown.write(to: url, atomically: true, encoding: .utf8)
            let contentChangedDuringSave = (finalMarkdown != markdownText)
            let dirChanged = (currentFileURL?.deletingLastPathComponent().standardizedFileURL != url.deletingLastPathComponent().standardizedFileURL)
            currentFileURL = url
            isShowingWelcomeGuide = false
            markdownText = finalMarkdown
            savedBaselineText = finalMarkdown
            if !isShowingJSON {
                outlineItems = Self.extractOutline(from: finalMarkdown)
                wordCount = Self.computeWordCount(for: finalMarkdown)
            }
            refreshDirtyFlag()
            onTitleChanged?(displayTitle)
            if !isShowingJSON && (contentChangedDuringSave || dirChanged) {
                onBaseDirUpdatedAfterSave?(url.deletingLastPathComponent().path, finalMarkdown)
            }
            RecentFilesStore.shared.record(url)
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
            if workspaceFolderURL == nil {
                loadWorkspaceFolder(url.deletingLastPathComponent(), revealSidebar: false)
            } else {
                folderNodes = Self.scanMarkdownTree(in: workspaceFolderURL!, depth: 0, maxDepth: 3)
            }
            return true
        } catch {
            presentErrorAlert(title: "保存失败", message: error.localizedDescription)
            return false
        }
    }

    private func presentErrorAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.runModal()
    }

    private static func allowedMarkdownUTTypes() -> [UTType] {
        var types: [UTType] = [.json, .pdf, .plainText]
        for ext in markdownExtensions {
            if let t = UTType(filenameExtension: ext), !types.contains(t) {
                types.insert(t, at: 0)
            }
        }
        if let jsonc = UTType(filenameExtension: "jsonc"), !types.contains(jsonc) {
            types.append(jsonc)
        }
        return types
    }

    // MARK: - Pure Parsing Helpers (Testable)

    public nonisolated static func isMarkdownFile(_ url: URL) -> Bool {
        markdownExtensions.contains(url.pathExtension.lowercased())
    }

    public nonisolated static func isJSONFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "json" || ext == "jsonc"
    }

    public nonisolated static func isSupportedDocumentFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return markdownExtensions.contains(ext) || ext == "pdf" || ext == "json" || ext == "jsonc"
    }

    public nonisolated static func extractOutline(from markdown: String) -> [OutlineItem] {
        var items: [OutlineItem] = []
        var inFence = false
        var fenceToken = ""
        var headingIdx = 0

        let lines = markdown.components(separatedBy: .newlines)
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                let marker = String(trimmed.prefix(3))
                if !inFence {
                    inFence = true
                    fenceToken = marker
                } else if marker == fenceToken {
                    inFence = false
                    fenceToken = ""
                }
                continue
            }
            if inFence { continue }

            // ATX Heading (# to ####)
            var hashCount = 0
            for ch in trimmed {
                if ch == "#" { hashCount += 1 } else { break }
            }
            if (1...4).contains(hashCount),
               trimmed.count > hashCount,
               trimmed[trimmed.index(trimmed.startIndex, offsetBy: hashCount)].isWhitespace {
                var titleText = String(trimmed.dropFirst(hashCount)).trimmingCharacters(in: .whitespaces)
                // Strip trailing closing hashes like "## Title ##"
                while titleText.hasSuffix("#") {
                    titleText.removeLast()
                }
                titleText = titleText
                    .trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "`", with: "")
                    .replacingOccurrences(of: "**", with: "")
                    .replacingOccurrences(of: "*", with: "")
                if !titleText.isEmpty {
                    items.append(
                        OutlineItem(
                            id: "h-\(headingIdx)",
                            level: hashCount,
                            title: titleText,
                            headingIndex: headingIdx
                        )
                    )
                    headingIdx += 1
                }
            } else if (5...6).contains(hashCount),
                      trimmed.count > hashCount,
                      trimmed[trimmed.index(trimmed.startIndex, offsetBy: hashCount)].isWhitespace {
                // Keep headingIndex aligned with H1..H6 DOM heading order
                headingIdx += 1
            }
        }
        return items
    }

    public nonisolated static func computeWordCount(for text: String) -> Int {
        var cjkCount = 0
        var asciiBuffer = ""
        var wordTokens = 0

        for scalar in text.unicodeScalars {
            if (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value)
                || (0xF900...0xFAFF).contains(scalar.value) {
                cjkCount += 1
                if !asciiBuffer.isEmpty {
                    wordTokens += 1
                    asciiBuffer.removeAll(keepingCapacity: true)
                }
            } else if CharacterSet.alphanumerics.contains(scalar) {
                asciiBuffer.unicodeScalars.append(scalar)
            } else {
                if !asciiBuffer.isEmpty {
                    wordTokens += 1
                    asciiBuffer.removeAll(keepingCapacity: true)
                }
            }
        }
        if !asciiBuffer.isEmpty {
            wordTokens += 1
        }
        return cjkCount + wordTokens
    }

    public nonisolated static func scanMarkdownTree(in directory: URL, depth: Int, maxDepth: Int) -> [FileNode] {
        guard depth <= maxDepth else { return [] }
        let ignoredDirs: Set<String> = ["node_modules", ".git", ".build", "dist", "DerivedData", ".swiftpm"]
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var folders: [FileNode] = []
        var files: [FileNode] = []

        for entry in entries {
            let name = entry.lastPathComponent
            if ignoredDirs.contains(name) { continue }
            let isDir = (try? entry.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir {
                let children = scanMarkdownTree(in: entry, depth: depth + 1, maxDepth: maxDepth)
                if !children.isEmpty {
                    folders.append(FileNode(
                        id: entry.path,
                        url: entry,
                        name: name,
                        isDirectory: true,
                        children: children
                    ))
                }
            } else if isSupportedDocumentFile(entry) {
                files.append(FileNode(
                    id: entry.path,
                    url: entry,
                    name: name,
                    isDirectory: false,
                    children: []
                ))
            }
        }

        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        files.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return folders + files
    }
}

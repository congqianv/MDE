import Foundation
#if canImport(XCTest)
import XCTest
@testable import MDE

final class DocumentStoreTests: XCTestCase {
    func testExtractOutlineSkipsCodeFences() {
        let md = """
        # 一级标题
        正文内容
        ```bash
        # 这是代码注释不是标题
        ```
        ## 二级标题 ##
        ### `带代码`的标题
        """
        let items = DocumentStore.extractOutline(from: md)
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items[0].level, 1)
        XCTAssertEqual(items[0].title, "一级标题")
        XCTAssertEqual(items[1].level, 2)
        XCTAssertEqual(items[1].title, "二级标题")
        XCTAssertEqual(items[2].level, 3)
        XCTAssertEqual(items[2].title, "带代码的标题")
    }

    func testWordCountHandlesMixedChineseAndEnglish() {
        let count = DocumentStore.computeWordCount(for: "你好 MDE world 2026")
        // 2 CJK chars ('你','好') + 3 alphanumeric words ('MDE','world','2026') = 5
        XCTAssertEqual(count, 5)
    }

    @MainActor
    func testDefaultStateIsPureReadAndSidebarHidden() {
        let store = DocumentStore()
        XCTAssertEqual(store.mode, .read)
        XCTAssertFalse(store.isSidebarVisible)
        XCTAssertFalse(store.isDirty)
        XCTAssertTrue(store.isUntouchedWelcomeGuide)

        let blankStore = DocumentStore(blankDocument: true)
        XCTAssertEqual(blankStore.mode, .wysiwyg)
        XCTAssertEqual(blankStore.markdownText, "")
        XCTAssertFalse(blankStore.isDirty)
        XCTAssertFalse(blankStore.isUntouchedWelcomeGuide)
    }

    func testSemanticVersionComparison() {
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "v1.0.5", than: "1.0.4"))
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "1.1.0", than: "1.0.99"))
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "v2.0", than: "1.9.9"))
        XCTAssertFalse(UpdateService.isVersionNewer(remote: "v1.0.4", than: "1.0.4"))
        XCTAssertFalse(UpdateService.isVersionNewer(remote: "v1.0.3", than: "1.0.4"))
    }

    func testMaterializePendingAndBase64ImagesOnSave() throws {
        let tmpRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("mde-test-\(UUID().uuidString)", isDirectory: true)
        let pendingDir = tmpRoot.appendingPathComponent("pending", isDirectory: true)
        let docDir = tmpRoot.appendingPathComponent("doc", isDirectory: true)
        try FileManager.default.createDirectory(at: pendingDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: docDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let samplePNG = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        try samplePNG.write(to: pendingDir.appendingPathComponent("image-pending-1.png"))

        let b64 = samplePNG.base64EncodedString()
        let rawMD = """
        # 图片测试

        ![pending](mde-pending://image-pending-1.png)

        ![inline](data:image/png;base64,\(b64))
        """

        let targetMD = docDir.appendingPathComponent("note.md")
        let rewritten = DocumentStore.materializePendingImages(
            in: rawMD,
            pendingDirectory: pendingDir,
            targetDocumentURL: targetMD
        )

        XCTAssertTrue(rewritten.contains("![pending](./assets/image-pending-1.png)"))
        XCTAssertFalse(rewritten.contains("mde-pending://"))
        XCTAssertFalse(rewritten.contains("data:image/png;base64,"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: docDir.appendingPathComponent("assets/image-pending-1.png").path))
    }

    func testPrintHTMLIncludesA4AndConstrainedTables() {
        let html = EditorHTMLBuilder.buildPrintHTML(
            bodyHTML: "<div class=\"table-wrap\"><table><tr><td>A</td></tr></table></div>",
            title: "测试文档"
        )
        XCTAssertTrue(html.contains("size: A4"))
        XCTAssertTrue(html.contains("overflow-wrap: break-word"))
        XCTAssertTrue(html.contains("<title>测试文档</title>"))
    }

    @MainActor
    func testRecentFilesStoreRecordsDedupsAndFilters() {
        let suiteName = "mde.test.recent.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let recent = RecentFilesStore(userDefaults: defaults)
        let urlA = URL(fileURLWithPath: "/tmp/notes/alpha.md")
        let urlB = URL(fileURLWithPath: "/tmp/docs/beta.md")

        recent.record(urlA)
        recent.record(urlB)
        recent.record(urlA) // Should move alpha.md to top without duplicating

        XCTAssertEqual(recent.items.count, 2)
        XCTAssertEqual(recent.items[0].name, "alpha.md")
        XCTAssertEqual(recent.items[1].name, "beta.md")
        XCTAssertEqual(recent.filtered(by: "docs").count, 1)
        XCTAssertEqual(recent.filtered(by: "docs").first?.name, "beta.md")

        recent.remove(path: urlA.standardizedFileURL.path)
        XCTAssertEqual(recent.items.count, 1)

        recent.clearAll()
        XCTAssertTrue(recent.items.isEmpty)
    }

    @MainActor
    func testAppPreferencesPersistsCloseBehavior() {
        let suiteName = "mde.test.prefs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs1 = AppPreferences(userDefaults: defaults)
        XCTAssertEqual(prefs1.closeBehavior, .ask)

        prefs1.closeBehavior = .minimize
        let prefs2 = AppPreferences(userDefaults: defaults)
        XCTAssertEqual(prefs2.closeBehavior, .minimize)

        prefs2.closeBehavior = .closeWindow
        let prefs3 = AppPreferences(userDefaults: defaults)
        XCTAssertEqual(prefs3.closeBehavior, .closeWindow)
    }

    @MainActor
    func testPDFSupportAndSmartLineJoining() {
        XCTAssertTrue(DocumentStore.isSupportedDocumentFile(URL(fileURLWithPath: "/tmp/report.pdf")))
        XCTAssertTrue(DocumentStore.isSupportedDocumentFile(URL(fileURLWithPath: "/tmp/readme.md")))
        XCTAssertFalse(DocumentStore.isSupportedDocumentFile(URL(fileURLWithPath: "/tmp/archive.zip")))

        XCTAssertEqual(PDFToMarkdownConverter.smartJoinLines("中文第一行", "继续第二行"), "中文第一行继续第二行")
        XCTAssertEqual(PDFToMarkdownConverter.smartJoinLines("implemen-", "tation"), "implementation")
        XCTAssertEqual(PDFToMarkdownConverter.smartJoinLines("hello", "world"), "hello world")

        let converted = DocumentStore(
            initialKind: .convertedMarkdown(content: "# 转换结果", suggestedFilename: "报告.md")
        )
        XCTAssertEqual(converted.mode, .wysiwyg)
        XCTAssertEqual(converted.displayTitle, "报告.md")
        XCTAssertTrue(converted.isDirty)
        XCTAssertFalse(converted.isShowingPDF)
    }

    @MainActor
    func testJSONDocumentSupportAndModeToggle() {
        XCTAssertTrue(DocumentStore.isJSONFile(URL(fileURLWithPath: "/tmp/config.json")))
        XCTAssertTrue(DocumentStore.isJSONFile(URL(fileURLWithPath: "/tmp/settings.jsonc")))
        XCTAssertTrue(DocumentStore.isSupportedDocumentFile(URL(fileURLWithPath: "/tmp/config.json")))

        let jsonStore = DocumentStore(initialKind: .blankJSON)
        XCTAssertTrue(jsonStore.isShowingJSON)
        XCTAssertEqual(jsonStore.jsonMode, .code)
        XCTAssertEqual(jsonStore.displayTitle, "未命名.json")
        jsonStore.toggleReadEdit()
        XCTAssertEqual(jsonStore.jsonMode, .tree)

        let html = JSONHTMLBuilder.buildHTML(initialTheme: .dark, initialMode: .code)
        XCTAssertTrue(html.contains("line-height: 1.52"))
        XCTAssertTrue(html.contains("class=\"ig\""))
    }
}
#endif

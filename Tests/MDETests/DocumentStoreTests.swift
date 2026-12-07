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
    }

    func testSemanticVersionComparison() {
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "v1.0.5", than: "1.0.4"))
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "1.1.0", than: "1.0.99"))
        XCTAssertTrue(UpdateService.isVersionNewer(remote: "v2.0", than: "1.9.9"))
        XCTAssertFalse(UpdateService.isVersionNewer(remote: "v1.0.4", than: "1.0.4"))
        XCTAssertFalse(UpdateService.isVersionNewer(remote: "v1.0.3", than: "1.0.4"))
    }
}
#endif

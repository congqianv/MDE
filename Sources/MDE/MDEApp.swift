import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let updater = UpdateService()
    private var windowControllers: [MainWindowController] = []
    private var settingsWindowController: SettingsWindowController?
    private var pendingOpenURLs: [URL] = []
    private var hasFinishedLaunching = false
    private var openedViaLaunchEvent = false
    private var isBroadcastingTheme = false

    private var activeWindowController: MainWindowController? {
        if let keyWin = NSApp.keyWindow,
           let matched = windowControllers.first(where: { $0.window === keyWin }) {
            return matched
        }
        if let mainWin = NSApp.mainWindow,
           let matched = windowControllers.first(where: { $0.window === mainWin }) {
            return matched
        }
        return windowControllers.last
    }

    private var activeStore: DocumentStore? {
        activeWindowController?.store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()

        updater.confirmBeforeRestart = { [weak self] in
            self?.confirmDiscardAllWindows() ?? true
        }
        updater.currentOpenFilePathProvider = { [weak self] in
            self?.activeStore?.currentFileURL?.path
        }

        hasFinishedLaunching = true

        // Handle files passed via CLI arguments or Finder Open With
        let cliPaths = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-") }
        let initialURLs: [URL] = cliPaths.compactMap { path in
            let expanded = (path as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }

        if !initialURLs.isEmpty {
            for url in initialURLs {
                openURLInAppropriateWindow(url)
            }
        } else if !pendingOpenURLs.isEmpty {
            let queued = pendingOpenURLs
            pendingOpenURLs.removeAll()
            for url in queued {
                openURLInAppropriateWindow(url)
            }
        } else if !openedViaLaunchEvent && windowControllers.isEmpty {
            // Defer one runloop turn so late-arriving Finder kAEOpenDocuments events
            // open the target file directly without flashing the Recent Files window first.
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if !self.openedViaLaunchEvent && self.windowControllers.isEmpty {
                    _ = self.createWindow(initialKind: .recentHome, cascadeFrom: nil)
                }
            }
        }

        NSApp.activate(ignoringOtherApps: true)
        updater.startAutomaticChecks()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard !urls.isEmpty else { return }
        openedViaLaunchEvent = true
        if !hasFinishedLaunching {
            pendingOpenURLs.append(contentsOf: urls)
            return
        }
        for url in urls {
            openURLInAppropriateWindow(url)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        let url = URL(fileURLWithPath: filename)
        application(sender, open: [url])
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        windowControllers.isEmpty
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            // Restore minimized window first; otherwise open a fresh Recent Files window
            if let minimized = windowControllers.last(where: { $0.window?.isMiniaturized == true }),
               let win = minimized.window {
                win.deminiaturize(nil)
                win.makeKeyAndOrderFront(nil)
            } else if let existing = windowControllers.last?.window {
                existing.makeKeyAndOrderFront(nil)
            } else {
                _ = createWindow(initialKind: .recentHome, cascadeFrom: nil)
            }
        }
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if updater.isTerminatingForUpdate {
            return .terminateNow
        }
        return confirmDiscardAllWindows() ? .terminateNow : .terminateCancel
    }

    // MARK: - Multi-Window Management

    @discardableResult
    private func createWindow(initialKind: InitialWindowKind, cascadeFrom referenceWindow: NSWindow?) -> MainWindowController {
        let store = DocumentStore(initialKind: initialKind)
        let wc = MainWindowController(store: store, updater: updater)

        store.onNewWindowRequested = { [weak self, weak wc] in
            self?.createWindow(initialKind: .blankDocument, cascadeFrom: wc?.window)
        }

        store.onOpenRecentInNewWindow = { [weak self, weak wc] url in
            self?.openRecentFileInNewWindow(url, cascadeFrom: wc?.window)
        }

        store.onOpenSettingsRequested = { [weak self] in
            self?.actionOpenSettings()
        }

        store.onOpenConvertedMarkdownWindow = { [weak self, weak wc] markdown, suggestedName in
            self?.createWindow(
                initialKind: .convertedMarkdown(content: markdown, suggestedFilename: suggestedName),
                cascadeFrom: wc?.window
            )
        }

        wc.onWindowClosed = { [weak self] closed in
            self?.windowControllers.removeAll { $0 === closed }
        }

        wc.onThemeSynced = { [weak self] newTheme, source in
            guard let self = self, !self.isBroadcastingTheme else { return }
            self.isBroadcastingTheme = true
            defer { self.isBroadcastingTheme = false }
            for controller in self.windowControllers where controller !== source {
                if controller.store.theme != newTheme {
                    controller.store.theme = newTheme
                }
            }
            self.settingsWindowController?.applyTheme(newTheme)
        }

        if let ref = referenceWindow {
            wc.cascadePosition(from: ref)
        }

        windowControllers.append(wc)
        wc.showWindow(nil)
        wc.window?.makeKeyAndOrderFront(nil)
        return wc
    }

    private func openRecentFileInNewWindow(_ url: URL, cascadeFrom referenceWindow: NSWindow?) {
        let standardized = url.standardizedFileURL
        if let existing = windowControllers.first(where: { $0.store.currentFileURL?.standardizedFileURL == standardized }) {
            existing.window?.makeKeyAndOrderFront(nil)
            return
        }
        let wc = createWindow(initialKind: .blankDocument, cascadeFrom: referenceWindow)
        wc.store.openURL(url)
    }

    private func openURLInAppropriateWindow(_ url: URL) {
        let standardized = url.standardizedFileURL
        // Focus existing window if this exact file is already open
        if let existing = windowControllers.first(where: { $0.store.currentFileURL?.standardizedFileURL == standardized }) {
            existing.window?.makeKeyAndOrderFront(nil)
            return
        }

        // Reuse any untouched launcher/welcome window; otherwise open in a dedicated new window
        let reusable = (activeWindowController?.store.isUntouchedLauncherOrGuide == true ? activeWindowController : nil)
            ?? windowControllers.first(where: { $0.store.isUntouchedLauncherOrGuide })
        if let reusable = reusable {
            reusable.store.openURL(url)
            reusable.window?.makeKeyAndOrderFront(nil)
        } else {
            let wc = createWindow(initialKind: .blankDocument, cascadeFrom: activeWindowController?.window)
            wc.store.openURL(url)
        }
    }

    private func confirmDiscardAllWindows() -> Bool {
        for wc in windowControllers where wc.store.isDirty {
            wc.window?.makeKeyAndOrderFront(nil)
            if !wc.store.confirmDiscardIfNeeded() {
                return false
            }
        }
        return true
    }

    // MARK: - Menu Actions

    @objc private func actionCheckForUpdates() {
        Task { @MainActor in
            await updater.checkForUpdates(userInitiated: true)
        }
    }

    @objc private func actionOpenSettings() {
        if settingsWindowController == nil {
            let currentTheme = activeStore?.theme ?? DocumentStore(initialKind: .recentHome).theme
            settingsWindowController = SettingsWindowController(
                preferences: AppPreferences.shared,
                updater: updater,
                initialTheme: currentTheme,
                themeProvider: { [weak self] in
                    self?.activeStore?.theme ?? .dark
                },
                onSelectTheme: { [weak self] newTheme in
                    guard let self = self else { return }
                    self.isBroadcastingTheme = true
                    defer { self.isBroadcastingTheme = false }
                    for controller in self.windowControllers {
                        if controller.store.theme != newTheme {
                            controller.store.theme = newTheme
                        }
                    }
                    UserDefaults.standard.set(newTheme.rawValue, forKey: "mde.preferredTheme")
                }
            )
        }
        settingsWindowController?.present()
    }

    /// Always opens a brand-new blank editor window without replacing current window content.
    @objc private func actionNewDocument() {
        _ = createWindow(initialKind: .blankDocument, cascadeFrom: activeWindowController?.window)
    }

    @objc private func actionNewJSONDocument() {
        _ = createWindow(initialKind: .blankJSON, cascadeFrom: activeWindowController?.window)
    }

    @objc private func actionToggleRecentPopover() {
        if let store = activeStore {
            store.toggleRecentPopover()
        } else {
            _ = createWindow(initialKind: .recentHome, cascadeFrom: nil)
        }
    }

    @objc private func actionOpenFile() {
        let targetStore = activeStore ?? createWindow(initialKind: .recentHome, cascadeFrom: nil).store
        targetStore.openFilePanel()
    }

    @objc private func actionOpenFolder() {
        let targetStore = activeStore ?? createWindow(initialKind: .recentHome, cascadeFrom: nil).store
        targetStore.openFolderPanel()
    }

    @objc private func actionSave() { _ = activeStore?.saveDocument() }
    @objc private func actionSaveAs() { _ = activeStore?.saveDocumentAs() }
    @objc private func actionExportPDF() { activeStore?.requestExportPDF() }
    @objc private func actionConvertPDFToMarkdown() { activeStore?.convertPDFToMarkdownInNewWindow() }
    @objc private func actionExportPDFToMarkdown() { activeStore?.exportPDFToMarkdownFile() }
    @objc private func actionFindInDocument() {
        guard let store = activeStore else { return }
        if store.isShowingPDF {
            store.togglePDFSearch()
        } else if store.isShowingJSON {
            store.toggleJSONSearch()
        }
    }

    @objc private func actionFormatJSON() { activeStore?.formatJSON() }
    @objc private func actionMinifyJSON() { activeStore?.minifyJSON() }
    @objc private func actionZoomIn() { activeStore?.pdfZoomIn() }
    @objc private func actionZoomOut() { activeStore?.pdfZoomOut() }
    @objc private func actionZoomReset() { activeStore?.pdfZoomReset() }

    @objc private func actionPaste() {
        if let store = activeStore,
           store.mode != .read,
           let (imgData, ext) = Self.extractImageFromPasteboard() {
            if let saved = store.savePastedImageData(imgData, preferredExtension: ext) {
                store.onInsertImageRequested?(saved.markdownPath, saved.displayURL, "image")
                return
            }
        }
        NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
    }

    private static func extractImageFromPasteboard() -> (Data, String)? {
        let pb = NSPasteboard.general
        let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "bmp", "heic", "tiff", "tif"]

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           urls.count == 1,
           let fileURL = urls.first,
           imageExtensions.contains(fileURL.pathExtension.lowercased()),
           let fileData = try? Data(contentsOf: fileURL) {
            let ext = fileURL.pathExtension.lowercased()
            if ext == "tiff" || ext == "tif" || ext == "heic" {
                if let png = convertImageDataToPNG(fileData) {
                    return (png, "png")
                }
            }
            return (fileData, ext)
        }

        if let pngData = pb.data(forType: .png), !pngData.isEmpty {
            return (pngData, "png")
        }
        if let tiffData = pb.data(forType: .tiff), !tiffData.isEmpty {
            if let plain = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !plain.isEmpty,
               !plain.hasPrefix("http://"),
               !plain.hasPrefix("https://"),
               !imageExtensions.contains((plain as NSString).pathExtension.lowercased()) {
                return nil
            }
            if let pngData = convertImageDataToPNG(tiffData) {
                return (pngData, "png")
            }
        }
        return nil
    }

    private static func convertImageDataToPNG(_ data: Data) -> Data? {
        guard let image = NSImage(data: data),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .png, properties: [:])
    }

    @objc private func actionToggleReadEdit() { activeStore?.toggleReadEdit() }
    @objc private func actionModeRead() {
        guard let store = activeStore else { return }
        if store.isShowingJSON {
            store.jsonMode = .tree
        } else {
            store.mode = .read
        }
    }
    @objc private func actionModeWysiwyg() {
        guard let store = activeStore else { return }
        if store.isShowingJSON {
            store.jsonMode = .code
        } else {
            store.mode = .wysiwyg
        }
    }
    @objc private func actionModeSplit() { activeStore?.mode = .split }
    @objc private func actionToggleTheme() { activeStore?.toggleTheme() }
    @objc private func actionToggleSidebar() { activeStore?.toggleSidebar() }

    @objc private func actionFormatBold() { activeStore?.triggerFormatting(.bold) }
    @objc private func actionFormatItalic() { activeStore?.triggerFormatting(.italic) }
    @objc private func actionFormatInlineCode() { activeStore?.triggerFormatting(.inlineCode) }
    @objc private func actionFormatLink() { activeStore?.triggerFormatting(.link) }

    // MARK: - Native macOS Menu Bar

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 MDE", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(withTitle: "检查更新…", action: #selector(actionCheckForUpdates), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "设置…", action: #selector(actionOpenSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 MDE", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "全部显示", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 MDE", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // 2. File Menu
        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "文件")
        fileMenuItem.submenu = fileMenu

        fileMenu.addItem(withTitle: "新建文档", action: #selector(actionNewDocument), keyEquivalent: "n")
        let newJSON = fileMenu.addItem(withTitle: "新建 JSON 文档", action: #selector(actionNewJSONDocument), keyEquivalent: "N")
        newJSON.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(withTitle: "打开文件…", action: #selector(actionOpenFile), keyEquivalent: "o")
        let openFolder = fileMenu.addItem(withTitle: "打开文件夹…", action: #selector(actionOpenFolder), keyEquivalent: "O")
        openFolder.keyEquivalentModifierMask = [.command, .shift]
        let openRecent = fileMenu.addItem(withTitle: "最近打开…", action: #selector(actionToggleRecentPopover), keyEquivalent: "R")
        openRecent.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "保存", action: #selector(actionSave), keyEquivalent: "s")
        let saveAs = fileMenu.addItem(withTitle: "另存为…", action: #selector(actionSaveAs), keyEquivalent: "S")
        saveAs.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(.separator())
        let exportPDF = fileMenu.addItem(withTitle: "导出为 PDF…", action: #selector(actionExportPDF), keyEquivalent: "E")
        exportPDF.keyEquivalentModifierMask = [.command, .shift]
        let convertMD = fileMenu.addItem(withTitle: "将 PDF 转为 Markdown 编辑", action: #selector(actionConvertPDFToMarkdown), keyEquivalent: "M")
        convertMD.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(withTitle: "将 PDF 导出为 Markdown 文件…", action: #selector(actionExportPDFToMarkdown), keyEquivalent: "")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        // 3. Edit Menu
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenuItem.submenu = editMenu

        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(actionPaste), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "查找…", action: #selector(actionFindInDocument), keyEquivalent: "f")
        let fmtJSON = editMenu.addItem(withTitle: "格式化 JSON", action: #selector(actionFormatJSON), keyEquivalent: "F")
        fmtJSON.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(withTitle: "压缩 JSON", action: #selector(actionMinifyJSON), keyEquivalent: "")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "加粗", action: #selector(actionFormatBold), keyEquivalent: "b")
        editMenu.addItem(withTitle: "斜体", action: #selector(actionFormatItalic), keyEquivalent: "i")
        editMenu.addItem(withTitle: "插入链接", action: #selector(actionFormatLink), keyEquivalent: "k")
        let inlineCode = editMenu.addItem(withTitle: "行内代码", action: #selector(actionFormatInlineCode), keyEquivalent: "K")
        inlineCode.keyEquivalentModifierMask = [.command, .shift]

        // 4. View Menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "视图")
        viewMenuItem.submenu = viewMenu

        viewMenu.addItem(withTitle: "切换阅读 / 编辑", action: #selector(actionToggleReadEdit), keyEquivalent: "e")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "纯净阅读", action: #selector(actionModeRead), keyEquivalent: "1")
        viewMenu.addItem(withTitle: "所见即所得编辑", action: #selector(actionModeWysiwyg), keyEquivalent: "2")
        viewMenu.addItem(withTitle: "源码分栏", action: #selector(actionModeSplit), keyEquivalent: "3")
        viewMenu.addItem(.separator())
        let toggleThemeItem = viewMenu.addItem(withTitle: "切换深浅色主题 (#272727 / #FFF)", action: #selector(actionToggleTheme), keyEquivalent: "L")
        toggleThemeItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(withTitle: "显示 / 隐藏大纲与目录", action: #selector(actionToggleSidebar), keyEquivalent: "\\")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "PDF 放大", action: #selector(actionZoomIn), keyEquivalent: "=")
        viewMenu.addItem(withTitle: "PDF 缩小", action: #selector(actionZoomOut), keyEquivalent: "-")
        viewMenu.addItem(withTitle: "PDF 适应窗口", action: #selector(actionZoomReset), keyEquivalent: "0")

        // 5. Window Menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }
}

@main
struct MDEEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = DocumentStore()
    let updater = UpdateService()
    private var windowController: MainWindowController?
    private var pendingOpenURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()

        updater.confirmBeforeRestart = { [weak self] in
            self?.store.confirmDiscardIfNeeded() ?? true
        }
        updater.currentOpenFilePathProvider = { [weak self] in
            self?.store.currentFileURL?.path
        }

        let wc = MainWindowController(store: store, updater: updater)
        self.windowController = wc
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Start background automatic update detection
        updater.startAutomaticChecks()

        // Handle file passed via CLI arguments (e.g. `./MDE README.md`)
        let cliPaths = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-") }
        if let firstPath = cliPaths.first {
            let expanded = (firstPath as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded)
            if FileManager.default.fileExists(atPath: url.path) {
                store.openURL(url)
            }
        } else if let pending = pendingOpenURLs.first {
            store.openURL(pending)
            pendingOpenURLs.removeAll()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        if windowController != nil {
            store.openURL(first)
        } else {
            pendingOpenURLs.append(first)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if updater.isTerminatingForUpdate {
            return .terminateNow
        }
        return store.confirmDiscardIfNeeded() ? .terminateNow : .terminateCancel
    }

    // MARK: - Menu Actions

    @objc private func actionCheckForUpdates() {
        Task { @MainActor in
            await updater.checkForUpdates(userInitiated: true)
        }
    }

    @objc private func actionNewDocument() { store.newDocument() }
    @objc private func actionOpenFile() { store.openFilePanel() }
    @objc private func actionOpenFolder() { store.openFolderPanel() }
    @objc private func actionSave() { _ = store.saveDocument() }
    @objc private func actionSaveAs() { _ = store.saveDocumentAs() }
    @objc private func actionExportPDF() { store.requestExportPDF() }

    @objc private func actionPaste() {
        if store.mode != .read, let (imgData, ext) = Self.extractImageFromPasteboard() {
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

        // 1. Image file copied from Finder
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

        // 2. Raw screenshot / copied image data (PNG or TIFF)
        if let pngData = pb.data(forType: .png), !pngData.isEmpty {
            return (pngData, "png")
        }
        if let tiffData = pb.data(forType: .tiff), !tiffData.isEmpty {
            // Avoid hijacking rich formatted text that happens to carry a preview image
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

    @objc private func actionToggleReadEdit() { store.toggleReadEdit() }
    @objc private func actionModeRead() { store.mode = .read }
    @objc private func actionModeWysiwyg() { store.mode = .wysiwyg }
    @objc private func actionModeSplit() { store.mode = .split }
    @objc private func actionToggleTheme() { store.toggleTheme() }
    @objc private func actionToggleSidebar() { store.toggleSidebar() }

    @objc private func actionFormatBold() { store.triggerFormatting(.bold) }
    @objc private func actionFormatItalic() { store.triggerFormatting(.italic) }
    @objc private func actionFormatInlineCode() { store.triggerFormatting(.inlineCode) }
    @objc private func actionFormatLink() { store.triggerFormatting(.link) }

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
        fileMenu.addItem(withTitle: "打开文件…", action: #selector(actionOpenFile), keyEquivalent: "o")
        let openFolder = fileMenu.addItem(withTitle: "打开文件夹…", action: #selector(actionOpenFolder), keyEquivalent: "O")
        openFolder.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "保存", action: #selector(actionSave), keyEquivalent: "s")
        let saveAs = fileMenu.addItem(withTitle: "另存为…", action: #selector(actionSaveAs), keyEquivalent: "S")
        saveAs.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(.separator())
        let exportPDF = fileMenu.addItem(withTitle: "导出为 PDF…", action: #selector(actionExportPDF), keyEquivalent: "E")
        exportPDF.keyEquivalentModifierMask = [.command, .shift]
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

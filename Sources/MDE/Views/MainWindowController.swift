import AppKit
import SwiftUI

@MainActor
public final class MainWindowController: NSWindowController, NSWindowDelegate {
    public let store: DocumentStore
    private let updater: UpdateService
    private var mouseMonitor: Any?

    public var onWindowClosed: ((MainWindowController) -> Void)?
    public var onThemeSynced: ((AppTheme, MainWindowController) -> Void)?

    public init(store: DocumentStore, updater: UpdateService) {
        self.store = store
        self.updater = updater

        let contentRect = NSRect(x: 0, y: 0, width: 960, height: 680)
        let styleMask: NSWindow.StyleMask = [
            .titled,
            .closable,
            .miniaturizable,
            .resizable,
            .fullSizeContentView
        ]

        let window = NSWindow(
            contentRect: contentRect,
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )

        window.title = store.displayTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 560, height: 420)
        window.tabbingMode = .disallowed
        window.toolbar = nil

        let rootView = RootContentView(store: store, updater: updater)
        let hostingView = NSHostingView(rootView: rootView)
        window.contentView = hostingView
        window.center()

        super.init(window: window)
        window.delegate = self

        applyWindowTheme(store.theme)

        store.onThemeChanged = { [weak self] newTheme in
            guard let self = self else { return }
            self.applyWindowTheme(newTheme)
            self.onThemeSynced?(newTheme, self)
        }
        store.onDirtyStateChanged = { [weak self] dirty in
            self?.window?.isDocumentEdited = dirty
        }
        store.onTitleChanged = { [weak self] newTitle in
            self?.window?.title = newTitle
        }

        installTopHoverMonitor()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    public func cascadePosition(from referenceWindow: NSWindow?) {
        guard let win = self.window, let ref = referenceWindow else { return }
        let topLeft = NSPoint(x: ref.frame.minX + 26, y: ref.frame.maxY - 26)
        win.setFrameTopLeftPoint(topLeft)
    }

    public func applyWindowTheme(_ theme: AppTheme) {
        guard let window = self.window else { return }
        window.backgroundColor = theme.nsBackgroundColor
        window.appearance = NSAppearance(named: theme.isDark ? .darkAqua : .aqua)
    }

    private func installTopHoverMonitor() {
        mouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .mouseEntered, .mouseExited, .leftMouseUp]
        ) { [weak self] event in
            self?.evaluateMouseHover()
            return event
        }
    }

    private func removeTopHoverMonitor() {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
    }

    private func evaluateMouseHover() {
        guard let window = self.window, window.isVisible else { return }
        let screenPoint = NSEvent.mouseLocation
        let winFrame = window.frame

        guard winFrame.contains(screenPoint) else {
            if store.isHoveringTopZone {
                store.isHoveringTopZone = false
            }
            return
        }

        // Only reveal hover bar for the topmost window directly under the mouse cursor
        let topWindowNum = NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: 0)
        guard topWindowNum == window.windowNumber else {
            if store.isHoveringTopZone {
                store.isHoveringTopZone = false
            }
            return
        }

        let distanceFromTop = winFrame.maxY - screenPoint.y
        let threshold: CGFloat = store.isHoveringTopZone ? 64.0 : 48.0
        let shouldHover = distanceFromTop >= -4.0 && distanceFromTop <= threshold

        if shouldHover != store.isHoveringTopZone {
            store.isHoveringTopZone = shouldHover
        }
    }

    // MARK: - NSWindowDelegate

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        store.confirmDiscardIfNeeded()
    }

    public func windowWillClose(_ notification: Notification) {
        removeTopHoverMonitor()
        onWindowClosed?(self)
    }

    public func windowDidBecomeKey(_ notification: Notification) {
        evaluateMouseHover()
    }

    public func windowDidResignKey(_ notification: Notification) {
        if store.isHoveringTopZone {
            store.isHoveringTopZone = false
        }
    }
}

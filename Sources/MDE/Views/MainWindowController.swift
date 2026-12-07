import AppKit
import SwiftUI

@MainActor
public final class MainWindowController: NSWindowController, NSWindowDelegate {
    private let store: DocumentStore
    private let updater: UpdateService
    private var mouseMonitor: Any?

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

        window.title = "MDE"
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
            self?.applyWindowTheme(newTheme)
        }
        store.onDirtyStateChanged = { [weak self] dirty in
            self?.window?.isDocumentEdited = dirty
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

        // macOS screen coordinates have origin at bottom-left: top edge is winFrame.maxY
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

    public func windowDidBecomeKey(_ notification: Notification) {
        evaluateMouseHover()
    }

    public func windowDidResignKey(_ notification: Notification) {
        if store.isHoveringTopZone {
            store.isHoveringTopZone = false
        }
    }
}

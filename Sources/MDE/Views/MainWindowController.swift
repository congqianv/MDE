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

        let rootView = RootContentView(
            store: store,
            updater: updater,
            recentFiles: RecentFilesStore.shared
        )
        let hostingView = NSHostingView(rootView: rootView)
        window.contentView = hostingView
        window.center()

        super.init(window: window)
        window.delegate = self

        applyWindowTheme(store.theme)
        syncTitlebarMetrics()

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
        DispatchQueue.main.async { [weak self] in
            self?.syncTitlebarMetrics()
        }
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

    /// Reads the live macOS standard traffic-light button geometry so custom title text
    /// and header controls align on the exact same vertical centerline as the red/yellow/green dots.
    private func syncTitlebarMetrics() {
        guard let window = self.window,
              let contentView = window.contentView else { return }

        if let closeBtn = window.standardWindowButton(.closeButton),
           let btnSuperview = closeBtn.superview {
            let rectInContent = contentView.convert(closeBtn.frame, from: btnSuperview)
            let centerFromTop = contentView.isFlipped
                ? rectInContent.midY
                : (contentView.bounds.height - rectInContent.midY)
            if centerFromTop > 8 && centerFromTop < 32 {
                let alignedHeight = round(centerFromTop * 2.0)
                if abs(store.titlebarHeight - alignedHeight) > 0.5 {
                    store.titlebarHeight = alignedHeight
                }
            }
        } else {
            let fallback = max(28, window.frame.height - window.contentLayoutRect.height)
            store.titlebarHeight = fallback
        }

        if let zoomBtn = window.standardWindowButton(.zoomButton),
           let btnSuperview = zoomBtn.superview {
            let zoomInContent = contentView.convert(zoomBtn.frame, from: btnSuperview)
            let clearance = max(68, ceil(zoomInContent.maxX + 12))
            if abs(store.trafficLightClearance - clearance) > 0.5 {
                store.trafficLightClearance = clearance
            }
        }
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
        syncTitlebarMetrics()
        evaluateMouseHover()
    }

    public func windowDidResize(_ notification: Notification) {
        syncTitlebarMetrics()
    }

    public func windowDidResignKey(_ notification: Notification) {
        if store.isHoveringTopZone {
            store.isHoveringTopZone = false
        }
    }
}

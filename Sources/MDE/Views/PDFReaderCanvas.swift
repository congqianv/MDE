import AppKit
import CoreImage
import PDFKit
import SwiftUI

final class SeamlessPDFView: PDFView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            let appShortcuts: Set<String> = [
                "o", "s", "n", "e", "l", "\\", "q", "w", "h", "m", "r", ",", "f", "+", "=", "-", "0"
            ]
            if appShortcuts.contains(chars) {
                if NSApp.mainMenu?.performKeyEquivalent(with: event) == true {
                    return true
                }
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct PDFReaderCanvas: NSViewRepresentable {
    @ObservedObject var store: DocumentStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeNSView(context: Context) -> PDFView {
        let pdfView = SeamlessPDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displaysPageBreaks = true
        pdfView.pageBreakMargins = NSEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        pdfView.backgroundColor = store.theme.nsBackgroundColor
        pdfView.wantsLayer = true

        context.coordinator.attach(pdfView: pdfView)
        if let doc = store.pdfDocument {
            pdfView.document = doc
        }
        applyDarkInversion(on: pdfView)
        return pdfView
    }

    func updateNSView(_ pdfView: PDFView, context: Context) {
        if pdfView.document !== store.pdfDocument {
            pdfView.document = store.pdfDocument
            pdfView.autoScales = true
            context.coordinator.clearSearch()
        }
        pdfView.backgroundColor = store.theme.nsBackgroundColor
        applyDarkInversion(on: pdfView)
    }

    private func applyDarkInversion(on pdfView: PDFView) {
        let shouldInvert = store.theme.isDark && store.pdfInvertColorsInDark
        pdfView.wantsLayer = true
        if shouldInvert {
            if let invert = CIFilter(name: "CIColorInvert"),
               let dim = CIFilter(name: "CIColorControls") {
                dim.setValue(0.86, forKey: kCIInputContrastKey)
                dim.setValue(-0.04, forKey: kCIInputBrightnessKey)
                pdfView.layer?.filters = [invert, dim]
            }
        } else {
            pdfView.layer?.filters = nil
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        private let store: DocumentStore
        private weak var pdfView: PDFView?
        private var pageObserver: Any?
        private var searchMatches: [PDFSelection] = []
        private var currentMatchIdx: Int = 0

        init(store: DocumentStore) {
            self.store = store
            super.init()

            store.onPDFZoomIn = { [weak self] in
                guard let view = self?.pdfView else { return }
                view.autoScales = false
                view.zoomIn(nil)
            }
            store.onPDFZoomOut = { [weak self] in
                guard let view = self?.pdfView else { return }
                view.autoScales = false
                view.zoomOut(nil)
            }
            store.onPDFZoomReset = { [weak self] in
                self?.pdfView?.autoScales = true
            }
            store.onPDFGoToPage = { [weak self] pageIndex in
                guard let view = self?.pdfView,
                      let doc = view.document,
                      pageIndex >= 0,
                      pageIndex < doc.pageCount,
                      let page = doc.page(at: pageIndex) else { return }
                view.go(to: page)
            }
            store.onPDFSearchUpdated = { [weak self] query in
                self?.performSearch(query)
            }
            store.onPDFSearchStep = { [weak self] delta in
                self?.stepSearch(delta: delta)
            }
        }

        deinit {
            if let obs = pageObserver {
                NotificationCenter.default.removeObserver(obs)
            }
        }

        func attach(pdfView: PDFView) {
            self.pdfView = pdfView
            if let obs = pageObserver {
                NotificationCenter.default.removeObserver(obs)
            }
            pageObserver = NotificationCenter.default.addObserver(
                forName: Notification.Name.PDFViewPageChanged,
                object: pdfView,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.syncCurrentPageIndex()
                }
            }
        }

        private func syncCurrentPageIndex() {
            guard let view = pdfView,
                  let doc = view.document,
                  let currentPage = view.currentPage else { return }
            let idx = doc.index(for: currentPage)
            if idx != NSNotFound && idx != store.pdfCurrentPageIndex {
                store.pdfCurrentPageIndex = idx
            }
        }

        func clearSearch() {
            searchMatches = []
            currentMatchIdx = 0
            pdfView?.highlightedSelections = nil
            store.pdfSearchMatchCount = 0
            store.pdfSearchCurrentIndex = 0
        }

        private func performSearch(_ query: String) {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let doc = pdfView?.document else {
                clearSearch()
                return
            }
            let matches = doc.findString(trimmed, withOptions: [.caseInsensitive])
            searchMatches = matches
            currentMatchIdx = 0
            store.pdfSearchMatchCount = matches.count
            if let first = matches.first {
                store.pdfSearchCurrentIndex = 1
                highlightAndFocus(selection: first)
            } else {
                store.pdfSearchCurrentIndex = 0
                pdfView?.highlightedSelections = nil
            }
        }

        private func stepSearch(delta: Int) {
            guard !searchMatches.isEmpty else { return }
            currentMatchIdx = (currentMatchIdx + delta + searchMatches.count) % searchMatches.count
            store.pdfSearchCurrentIndex = currentMatchIdx + 1
            highlightAndFocus(selection: searchMatches[currentMatchIdx])
        }

        private func highlightAndFocus(selection: PDFSelection) {
            guard let view = pdfView else { return }
            for match in searchMatches {
                match.color = NSColor.systemYellow.withAlphaComponent(0.32)
            }
            selection.color = NSColor.systemOrange.withAlphaComponent(0.55)
            view.highlightedSelections = searchMatches
            view.go(to: selection)
        }
    }
}

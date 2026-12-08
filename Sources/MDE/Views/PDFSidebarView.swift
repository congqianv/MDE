import AppKit
import PDFKit
import SwiftUI

struct PDFSidebarView: View {
    @ObservedObject var store: DocumentStore
    @State private var selectedTab: PDFSidebarTab = .outline

    private enum PDFSidebarTab: String, CaseIterable {
        case outline = "目录"
        case pages = "页面"
    }

    private var isDark: Bool { store.theme.isDark }

    private var drawerBg: Color {
        isDark
            ? Color(red: 0x1F / 255.0, green: 0x1F / 255.0, blue: 0x1F / 255.0)
            : Color(red: 0xF7 / 255.0, green: 0xF8 / 255.0, blue: 0xFA / 255.0)
    }
    private var borderCol: Color {
        isDark
            ? Color(red: 0x35 / 255.0, green: 0x35 / 255.0, blue: 0x35 / 255.0)
            : Color(red: 0xEA / 255.0, green: 0xEC / 255.0, blue: 0xEF / 255.0)
    }
    private var primaryFg: Color {
        isDark ? Color(white: 0.92) : Color(red: 0.12, green: 0.14, blue: 0.16)
    }
    private var mutedFg: Color {
        isDark ? Color(white: 0.58) : Color(red: 0.43, green: 0.47, blue: 0.51)
    }
    private var pillBg: Color {
        isDark ? Color(white: 0.18) : Color(white: 0.93)
    }
    private var activeBg: Color {
        isDark ? Color(white: 0.24) : Color.white
    }
    private var accentCol: Color {
        isDark
            ? Color(red: 0x4D / 255.0, green: 0xA3 / 255.0, blue: 1.0)
            : Color(red: 0x09 / 255.0, green: 0x69 / 255.0, blue: 0xDA / 255.0)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Aligned with macOS traffic lights centerline
            HStack(alignment: .center, spacing: 4) {
                Color.clear
                    .frame(width: max(56, store.trafficLightClearance - 10), height: 1)

                HStack(spacing: 2) {
                    ForEach(PDFSidebarTab.allCases, id: \.self) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: selectedTab == tab ? .medium : .regular))
                                .foregroundColor(selectedTab == tab ? primaryFg : mutedFg)
                                .frame(maxWidth: .infinity)
                                .frame(height: 18)
                                .background(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .fill(selectedTab == tab ? activeBg : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .frame(height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(pillBg))

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.isSidebarVisible = false
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 11.5))
                        .foregroundColor(mutedFg)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help("隐藏侧边栏 (⌘\\)")
            }
            .padding(.horizontal, 10)
            .frame(height: store.titlebarHeight)

            ScrollView {
                if selectedTab == .outline {
                    outlineContent
                } else {
                    thumbnailsContent
                }
            }

            Divider().overlay(borderCol)

            HStack {
                Text("共 \(store.pdfPageCount) 页")
                    .font(.system(size: 11.5))
                    .foregroundColor(mutedFg)
                Spacer()
                Button("转 Markdown") {
                    store.convertPDFToMarkdownInNewWindow()
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(accentCol)
                .buttonStyle(.plain)
                .disabled(store.isConvertingPDF)
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
        }
        .frame(width: 215)
        .background(drawerBg)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(borderCol)
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private var outlineContent: some View {
        VStack(alignment: .leading, spacing: 2) {
            if store.pdfOutlineItems.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("此 PDF 未包含内置目录")
                        .font(.system(size: 12))
                        .foregroundColor(mutedFg)
                    Button("切换到页面缩略图") {
                        selectedTab = .pages
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(accentCol)
                    .buttonStyle(.plain)
                }
                .padding(.top, 16)
                .padding(.horizontal, 6)
            } else {
                ForEach(store.pdfOutlineItems) { node in
                    let isCurrent = (node.pageIndex == store.pdfCurrentPageIndex)
                    Button {
                        if let idx = node.pageIndex {
                            store.goToPDFPage(idx)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(node.title)
                                .font(.system(size: 12, weight: node.level == 0 ? .medium : .regular))
                                .foregroundColor(isCurrent ? accentCol : (node.level == 0 ? primaryFg : mutedFg))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 4)
                            if let idx = node.pageIndex {
                                Text("\(idx + 1)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(mutedFg.opacity(0.75))
                            }
                        }
                        .padding(.leading, CGFloat(min(node.level, 4)) * 11 + 6)
                        .padding(.trailing, 6)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isCurrent ? activeBg : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var thumbnailsContent: some View {
        LazyVStack(spacing: 12) {
            if let doc = store.pdfDocument {
                ForEach(0..<doc.pageCount, id: \.self) { idx in
                    PDFPageThumbnailCell(
                        document: doc,
                        pageIndex: idx,
                        isSelected: idx == store.pdfCurrentPageIndex,
                        accentColor: accentCol,
                        mutedFg: mutedFg
                    ) {
                        store.goToPDFPage(idx)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

private struct PDFPageThumbnailCell: View {
    let document: PDFDocument
    let pageIndex: Int
    let isSelected: Bool
    let accentColor: Color
    let mutedFg: Color
    let onTap: () -> Void

    @State private var thumbnailImage: NSImage?

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 5) {
                Group {
                    if let img = thumbnailImage {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Rectangle()
                            .fill(Color.gray.opacity(0.16))
                            .aspectRatio(0.72, contentMode: .fit)
                    }
                }
                .frame(maxWidth: 146)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(isSelected ? accentColor : Color.gray.opacity(0.28), lineWidth: isSelected ? 2 : 0.8)
                )
                .shadow(color: Color.black.opacity(0.14), radius: 3, x: 0, y: 1)

                Text("\(pageIndex + 1)")
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular, design: .monospaced))
                    .foregroundColor(isSelected ? accentColor : mutedFg)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onAppear {
            if thumbnailImage == nil, let page = document.page(at: pageIndex) {
                thumbnailImage = page.thumbnail(of: NSSize(width: 220, height: 300), for: .mediaBox)
            }
        }
    }
}

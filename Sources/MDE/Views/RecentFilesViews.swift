import AppKit
import SwiftUI

// MARK: - Startup Recent Files Home View (shown when launching MDE directly without a file)

struct RecentFilesHomeView: View {
    @ObservedObject var store: DocumentStore
    @ObservedObject var recentFiles: RecentFilesStore
    @State private var query: String = ""
    @State private var hoveredPath: String?

    private var isDark: Bool { store.theme.isDark }

    private var bg: Color {
        isDark
            ? Color(red: 0x27 / 255.0, green: 0x27 / 255.0, blue: 0x27 / 255.0)
            : Color.white
    }
    private var cardBg: Color {
        isDark
            ? Color(red: 0x20 / 255.0, green: 0x20 / 255.0, blue: 0x20 / 255.0)
            : Color(red: 0xF7 / 255.0, green: 0xF8 / 255.0, blue: 0xFA / 255.0)
    }
    private var rowHoverBg: Color {
        isDark
            ? Color.white.opacity(0.065)
            : Color.black.opacity(0.045)
    }
    private var borderCol: Color {
        isDark ? Color(white: 1.0, opacity: 0.09) : Color.black.opacity(0.08)
    }
    private var primaryFg: Color {
        isDark ? Color(white: 0.92) : Color(red: 0.12, green: 0.14, blue: 0.16)
    }
    private var mutedFg: Color {
        isDark ? Color(white: 0.56) : Color(red: 0.43, green: 0.47, blue: 0.51)
    }
    private var accentCol: Color {
        isDark
            ? Color(red: 0x4D / 255.0, green: 0xA3 / 255.0, blue: 1.0)
            : Color(red: 0x09 / 255.0, green: 0x69 / 255.0, blue: 0xDA / 255.0)
    }

    private var filteredItems: [RecentFileItem] {
        recentFiles.filtered(by: query)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 20) {
                // Header & quick actions
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MDE")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(primaryFg)
                        Text("选择最近打开的 Markdown / PDF / JSON 文档，或新建空白窗口开始写作")
                            .font(.system(size: 12.5))
                            .foregroundColor(mutedFg)
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        quickActionButton(icon: "plus", title: "新建文档") {
                            store.requestNewWindow()
                        }
                        quickActionButton(icon: "folder", title: "打开文件…") {
                            store.openFilePanel()
                        }
                    }
                }

                // Search filter (shown when there are recent entries)
                if !recentFiles.items.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(mutedFg)
                        TextField("搜索最近打开的文件名或路径…", text: $query)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .foregroundColor(primaryFg)
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(mutedFg)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(cardBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(borderCol, lineWidth: 1)
                    )
                }

                // Recent files section
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("最近打开")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(mutedFg)
                        Spacer()
                        if !recentFiles.items.isEmpty {
                            Button("清空记录") {
                                recentFiles.clearAll()
                            }
                            .font(.system(size: 11.5))
                            .foregroundColor(mutedFg)
                            .buttonStyle(.plain)
                        }
                    }

                    if filteredItems.isEmpty {
                        emptyStateView
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 2) {
                                ForEach(filteredItems) { item in
                                    recentRow(item)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .frame(maxHeight: 420)
                    }
                }
            }
            .frame(maxWidth: 680)
            .padding(.horizontal, 36)
            .padding(.top, 52)
            .padding(.bottom, 32)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(bg)
    }

    private func quickActionButton(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(primaryFg)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(borderCol, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: 28, weight: .light))
                .foregroundColor(mutedFg.opacity(0.65))
            Text(query.isEmpty ? "暂无最近打开的文件" : "未找到匹配的最近文件")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(primaryFg.opacity(0.85))
            Text(query.isEmpty ? "拖拽 .md / .pdf / .json 文件到窗口，或点击下方按钮开始使用" : "试试更换关键词")
                .font(.system(size: 12))
                .foregroundColor(mutedFg)
            if query.isEmpty {
                HStack(spacing: 10) {
                    Button("打开本地文件…") {
                        store.openFilePanel()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(accentCol)
                    .buttonStyle(.plain)

                    Text("·").foregroundColor(mutedFg)

                    Button("查看使用指南") {
                        store.showWelcomeGuide()
                    }
                    .font(.system(size: 12))
                    .foregroundColor(mutedFg)
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardBg.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(borderCol, lineWidth: 1)
        )
    }

    private func recentRow(_ item: RecentFileItem) -> some View {
        let isHovered = (hoveredPath == item.path)
        let exists = item.existsOnDisk

        let lowerPath = item.path.lowercased()
        let rowIcon = (lowerPath.hasSuffix(".json") || lowerPath.hasSuffix(".jsonc"))
            ? "curlybraces"
            : (lowerPath.hasSuffix(".pdf") ? "doc.richtext" : "doc.text")
        return HStack(spacing: 10) {
            Image(systemName: rowIcon)
                .font(.system(size: 13))
                .foregroundColor(exists ? accentCol.opacity(0.9) : mutedFg.opacity(0.5))
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(exists ? primaryFg : mutedFg)
                        .lineLimit(1)
                    if !exists {
                        Text("文件不存在")
                            .font(.system(size: 10.5))
                            .foregroundColor(mutedFg)
                    }
                }
                Text(item.displayDirectory)
                    .font(.system(size: 11.5))
                    .foregroundColor(mutedFg)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            Text(item.formattedRelativeTime())
                .font(.system(size: 11.5))
                .foregroundColor(mutedFg)

            if isHovered {
                Button {
                    recentFiles.remove(path: item.path)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(mutedFg)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help("从最近列表中移除")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? rowHoverBg : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredPath = inside ? item.path : (hoveredPath == item.path ? nil : hoveredPath)
        }
        .onTapGesture {
            if exists {
                store.openURL(item.url)
            } else {
                recentFiles.remove(path: item.path)
            }
        }
    }
}

// MARK: - Floating Recent Files Modal (shown inside MDE document windows; opens selection in a NEW window)

struct RecentFilesFloatingOverlay: View {
    @ObservedObject var store: DocumentStore
    @ObservedObject var recentFiles: RecentFilesStore

    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @State private var hoveredPath: String?
    @FocusState private var isSearchFocused: Bool

    private var isDark: Bool { store.theme.isDark }

    private var panelBg: Color {
        isDark
            ? Color(red: 0x22 / 255.0, green: 0x22 / 255.0, blue: 0x22 / 255.0)
            : Color.white
    }
    private var borderCol: Color {
        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.10)
    }
    private var primaryFg: Color {
        isDark ? Color(white: 0.93) : Color(red: 0.12, green: 0.14, blue: 0.16)
    }
    private var mutedFg: Color {
        isDark ? Color(white: 0.56) : Color(red: 0.43, green: 0.47, blue: 0.51)
    }
    private var accentCol: Color {
        isDark
            ? Color(red: 0x4D / 255.0, green: 0xA3 / 255.0, blue: 1.0)
            : Color(red: 0x09 / 255.0, green: 0x69 / 255.0, blue: 0xDA / 255.0)
    }
    private var selectedRowBg: Color {
        isDark ? Color.white.opacity(0.09) : accentCol.opacity(0.10)
    }

    private var filteredItems: [RecentFileItem] {
        recentFiles.filtered(by: query)
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Translucent backdrop click-to-dismiss
            Color.black.opacity(isDark ? 0.36 : 0.16)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            // Floating Spotlight-style Card
            VStack(spacing: 0) {
                // Search input header
                HStack(spacing: 9) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 13.5))
                        .foregroundColor(mutedFg)

                    TextField("搜索最近打开的文件（选中将在新窗口打开）…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .foregroundColor(primaryFg)
                        .focused($isSearchFocused)
                        .onSubmit {
                            openSelectedItem()
                        }

                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(mutedFg)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        dismiss()
                    } label: {
                        Text("ESC")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(mutedFg)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(borderCol, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                Divider().overlay(borderCol)

                // List body
                if filteredItems.isEmpty {
                    VStack(spacing: 8) {
                        Text(query.isEmpty ? "暂无最近打开的文档" : "没有找到匹配的文件")
                            .font(.system(size: 13))
                            .foregroundColor(mutedFg)
                        Button("打开本地文件…") {
                            dismiss()
                            store.openFilePanel()
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(accentCol)
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                floatingRow(item: item, isSelected: index == selectedIndex || hoveredPath == item.path)
                                    .onHover { inside in
                                        if inside {
                                            hoveredPath = item.path
                                            selectedIndex = index
                                        } else if hoveredPath == item.path {
                                            hoveredPath = nil
                                        }
                                    }
                                    .onTapGesture {
                                        openInNewWindow(item)
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .frame(maxHeight: 310)
                }

                Divider().overlay(borderCol)

                // Footer hint bar
                HStack {
                    Text("共 \(filteredItems.count) 项 · 选中在新窗口打开")
                        .font(.system(size: 11))
                        .foregroundColor(mutedFg)
                    Spacer()
                    if !recentFiles.items.isEmpty {
                        Button("清空记录") {
                            recentFiles.clearAll()
                        }
                        .font(.system(size: 11))
                        .foregroundColor(mutedFg)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
            }
            .frame(width: 520)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(panelBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(borderCol, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(isDark ? 0.50 : 0.18), radius: 24, x: 0, y: 12)
            .padding(.top, max(44, store.titlebarHeight + 16))
        }
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onChange(of: query) { _ in
            selectedIndex = 0
        }
        .background(
            FloatingKeyHandler(
                onEscape: { dismiss() },
                onMoveUp: {
                    if !filteredItems.isEmpty {
                        selectedIndex = max(0, selectedIndex - 1)
                    }
                },
                onMoveDown: {
                    if !filteredItems.isEmpty {
                        selectedIndex = min(filteredItems.count - 1, selectedIndex + 1)
                    }
                },
                onReturn: { openSelectedItem() }
            )
        )
    }

    private func floatingRow(item: RecentFileItem, isSelected: Bool) -> some View {
        let exists = item.existsOnDisk
        let lowerPath = item.path.lowercased()
        let rowIcon = (lowerPath.hasSuffix(".json") || lowerPath.hasSuffix(".jsonc"))
            ? "curlybraces"
            : (lowerPath.hasSuffix(".pdf") ? "doc.richtext" : "doc.text")
        return HStack(spacing: 10) {
            Image(systemName: rowIcon)
                .font(.system(size: 12.5))
                .foregroundColor(exists ? accentCol : mutedFg.opacity(0.5))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(exists ? primaryFg : mutedFg)
                        .lineLimit(1)
                    if !exists {
                        Text("已移除")
                            .font(.system(size: 10))
                            .foregroundColor(mutedFg)
                    }
                }
                Text(item.displayDirectory)
                    .font(.system(size: 11))
                    .foregroundColor(mutedFg)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            if isSelected && exists {
                Text("新窗口打开 ↵")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(accentCol)
            } else {
                Text(item.formattedRelativeTime())
                    .font(.system(size: 11))
                    .foregroundColor(mutedFg)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7.5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isSelected ? selectedRowBg : Color.clear)
        )
        .contentShape(Rectangle())
    }

    private func openSelectedItem() {
        guard !filteredItems.isEmpty else { return }
        let idx = min(max(0, selectedIndex), filteredItems.count - 1)
        openInNewWindow(filteredItems[idx])
    }

    private func openInNewWindow(_ item: RecentFileItem) {
        guard item.existsOnDisk else {
            recentFiles.remove(path: item.path)
            return
        }
        dismiss()
        store.requestOpenRecentInNewWindow(item.url)
    }

    private func dismiss() {
        store.isRecentPopoverVisible = false
    }
}

/// Lightweight local key monitor for Escape / Up / Down while the floating overlay is mounted.
private struct FloatingKeyHandler: NSViewRepresentable {
    let onEscape: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onReturn: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.start()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator {
        var parent: FloatingKeyHandler
        private var monitor: Any?

        init(parent: FloatingKeyHandler) {
            self.parent = parent
        }

        func start() {
            stop()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self = self else { return event }
                switch event.keyCode {
                case 53: // Esc
                    self.parent.onEscape()
                    return nil
                case 126: // Up arrow
                    self.parent.onMoveUp()
                    return nil
                case 125: // Down arrow
                    self.parent.onMoveDown()
                    return nil
                default:
                    return event
                }
            }
        }

        func stop() {
            if let monitor = monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        deinit {
            stop()
        }
    }
}

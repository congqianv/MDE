import SwiftUI

struct JSONSidebarView: View {
    @ObservedObject var store: DocumentStore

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
            HStack(alignment: .center, spacing: 4) {
                Color.clear
                    .frame(width: max(56, store.trafficLightClearance - 10), height: 1)

                HStack(spacing: 2) {
                    ForEach(SidebarTab.allCases, id: \.self) { tab in
                        Button {
                            store.sidebarTab = tab
                        } label: {
                            Text(tab == .outline ? "结构" : "文件")
                                .font(.system(size: 11, weight: store.sidebarTab == tab ? .medium : .regular))
                                .foregroundColor(store.sidebarTab == tab ? primaryFg : mutedFg)
                                .frame(maxWidth: .infinity)
                                .frame(height: 18)
                                .background(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .fill(store.sidebarTab == tab ? activeBg : Color.clear)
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
                VStack(alignment: .leading, spacing: 2) {
                    if store.sidebarTab == .outline {
                        structureContent
                    } else {
                        filesContent
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }

            Divider().overlay(borderCol)

            HStack {
                Text(store.jsonIsValid ? "JSON 有效" : "第 \(store.jsonErrorLine) 行有误")
                    .font(.system(size: 11))
                    .foregroundColor(store.jsonIsValid ? mutedFg : Color.red)
                Spacer()
                Button("格式化") {
                    store.formatJSON()
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(accentCol)
                .buttonStyle(.plain)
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
    private var structureContent: some View {
        if store.jsonOutlineItems.isEmpty {
            Text(store.jsonIsValid ? "当前 JSON 暂无嵌套字段" : "修复 JSON 语法错误后显示结构")
                .font(.system(size: 12))
                .foregroundColor(mutedFg)
                .padding(.top, 16)
                .padding(.horizontal, 6)
        } else {
            ForEach(store.jsonOutlineItems) { item in
                Button {
                    store.scrollToJSONPath(item.path)
                } label: {
                    HStack(spacing: 4) {
                        Text(item.label)
                            .font(.system(size: 12, weight: item.level == 0 ? .medium : .regular, design: .monospaced))
                            .foregroundColor(item.level == 0 ? primaryFg : mutedFg)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        Text(item.meta)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(mutedFg.opacity(0.75))
                    }
                    .padding(.leading, CGFloat(item.level) * 12 + 6)
                    .padding(.trailing, 6)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var filesContent: some View {
        if store.folderNodes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("未打开文件夹")
                    .font(.system(size: 12))
                    .foregroundColor(mutedFg)
                Button("选择本地文件夹…") {
                    store.openFolderPanel()
                }
                .font(.system(size: 12, weight: .medium))
                .buttonStyle(.plain)
                .foregroundColor(primaryFg)
            }
            .padding(.top, 14)
            .padding(.horizontal, 6)
        } else {
            ForEach(store.folderNodes) { node in
                JSONFolderNodeRow(
                    node: node,
                    indent: 0,
                    activeURL: store.currentFileURL,
                    primaryFg: primaryFg,
                    mutedFg: mutedFg,
                    activeBg: activeBg
                ) { url in
                    store.openURL(url)
                }
            }
        }
    }
}

private struct JSONFolderNodeRow: View {
    let node: FileNode
    let indent: Int
    let activeURL: URL?
    let primaryFg: Color
    let mutedFg: Color
    let activeBg: Color
    let onSelect: (URL) -> Void

    @State private var isExpanded = true

    var body: some View {
        if node.isDirectory {
            VStack(alignment: .leading, spacing: 1) {
                Button {
                    isExpanded.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .frame(width: 10)
                        Text(node.name)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(mutedFg)
                    .padding(.leading, CGFloat(indent) * 11 + 4)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    ForEach(node.children) { child in
                        JSONFolderNodeRow(
                            node: child,
                            indent: indent + 1,
                            activeURL: activeURL,
                            primaryFg: primaryFg,
                            mutedFg: mutedFg,
                            activeBg: activeBg,
                            onSelect: onSelect
                        )
                    }
                }
            }
        } else {
            let isSelected = (activeURL?.standardizedFileURL == node.url.standardizedFileURL)
            let ext = node.url.pathExtension.lowercased()
            let iconName = (ext == "json" || ext == "jsonc") ? "curlybraces" : (ext == "pdf" ? "doc.richtext" : "doc.text")
            Button {
                onSelect(node.url)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: iconName)
                        .font(.system(size: 10.5))
                        .foregroundColor(isSelected ? primaryFg : mutedFg)
                    Text(node.name)
                        .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                        .foregroundColor(isSelected ? primaryFg : mutedFg)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.leading, CGFloat(indent) * 11 + 6)
                .padding(.trailing, 6)
                .padding(.vertical, 4.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? activeBg : Color.clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

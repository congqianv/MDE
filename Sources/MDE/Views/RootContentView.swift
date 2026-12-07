import SwiftUI
import UniformTypeIdentifiers

struct RootContentView: View {
    @ObservedObject var store: DocumentStore
    @State private var isDropTargeted: Bool = false

    private var isDark: Bool { store.theme.isDark }

    /// Exact requested theme primary colors: #272727 (Dark) and #FFFFFF (Light)
    private var canvasBackground: Color {
        isDark
            ? Color(red: 0x27 / 255.0, green: 0x27 / 255.0, blue: 0x27 / 255.0)
            : Color.white
    }

    private var primaryFg: Color {
        isDark ? Color(white: 0.92) : Color(red: 0.12, green: 0.14, blue: 0.16)
    }

    private var mutedFg: Color {
        isDark ? Color(white: 0.58) : Color(red: 0.43, green: 0.47, blue: 0.51)
    }

    private var controlGroupBg: Color {
        isDark
            ? Color(red: 0x32 / 255.0, green: 0x32 / 255.0, blue: 0x32 / 255.0).opacity(0.94)
            : Color(red: 0xF3 / 255.0, green: 0xF4 / 255.0, blue: 0xF6 / 255.0).opacity(0.95)
    }

    private var controlActiveBg: Color {
        isDark
            ? Color(red: 0x42 / 255.0, green: 0x42 / 255.0, blue: 0x42 / 255.0)
            : Color.white
    }

    var body: some View {
        HStack(spacing: 0) {
            if store.isSidebarVisible {
                SidebarDrawerView(store: store)
                    .transition(.move(edge: .leading))
            }

            ZStack(alignment: .top) {
                MarkdownWebCanvas(store: store)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 28)

                hoverRevealTopBar
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(canvasBackground)
        }
        .background(canvasBackground)
        .ignoresSafeArea(.container, edges: .top)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDroppedProviders(providers)
        }
    }

    /// Top controls are completely invisible during normal reading/editing,
    /// smoothly appearing only when the cursor hovers near the top of the window.
    private var hoverRevealTopBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(store.displayTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(mutedFg)
                    .lineLimit(1)

                if store.isDirty {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                        .help("有未保存的更改 (⌘S 保存)")
                }
            }
            .padding(.leading, store.isSidebarVisible ? 16 : 78)

            Spacer()

            HStack(spacing: 6) {
                // Quick New Document button (⌘N)
                Button {
                    store.newDocument()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(primaryFg)
                        .frame(width: 26, height: 25)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(controlGroupBg)
                        )
                }
                .buttonStyle(.plain)
                .help("新建文档 (⌘N)")

                // Mode Pill: 阅读 | 编辑 | 分栏
                HStack(spacing: 2) {
                    ForEach(EditorMode.allCases, id: \.self) { item in
                        let active = (store.mode == item)
                        Button {
                            store.mode = item
                        } label: {
                            Text(item.label)
                                .font(.system(size: 11.5, weight: active ? .medium : .regular))
                                .foregroundColor(active ? primaryFg : mutedFg)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(active ? controlActiveBg : Color.clear)
                                        .shadow(
                                            color: (!isDark && active) ? Color.black.opacity(0.06) : .clear,
                                            radius: 1,
                                            x: 0,
                                            y: 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(controlGroupBg)
                )

                // Dark (#272727) / Light (#FFFFFF) Toggle
                Button {
                    store.toggleTheme()
                } label: {
                    Image(systemName: isDark ? "sun.max" : "moon")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(primaryFg)
                        .frame(width: 26, height: 25)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(controlGroupBg)
                        )
                }
                .buttonStyle(.plain)
                .help("切换深浅色主题 (⌘⇧L)")
            }
            .padding(.trailing, 14)
        }
        .frame(height: 40)
        .background(
            LinearGradient(
                colors: [
                    canvasBackground,
                    canvasBackground.opacity(0.92),
                    canvasBackground.opacity(0.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .opacity(store.isHoveringTopZone ? 1.0 : 0.0)
        .animation(.easeOut(duration: 0.16), value: store.isHoveringTopZone)
        .allowsHitTesting(store.isHoveringTopZone)
    }

    private func handleDroppedProviders(_ providers: [NSItemProvider]) -> Bool {
        guard let first = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        first.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let resolvedURL: URL?
            if let data = item as? Data {
                resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
            } else if let url = item as? URL {
                resolvedURL = url
            } else {
                resolvedURL = nil
            }
            if let target = resolvedURL {
                DispatchQueue.main.async {
                    store.openURL(target)
                }
            }
        }
        return true
    }
}

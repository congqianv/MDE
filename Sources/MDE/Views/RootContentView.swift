import SwiftUI
import UniformTypeIdentifiers

struct RootContentView: View {
    @ObservedObject var store: DocumentStore
    @ObservedObject var updater: UpdateService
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

    private var accentCol: Color {
        isDark
            ? Color(red: 0x4D / 255.0, green: 0xA3 / 255.0, blue: 1.0)
            : Color(red: 0x09 / 255.0, green: 0x69 / 255.0, blue: 0xDA / 255.0)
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

    private var showTitleSection: Bool {
        store.isHoveringTopZone || updater.shouldShowTitleIndicator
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

                topHeaderOverlay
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

    private var topHeaderOverlay: some View {
        HStack(spacing: 10) {
            // Title Area: Document Name + Dirty Dot + Auto-Update Pill
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(store.displayTitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(mutedFg)
                        .lineLimit(1)

                    if store.isDirty {
                        Circle()
                            .fill(accentCol)
                            .frame(width: 6, height: 6)
                            .help("有未保存的更改 (⌘S 保存)")
                    }
                }
                .opacity(showTitleSection ? 1.0 : 0.0)

                if updater.shouldShowTitleIndicator {
                    titleUpdateBadge
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .padding(.leading, store.isSidebarVisible ? 16 : 78)
            .allowsHitTesting(showTitleSection)

            Spacer()

            // Right Controls: strictly hover-only so reading stays pure and distraction-free
            HStack(spacing: 6) {
                Button {
                    store.requestNewWindow()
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
                .help("新建窗口文档 (⌘N)")

                Button {
                    store.requestExportPDF()
                } label: {
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(primaryFg)
                        .frame(width: 26, height: 25)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(controlGroupBg)
                        )
                }
                .buttonStyle(.plain)
                .help("导出为 PDF (⌘⇧E)")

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
            .opacity(store.isHoveringTopZone ? 1.0 : 0.0)
            .allowsHitTesting(store.isHoveringTopZone)
        }
        .frame(height: 40)
        .background(
            LinearGradient(
                colors: [
                    canvasBackground.opacity(showTitleSection ? 1.0 : 0.0),
                    canvasBackground.opacity(showTitleSection ? 0.90 : 0.0),
                    canvasBackground.opacity(0.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
        .animation(.easeOut(duration: 0.16), value: store.isHoveringTopZone)
        .animation(.easeOut(duration: 0.18), value: updater.status)
        .animation(.easeOut(duration: 0.16), value: updater.isDismissedForSession)
    }

    @ViewBuilder
    private var titleUpdateBadge: some View {
        switch updater.status {
        case .available(let info):
            HStack(spacing: 4) {
                Button {
                    updater.startOnlineUpdate()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 11))
                        Text("发现新版本 v\(info.version) · 点击更新")
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(accentCol)
                    .padding(.leading, 8)
                    .padding(.vertical, 3.5)
                }
                .buttonStyle(.plain)
                .help("一键在线下载并自动替换重启为 MDE v\(info.version)")

                Button {
                    updater.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(mutedFg)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .help("本次暂不提示")
            }
            .background(
                Capsule(style: .continuous)
                    .fill(accentCol.opacity(isDark ? 0.15 : 0.10))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(accentCol.opacity(isDark ? 0.35 : 0.25), lineWidth: 0.8)
            )

        case .downloading(let info, let progress):
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.8)
                Text("正在更新 v\(info.version) · \(Int(progress * 100))%")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(accentCol)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(accentCol.opacity(isDark ? 0.12 : 0.08))
                        Capsule(style: .continuous)
                            .fill(accentCol.opacity(isDark ? 0.25 : 0.18))
                            .frame(width: max(12, geo.size.width * CGFloat(progress)))
                    }
                }
            )
            .clipShape(Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(accentCol.opacity(0.3), lineWidth: 0.8)
            )

        case .installing(let info):
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.8)
                Text("正在安装 v\(info.version) 并重启…")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(accentCol)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(accentCol.opacity(isDark ? 0.16 : 0.11))
            )

        case .failed(let message, let info):
            let warnCol = isDark ? Color.orange : Color(red: 0.82, green: 0.38, blue: 0.04)
            HStack(spacing: 5) {
                Button {
                    updater.startOnlineUpdate()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10.5))
                        Text("更新失败 · 重试")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(warnCol)
                    .padding(.leading, 8)
                    .padding(.vertical, 3.5)
                }
                .buttonStyle(.plain)
                .help(message)

                Button {
                    updater.openReleasePageInBrowser(info)
                } label: {
                    Text("下载页")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundColor(mutedFg)
                        .underline()
                }
                .buttonStyle(.plain)

                Button {
                    updater.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(mutedFg)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .background(
                Capsule(style: .continuous)
                    .fill(warnCol.opacity(isDark ? 0.15 : 0.10))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(warnCol.opacity(0.35), lineWidth: 0.8)
            )

        case .idle, .checking:
            EmptyView()
        }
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

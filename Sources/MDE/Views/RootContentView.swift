import SwiftUI
import UniformTypeIdentifiers

struct RootContentView: View {
    @ObservedObject var store: DocumentStore
    @ObservedObject var updater: UpdateService
    @ObservedObject var recentFiles: RecentFilesStore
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
        store.isHoveringTopZone || updater.shouldShowTitleIndicator || store.isShowingRecentHome
    }

    private var showRightControls: Bool {
        store.isHoveringTopZone || store.isRecentPopoverVisible
    }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                if store.isSidebarVisible && !store.isShowingRecentHome {
                    SidebarDrawerView(store: store)
                        .transition(.move(edge: .leading))
                }

                ZStack(alignment: .top) {
                    if store.isShowingRecentHome {
                        RecentFilesHomeView(store: store, recentFiles: recentFiles)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        MarkdownWebCanvas(store: store)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.top, store.titlebarHeight)
                    }

                    topHeaderOverlay
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(canvasBackground)
            }
            .background(canvasBackground)

            // Floating Recent Files modal when triggered inside a document window
            if store.isRecentPopoverVisible && !store.isShowingRecentHome {
                RecentFilesFloatingOverlay(store: store, recentFiles: recentFiles)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .animation(.easeOut(duration: 0.14), value: store.isRecentPopoverVisible)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDroppedProviders(providers)
        }
    }

    /// Aligned to the exact measured centerline of the macOS red/yellow/green traffic-light buttons.
    private var topHeaderOverlay: some View {
        HStack(alignment: .center, spacing: 10) {
            // Left Title Area: Document Name + Dirty Dot + Auto-Update Pill
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .center, spacing: 6) {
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
            .padding(.leading, (store.isSidebarVisible && !store.isShowingRecentHome) ? 14 : store.trafficLightClearance)
            .allowsHitTesting(showTitleSection)

            Spacer()

            // Right Controls: strictly hover-only so reading stays pure and distraction-free
            HStack(alignment: .center, spacing: 5) {
                if !store.isShowingRecentHome {
                    headerIconButton(
                        systemName: "clock.arrow.circlepath",
                        isActive: store.isRecentPopoverVisible,
                        help: "最近打开 (⌘⇧R)"
                    ) {
                        store.toggleRecentPopover()
                    }
                }

                headerIconButton(
                    systemName: "plus",
                    isActive: false,
                    help: "新建窗口文档 (⌘N)"
                ) {
                    store.requestNewWindow()
                }

                if !store.isShowingRecentHome {
                    headerIconButton(
                        systemName: "arrow.down.doc",
                        isActive: false,
                        help: "导出为 PDF (⌘⇧E)"
                    ) {
                        store.requestExportPDF()
                    }

                    HStack(spacing: 2) {
                        ForEach(EditorMode.allCases, id: \.self) { item in
                            let active = (store.mode == item)
                            Button {
                                store.mode = item
                            } label: {
                                Text(item.label)
                                    .font(.system(size: 11, weight: active ? .medium : .regular))
                                    .foregroundColor(active ? primaryFg : mutedFg)
                                    .padding(.horizontal, 8)
                                    .frame(height: 18)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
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
                    .frame(height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(controlGroupBg)
                    )
                }

                headerIconButton(
                    systemName: isDark ? "sun.max" : "moon",
                    isActive: false,
                    help: "切换深浅色主题 (⌘⇧L)"
                ) {
                    store.toggleTheme()
                }

                headerIconButton(
                    systemName: "gearshape",
                    isActive: false,
                    help: "设置 (⌘,)"
                ) {
                    store.requestOpenSettings()
                }
            }
            .padding(.trailing, 12)
            .opacity(showRightControls ? 1.0 : 0.0)
            .allowsHitTesting(showRightControls)
        }
        .frame(height: store.titlebarHeight)
        .background(
            LinearGradient(
                colors: [
                    canvasBackground.opacity((showTitleSection || showRightControls) ? 1.0 : 0.0),
                    canvasBackground.opacity((showTitleSection || showRightControls) ? 0.92 : 0.0),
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

    private func headerIconButton(
        systemName: String,
        isActive: Bool,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(isActive ? accentCol : primaryFg)
                .frame(width: 24, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isActive ? accentCol.opacity(isDark ? 0.18 : 0.12) : controlGroupBg)
                )
        }
        .buttonStyle(.plain)
        .help(help)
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
                            .font(.system(size: 10.5))
                        Text("发现新版本 v\(info.version) · 点击更新")
                            .font(.system(size: 10.5, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(accentCol)
                    .padding(.leading, 7)
                    .frame(height: 20)
                }
                .buttonStyle(.plain)
                .help("一键在线下载并自动替换重启为 MDE v\(info.version)")

                Button {
                    updater.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(mutedFg)
                        .padding(.horizontal, 5)
                        .frame(height: 20)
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
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.75)
                Text("正在更新 v\(info.version) · \(Int(progress * 100))%")
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(accentCol)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 20)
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
                    .scaleEffect(0.75)
                Text("正在安装 v\(info.version) 并重启…")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(accentCol)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 20)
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
                            .font(.system(size: 10))
                        Text("更新失败 · 重试")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(warnCol)
                    .padding(.leading, 7)
                    .frame(height: 20)
                }
                .buttonStyle(.plain)
                .help(message)

                Button {
                    updater.openReleasePageInBrowser(info)
                } label: {
                    Text("下载页")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundColor(mutedFg)
                        .underline()
                }
                .buttonStyle(.plain)

                Button {
                    updater.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(mutedFg)
                        .padding(.horizontal, 5)
                        .frame(height: 20)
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

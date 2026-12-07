import AppKit
import SwiftUI

@MainActor
public final class SettingsWindowController: NSWindowController {
    private let preferences: AppPreferences
    private let updater: UpdateService
    private let themeProvider: () -> AppTheme
    private let onSelectTheme: (AppTheme) -> Void
    private let viewModel: SettingsThemeModel

    public init(
        preferences: AppPreferences,
        updater: UpdateService,
        initialTheme: AppTheme,
        themeProvider: @escaping () -> AppTheme,
        onSelectTheme: @escaping (AppTheme) -> Void
    ) {
        self.preferences = preferences
        self.updater = updater
        self.themeProvider = themeProvider
        self.onSelectTheme = onSelectTheme
        self.viewModel = SettingsThemeModel(theme: initialTheme)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 376),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "设置"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)

        let rootView = SettingsContentView(
            preferences: preferences,
            updater: updater,
            themeModel: viewModel,
            onSelectTheme: { [weak self] newTheme in
                self?.applyTheme(newTheme)
                self?.onSelectTheme(newTheme)
            }
        )
        window.contentView = NSHostingView(rootView: rootView)
        applyTheme(initialTheme)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func present() {
        applyTheme(themeProvider())
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func applyTheme(_ theme: AppTheme) {
        viewModel.theme = theme
        window?.backgroundColor = theme.nsBackgroundColor
        window?.appearance = NSAppearance(named: theme.isDark ? .darkAqua : .aqua)
    }
}

@MainActor
private final class SettingsThemeModel: ObservableObject {
    @Published var theme: AppTheme
    init(theme: AppTheme) {
        self.theme = theme
    }
}

private struct SettingsContentView: View {
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var updater: UpdateService
    @ObservedObject var themeModel: SettingsThemeModel
    let onSelectTheme: (AppTheme) -> Void

    private var isDark: Bool { themeModel.theme.isDark }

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
    private var borderCol: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header
            HStack {
                Text("MDE 设置")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(primaryFg)
                Spacer()
                Text("v\(updater.currentVersion)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(mutedFg)
            }
            .padding(.top, 26)

            // Section 1: Window Close Behavior
            VStack(alignment: .leading, spacing: 8) {
                Text("关闭窗口时的默认行为")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(mutedFg)

                VStack(spacing: 6) {
                    ForEach(WindowCloseBehavior.allCases) { option in
                        let selected = (preferences.closeBehavior == option)
                        Button {
                            preferences.closeBehavior = option
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                    .font(.system(size: 13.5))
                                    .foregroundColor(selected ? accentCol : mutedFg)
                                    .padding(.top, 1.5)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.title)
                                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                                        .foregroundColor(primaryFg)
                                    Text(option.subtitle)
                                        .font(.system(size: 11.5))
                                        .foregroundColor(mutedFg)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selected ? accentCol.opacity(isDark ? 0.12 : 0.08) : cardBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? accentCol.opacity(0.45) : borderCol, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Section 2: Appearance Theme
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("外观主题")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(primaryFg)
                    Text("深色 #272727 · 浅色 #FFFFFF")
                        .font(.system(size: 11))
                        .foregroundColor(mutedFg)
                }

                Spacer()

                HStack(spacing: 3) {
                    themeChip(label: "深色", target: .dark)
                    themeChip(label: "浅色", target: .light)
                }
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(borderCol, lineWidth: 1)
                )
            }
            .padding(.top, 2)

            Divider().overlay(borderCol)

            // Footer: Manual update check
            HStack {
                Text("快捷键 ⌘, 可随时打开设置")
                    .font(.system(size: 11))
                    .foregroundColor(mutedFg)
                Spacer()
                Button("检查更新…") {
                    Task { @MainActor in
                        await updater.checkForUpdates(userInitiated: true)
                    }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(accentCol)
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(bg)
        .ignoresSafeArea(.container, edges: .top)
    }

    private func themeChip(label: String, target: AppTheme) -> some View {
        let active = (themeModel.theme == target)
        return Button {
            onSelectTheme(target)
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: active ? .medium : .regular))
                .foregroundColor(active ? primaryFg : mutedFg)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(active ? (isDark ? Color(white: 0.25) : Color.white) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}

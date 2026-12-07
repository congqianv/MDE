import Foundation

public enum WindowCloseBehavior: String, CaseIterable, Identifiable {
    case ask
    case closeWindow
    case minimize

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ask: return "每次询问"
        case .closeWindow: return "直接关闭窗口"
        case .minimize: return "最小化到程序坞"
        }
    }

    public var subtitle: String {
        switch self {
        case .ask: return "点击关闭按钮时弹窗询问，并可选择记住本次决定"
        case .closeWindow: return "直接关闭当前窗口（有未保存修改时仍会提醒保存）"
        case .minimize: return "不关闭窗口，而是最小化至程序坞，点击应用图标可恢复"
        }
    }
}

@MainActor
public final class AppPreferences: ObservableObject {
    public static let shared = AppPreferences()
    private static let closeBehaviorKey = "mde.windowCloseBehavior.v1"

    @Published public var closeBehavior: WindowCloseBehavior {
        didSet {
            userDefaults.set(closeBehavior.rawValue, forKey: Self.closeBehaviorKey)
        }
    }

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let raw = userDefaults.string(forKey: Self.closeBehaviorKey),
           let saved = WindowCloseBehavior(rawValue: raw) {
            self.closeBehavior = saved
        } else {
            self.closeBehavior = .ask
        }
    }
}

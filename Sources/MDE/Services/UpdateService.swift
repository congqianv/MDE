import AppKit
import Foundation

public struct ReleaseInfo: Equatable, Sendable {
    public let tag: String
    public let version: String
    public let zipURL: URL
    public let releasePageURL: URL

    public init(tag: String, version: String, zipURL: URL, releasePageURL: URL) {
        self.tag = tag
        self.version = version
        self.zipURL = zipURL
        self.releasePageURL = releasePageURL
    }
}

public enum UpdateStatus: Equatable {
    case idle
    case checking
    case available(ReleaseInfo)
    case downloading(ReleaseInfo, Double)
    case installing(ReleaseInfo)
    case failed(String, ReleaseInfo?)
}

@MainActor
public final class UpdateService: NSObject, ObservableObject {
    public nonisolated static let repoOwner = "congqianv"
    public nonisolated static let repoName = "MDE"

    @Published public private(set) var status: UpdateStatus = .idle
    @Published public private(set) var isDismissedForSession: Bool = false
    public private(set) var isTerminatingForUpdate: Bool = false

    public var confirmBeforeRestart: (() -> Bool)?
    public var currentOpenFilePathProvider: (() -> String?)?

    private var periodicCheckTask: Task<Void, Never>?
    private var activeDownloadSession: URLSession?
    private var activeDownloadTask: URLSessionDownloadTask?
    private var activeReleaseForDownload: ReleaseInfo?

    public override init() {
        super.init()
    }

    public var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    public var shouldShowTitleIndicator: Bool {
        switch status {
        case .idle, .checking:
            return false
        case .available:
            return !isDismissedForSession
        case .downloading, .installing, .failed:
            return true
        }
    }

    public func dismissBanner() {
        isDismissedForSession = true
    }

    public func startAutomaticChecks() {
        periodicCheckTask?.cancel()
        periodicCheckTask = Task { [weak self] in
            // Gentle 1.5s startup delay so window launch stays instantaneous
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            while !Task.isCancelled {
                await self?.checkForUpdates(userInitiated: false)
                // Re-check every 30 minutes while running
                try? await Task.sleep(nanoseconds: 30 * 60 * 1_000_000_000)
            }
        }
    }

    public func checkForUpdates(userInitiated: Bool) async {
        switch status {
        case .downloading, .installing:
            return
        default:
            break
        }

        if userInitiated {
            status = .checking
        }

        do {
            let latest = try await Self.fetchLatestRelease()
            if Self.isVersionNewer(remote: latest.version, than: currentVersion) {
                isDismissedForSession = false
                status = .available(latest)
            } else {
                status = .idle
                if userInitiated {
                    presentInfoAlert(
                        title: "当前已是最新版本",
                        message: "MDE v\(currentVersion) 已是最新发布的版本。"
                    )
                }
            }
        } catch {
            if case .available = status {
                // Keep previously discovered available update if background re-check hit transient network drop
            } else {
                status = .idle
            }
            if userInitiated {
                presentInfoAlert(
                    title: "检查更新失败",
                    message: error.localizedDescription
                )
            }
        }
    }

    public func startOnlineUpdate() {
        let targetRelease: ReleaseInfo?
        switch status {
        case .available(let info):
            targetRelease = info
        case .failed(_, let info):
            targetRelease = info
        default:
            targetRelease = nil
        }

        guard let info = targetRelease else { return }

        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension.lowercased() == "app" else {
            // Running via `swift run` debug executable outside an .app bundle
            NSWorkspace.shared.open(info.releasePageURL)
            return
        }

        isDismissedForSession = false
        activeReleaseForDownload = info
        status = .downloading(info, 0.02)

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300
        let session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
        self.activeDownloadSession = session

        var req = URLRequest(url: info.zipURL)
        req.setValue("MDE-Updater/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let task = session.downloadTask(with: req)
        self.activeDownloadTask = task
        task.resume()
    }

    public func openReleasePageInBrowser(_ info: ReleaseInfo?) {
        let fallback = URL(string: "https://github.com/\(Self.repoOwner)/\(Self.repoName)/releases/latest")!
        NSWorkspace.shared.open(info?.releasePageURL ?? fallback)
    }

    // MARK: - GitHub Release Discovery (Zero API Rate-Limit via Web Redirect + API Fallback)

    private nonisolated static func fetchLatestRelease() async throws -> ReleaseInfo {
        if let viaRedirect = try? await fetchViaLatestRedirect() {
            return viaRedirect
        }
        return try await fetchViaGitHubAPI()
    }

    private nonisolated static func fetchViaLatestRedirect() async throws -> ReleaseInfo {
        let latestURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/latest")!
        var req = URLRequest(url: latestURL)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 12
        req.setValue("MDE-Updater", forHTTPHeaderField: "User-Agent")

        let (_, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse,
              (200...399).contains(http.statusCode),
              let finalURL = http.url else {
            throw URLError(.badServerResponse)
        }

        // Expect redirected path: /congqianv/MDE/releases/tag/v1.0.x
        let pathComponents = finalURL.pathComponents
        guard let tagIndex = pathComponents.firstIndex(of: "tag"),
              tagIndex + 1 < pathComponents.count else {
            throw URLError(.cannotParseResponse)
        }

        let tag = pathComponents[tagIndex + 1]
        let version = normalizeVersionString(tag)
        guard !version.isEmpty else {
            throw URLError(.cannotParseResponse)
        }

        let encodedTag = tag.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? tag
        let zipURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/download/\(encodedTag)/MDE-macOS.zip")!
        let pageURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/tag/\(encodedTag)")!
        return ReleaseInfo(tag: tag, version: version, zipURL: zipURL, releasePageURL: pageURL)
    }

    private nonisolated static func fetchViaGitHubAPI() async throws -> ReleaseInfo {
        let apiURL = URL(string: "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest")!
        var req = URLRequest(url: apiURL)
        req.timeoutInterval = 12
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("MDE-Updater", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else {
            throw URLError(.cannotParseResponse)
        }

        let version = normalizeVersionString(tag)
        let htmlURLString = (json["html_url"] as? String)
            ?? "https://github.com/\(repoOwner)/\(repoName)/releases/tag/\(tag)"
        let pageURL = URL(string: htmlURLString)!

        var resolvedZipURL: URL?
        if let assets = json["assets"] as? [[String: Any]] {
            for asset in assets {
                if let name = asset["name"] as? String,
                   name.lowercased().hasSuffix(".zip"),
                   let dl = asset["browser_download_url"] as? String,
                   let u = URL(string: dl) {
                    resolvedZipURL = u
                    break
                }
            }
        }
        let fallbackZip = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/download/\(tag)/MDE-macOS.zip")!
        return ReleaseInfo(tag: tag, version: version, zipURL: resolvedZipURL ?? fallbackZip, releasePageURL: pageURL)
    }

    // MARK: - Pure Semantic Version Helpers (Testable)

    public nonisolated static func normalizeVersionString(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        if let dashIdx = trimmed.firstIndex(of: "-") {
            trimmed = String(trimmed[..<dashIdx])
        }
        return trimmed
    }

    public nonisolated static func isVersionNewer(remote: String, than local: String) -> Bool {
        let rParts = normalizeVersionString(remote).split(separator: ".").map { Int($0) ?? 0 }
        let lParts = normalizeVersionString(local).split(separator: ".").map { Int($0) ?? 0 }
        let maxCount = max(rParts.count, lParts.count)
        guard maxCount > 0 else { return false }

        for idx in 0..<maxCount {
            let r = idx < rParts.count ? rParts[idx] : 0
            let l = idx < lParts.count ? lParts[idx] : 0
            if r != l {
                return r > l
            }
        }
        return false
    }

    // MARK: - Extraction, Verification & Atomic App Swap

    private func installDownloadedZip(at tempFileURL: URL, release: ReleaseInfo) {
        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mde-update-\(UUID().uuidString)", isDirectory: true)
        let zipCopyURL = stagingDir.appendingPathComponent("MDE-macOS.zip")
        let extractDir = stagingDir.appendingPathComponent("extracted", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: tempFileURL, to: zipCopyURL)
        } catch {
            try? FileManager.default.removeItem(at: stagingDir)
            status = .failed("准备更新缓存失败", release)
            return
        }

        status = .installing(release)

        Task { [weak self] in
            do {
                let extractedAppURL = try await Self.extractAndValidateArchive(
                    zipURL: zipCopyURL,
                    extractDir: extractDir
                )
                self?.finalizeSwapAndRelaunch(
                    extractedAppURL: extractedAppURL,
                    stagingDir: stagingDir,
                    release: release
                )
            } catch {
                try? FileManager.default.removeItem(at: stagingDir)
                self?.status = .failed("校验更新包失败", release)
            }
        }
    }

    private nonisolated static func extractAndValidateArchive(zipURL: URL, extractDir: URL) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            try Self.runProcess("/usr/bin/ditto", arguments: ["-x", "-k", zipURL.path, extractDir.path])

            let extractedAppURL = extractDir.appendingPathComponent("MDE.app", isDirectory: true)
            let extractedBinary = extractedAppURL.appendingPathComponent("Contents/MacOS/MDE")
            guard FileManager.default.isExecutableFile(atPath: extractedBinary.path) else {
                throw NSError(domain: "MDEUpdater", code: 2, userInfo: [NSLocalizedDescriptionKey: "更新包结构无效"])
            }

            _ = try? Self.runProcess("/usr/bin/xattr", arguments: ["-cr", extractedAppURL.path])
            try Self.runProcess("/usr/bin/codesign", arguments: ["--verify", "--deep", extractedAppURL.path])
            return extractedAppURL
        }.value
    }

    private func finalizeSwapAndRelaunch(extractedAppURL: URL, stagingDir: URL, release: ReleaseInfo) {
        let targetAppURL = Bundle.main.bundleURL
        let parentDir = targetAppURL.deletingLastPathComponent().path

        guard FileManager.default.isWritableFile(atPath: parentDir) else {
            // Reveal extracted MDE.app in Finder if install directory requires admin elevation
            NSWorkspace.shared.activateFileViewerSelecting([extractedAppURL])
            status = .failed("当前目录无写入权限，已为你打开新版本文件", release)
            return
        }

        if let confirm = confirmBeforeRestart, !confirm() {
            // User cancelled closing dirty document; abort restart without losing work
            try? FileManager.default.removeItem(at: stagingDir)
            status = .available(release)
            return
        }

        let currentPID = String(ProcessInfo.processInfo.processIdentifier)
        let reopenFile = currentOpenFilePathProvider?() ?? ""

        let swapScript = """
        OLD_PID="$1"
        NEW_APP="$2"
        TARGET_APP="$3"
        STAGING_DIR="$4"
        REOPEN_FILE="$5"

        for _ in $(seq 1 150); do
          if ! kill -0 "$OLD_PID" 2>/dev/null; then
            break
          fi
          sleep 0.1
        done

        BACKUP_APP="${TARGET_APP}.backup.$$"
        if mv "$TARGET_APP" "$BACKUP_APP" && mv "$NEW_APP" "$TARGET_APP"; then
          rm -rf "$BACKUP_APP"
          /usr/bin/xattr -cr "$TARGET_APP" 2>/dev/null || true
          if [ -n "$REOPEN_FILE" ] && [ -e "$REOPEN_FILE" ]; then
            /usr/bin/open "$TARGET_APP" --args "$REOPEN_FILE"
          else
            /usr/bin/open "$TARGET_APP"
          fi
        else
          if [ ! -d "$TARGET_APP" ] && [ -d "$BACKUP_APP" ]; then
            mv "$BACKUP_APP" "$TARGET_APP"
          fi
          /usr/bin/open "$TARGET_APP"
        fi
        rm -rf "$STAGING_DIR"
        """

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = [
            "-c",
            swapScript,
            "mde-updater",
            currentPID,
            extractedAppURL.path,
            targetAppURL.path,
            stagingDir.path,
            reopenFile
        ]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
            isTerminatingForUpdate = true
            NSApp.terminate(nil)
        } catch {
            try? FileManager.default.removeItem(at: stagingDir)
            status = .failed("启动更新助手失败", release)
        }
    }

    @discardableResult
    private nonisolated static func runProcess(_ launchPath: String, arguments: [String]) throws -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: launchPath)
        p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw NSError(
                domain: "MDEUpdater",
                code: Int(p.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: "\(launchPath) exited with code \(p.terminationStatus)"]
            )
        }
        return p.terminationStatus
    }

    private func presentInfoAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "好的")
        alert.runModal()
    }
}

// MARK: - URLSessionDownloadDelegate

extension UpdateService: URLSessionDownloadDelegate {
    nonisolated public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(0.99, max(0.02, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        Task { @MainActor [weak self] in
            guard let self = self, let info = self.activeReleaseForDownload else { return }
            if case .downloading = self.status {
                self.status = .downloading(info, fraction)
            }
        }
    }

    nonisolated public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        // Move out of URLSession's ephemeral location synchronously before delegate returns!
        let preservedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mde-dl-\(UUID().uuidString).zip")

        let httpCode = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: location.path)[.size] as? Int64) ?? 0

        guard (200...299).contains(httpCode), fileSize > 50_000 else {
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.status = .failed("下载安装包无效 (HTTP \(httpCode))", self.activeReleaseForDownload)
                self.cleanupDownloadSession()
            }
            return
        }

        do {
            try FileManager.default.moveItem(at: location, to: preservedURL)
            Task { @MainActor [weak self] in
                guard let self = self, let info = self.activeReleaseForDownload else {
                    try? FileManager.default.removeItem(at: preservedURL)
                    return
                }
                self.cleanupDownloadSession()
                self.installDownloadedZip(at: preservedURL, release: info)
            }
        } catch {
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.status = .failed("保存更新包失败", self.activeReleaseForDownload)
                self.cleanupDownloadSession()
            }
        }
    }

    nonisolated public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let error = error else { return }
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            self.status = .failed("网络下载中断：\(error.localizedDescription)", self.activeReleaseForDownload)
            self.cleanupDownloadSession()
        }
    }

    private func cleanupDownloadSession() {
        activeDownloadTask = nil
        activeDownloadSession?.finishTasksAndInvalidate()
        activeDownloadSession = nil
    }
}

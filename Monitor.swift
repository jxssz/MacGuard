import Foundation
import ServiceManagement
import AppKit
import SwiftUI

enum Lang: String, CaseIterable, Identifiable {
    case zh, en
    var id: String { rawValue }
    var label: String { self == .zh ? "中文" : "English" }
}

enum ThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    func title(_ lang: Lang) -> String {
        switch self {
        case .system: return lang == .zh ? "跟随本机" : "System"
        case .light: return lang == .zh ? "白天" : "Light"
        case .dark: return lang == .zh ? "黑夜" : "Dark"
        }
    }
}

struct LogEntry: Identifiable {
    let id = UUID()
    let time: Date
    let title: String
    let detail: String
    let ok: Bool
}

struct CleanResult {
    var killed: Int
    var freedMB: Double
    var seconds: Double
    var current: Int
    var procsBefore: Int
    var procsAfter: Int
    var rebound: Int? = nil
    var time: Date
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let ok: Bool
}

// MARK: - 开机自启 / 后台运行（都走系统登记，开关与系统设置同步）

enum RegResult {
    case enabled            // 已生效
    case pending            // 已提交，等用户在系统设置里允许
    case failed(String)     // 失败
}

enum LoginItem {
    /// 登录项（系统设置 → 通用 → 登录项 → 登录时打开）
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) -> RegResult {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            let st = SMAppService.mainApp.status
            if on, st == .requiresApproval { return .pending }
            return .failed(error.localizedDescription)
        }
        let st = SMAppService.mainApp.status
        if on {
            switch st {
            case .enabled: return .enabled
            case .requiresApproval: return .pending
            default: return .failed("未生效（状态 \(st.rawValue)）")
            }
        }
        return st == .enabled ? .failed("取消失败") : .enabled
    }
}

// MARK: - 状态

final class Monitor: ObservableObject {
    @Published var snap = Snapshot()
    @Published var log: [LogEntry] = []
    @Published var busy = false
    @Published var report = ""
    @Published var showReport = false
    @Published var lastClean: CleanResult? = nil
    @Published var refreshing = false
    @Published var pane: Pane = .overview
    @Published var selectedProc: Int? = nil
    @Published var toast: Toast? = nil
    @Published var sidebarCollapsed = false
    @Published var autoCleanRunning = false

    @Published var lang: Lang = .zh { didSet { UD.set(lang.rawValue, forKey: K.lang); notifyWindowTitle() } }
    @Published var theme: ThemeMode = .system {
        didSet {
            UD.set(theme.rawValue, forKey: K.theme)
            applyTheme()
        }
    }
    @Published var autoClean: Bool = false { didSet { UD.set(autoClean, forKey: K.auto); scheduleAutoClean() } }
    @Published var backgroundRun: Bool = true {
        didSet {
            guard backgroundRun != oldValue else { return }
            applyBackground()
            showToast(t(backgroundRun ? "关闭窗口将只收起，进程继续监控" : "关闭窗口将直接退出",
                         backgroundRun ? "Closing the window now only hides it" : "Closing the window now quits"), ok: true)
        }
    }
    @Published var launchAtLogin: Bool = false {
        didSet {
            guard launchAtLogin != oldValue else { return }
            switch LoginItem.set(launchAtLogin) {
            case .enabled:
                showToast(t(launchAtLogin ? "已加入系统登录项" : "已从系统登录项移除",
                             launchAtLogin ? "Added to login items" : "Removed from login items"), ok: true)
            case .pending:
                showToast(t("已提交，请在系统设置-登录项里允许", "Submitted — allow it in Login Items"), ok: true)
            case .failed(let msg):
                toast = Toast(text: msg, ok: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.dismissToast() }
                DispatchQueue.main.async { self.launchAtLogin = LoginItem.isEnabled }
            }
        }
    }

    private enum K {
        static let lang = "pg.lang"
        static let theme = "pg.theme"
        static let auto = "pg.autoClean"
        static let bg = "pg.background"
    }
    private let UD = UserDefaults.standard

    @Published var uptimeText: String = "—"
    private var timer: Timer?
    private var autoTimer: Timer?
    private var uptimeTimer: Timer?
    private var activity: NSObjectProtocol?

    init() {
        if let v = UD.string(forKey: K.lang), let l = Lang(rawValue: v) { lang = l }
        if let v = UD.string(forKey: K.theme), let t = ThemeMode(rawValue: v) { theme = t }
        autoClean = UD.bool(forKey: K.auto)
        backgroundRun = (UD.object(forKey: K.bg) as? Bool) ?? true
        launchAtLogin = LoginItem.isEnabled
    }

    func t(_ zh: String, _ en: String) -> String { lang == .zh ? zh : en }

    var windowTitle: String { t("进程守护", "Process Guard") }

    private func notifyWindowTitle() {
        DispatchQueue.main.async {
            for w in NSApp.windows where w.isVisible {
                w.title = self.windowTitle
            }
        }
    }

    func start() {
        refresh()
        if ProcessInfo.processInfo.arguments.contains("--autoclean") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.clean() }
        }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--pane-services") { pane = .services }
        if args.contains("--pane-processes") { pane = .processes }
        if args.contains("--pane-logs") { pane = .logs }
        if args.contains("--pane-settings") { pane = .settings }
        if args.contains("--pane-sources") { pane = .sources }
        if args.contains("--collapsed") { sidebarCollapsed = true }
        if args.contains("--test-login") { launchAtLogin = true }
        if args.contains("--lang-en") { lang = .en }
        if args.contains("--demo-toast") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.showToast(self.t("结束 52 个实例，释放约 606 MB", "Ended 52 instances, freed about 606 MB"), ok: true)
            }
        }
        if args.contains("--light") { theme = .light }
        if args.contains("--dark") { theme = .dark }

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        uptimeText = uptimeString(lang)
        uptimeTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.uptimeText = self?.uptimeString(self?.lang ?? .zh) ?? "—"
        }
        scheduleAutoClean()
        applyBackground()
        applyTheme()
    }

    // 直接改窗口外观，切换即时生效，不会残留白色
    func applyTheme() {
        DispatchQueue.main.async {
            let appearance: NSAppearance?
            switch self.theme {
            case .system: appearance = nil
            case .light: appearance = NSAppearance(named: .aqua)
            case .dark: appearance = NSAppearance(named: .darkAqua)
            }
            for w in NSApp.windows {
                w.appearance = appearance
                w.contentView?.needsDisplay = true
                w.invalidateShadow()
            }
        }
    }

    // MARK: 后台运行

    private func applyBackground() {
        if backgroundRun {
            if activity == nil {
                activity = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiatedAllowingIdleSystemSleep, .suddenTerminationDisabled],
                    reason: "进程守护 · 后台监控累积进程")
            }
        } else if let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
        UD.set(backgroundRun, forKey: K.bg)
    }

    // MARK: 持续抑制

    private let appStartedAt = Date()

    func uptimeString(_ lang: Lang) -> String {
        let s = Int(Date().timeIntervalSince(appStartedAt))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return lang == .zh ? "\(h) 小时 \(m) 分 \(sec) 秒" : "\(h)h \(m)m \(sec)s"
    }

    func scheduleAutoClean() {
        autoTimer?.invalidate()
        autoTimer = nil
        autoCleanRunning = autoClean
        guard autoClean else { return }
        autoTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.snap.leakTotal > 4 { self.clean(silent: true) }
        }
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        DispatchQueue.global(qos: .utility).async {
            let s = Collector.collect()
            DispatchQueue.main.async {
                self.snap = s
                self.refreshing = false
            }
        }
    }

    func showToast(_ text: String, ok: Bool = true) {
        let toast = Toast(text: text, ok: ok)
        self.toast = toast
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) { [weak self] in
            if self?.toast?.id == toast.id { self?.toast = nil }
        }
    }

    func dismissToast() { toast = nil }

    // MARK: 清理

    func clean(silent: Bool = false) {
        guard !busy else { return }
        busy = true
        let t0 = Date()
        DispatchQueue.global(qos: .userInitiated).async {
            let before = Collector.collect()
            let killed = before.leakTotal
            let rssText = Shell.run("ps -axo rss=,comm= | grep -E 'SetStoreUpdateService|MTLCompilerService' | awk '{s+=$1} END {print s+0}'")
            let rssKB = Double(rssText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0

            // 两轮清扫：launchd 会在 0.7 秒内把服务拉回来，一轮只能"看起来"清掉
            Shell.run("pkill -f SetStoreUpdateService; pkill -f MTLCompilerService")
            Thread.sleep(forTimeInterval: 0.6)
            Shell.run("pkill -f SetStoreUpdateService; pkill -f MTLCompilerService")
            Thread.sleep(forTimeInterval: 0.6)

            let after = Collector.collect()
            let secs = Date().timeIntervalSince(t0)

            let result = CleanResult(killed: killed,
                                     freedMB: rssKB / 1024.0,
                                     seconds: secs,
                                     current: after.leakTotal,
                                     procsBefore: before.procCount,
                                     procsAfter: after.procCount,
                                     time: Date())

            DispatchQueue.main.async {
                self.snap = after
                self.lastClean = result
                self.busy = false

                let zhShort = killed == 0
                    ? "当前没有堆积，无需清理"
                    : "结束 \(killed) 个实例，释放约 \(Int(result.freedMB)) MB"
                let enShort = killed == 0
                    ? "Nothing piled up. No cleanup needed."
                    : "Ended \(killed) instances, freed about \(Int(result.freedMB)) MB"
                if !silent {
                    self.showToast(self.t(zhShort, enShort), ok: true)
                }

                let zhDetail = killed == 0
                    ? "检测到 0 个堆积实例，无需动作"
                    : "结束 \(killed) 个 · 释放 \(Int(result.freedMB)) MB · 进程 \(before.procCount)→\(after.procCount) · 耗时 \(String(format: "%.1f", secs)) 秒"
                self.log.insert(LogEntry(time: result.time,
                                         title: self.t(killed > 0 ? "清理累积服务" : "清理累积服务 · 无需清理",
                                                       killed > 0 ? "Cleanup" : "Cleanup · none needed"),
                                         detail: self.t(zhDetail, zhDetail),
                                         ok: true), at: 0)

                guard killed > 0 else { return }
                DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
                    let late = Collector.collect()
                    DispatchQueue.main.async {
                        if var c = self.lastClean {
                            c.rebound = late.leakTotal
                            self.lastClean = c
                        }
                        self.snap = late
                        self.log.insert(LogEntry(time: Date(),
                                                 title: self.t("6 秒后复查", "Recheck after 6s"),
                                                 detail: self.t("当前 \(late.leakTotal) 个实例。系统按需重启服务，回升属正常。",
                                                                "\(late.leakTotal) instances now. The system restarts on demand; rebound is normal."),
                                                 ok: true), at: 0)
                    }
                }
            }
        }
    }

    func runScript() {
        let script = "/Users/jinxiao/Doubao/chats/2026-11-28/new-chat/mac-health.sh"
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            var out = Shell.run("'\(script)' 2>&1")
            if out.isEmpty { out = "脚本未找到或无法执行：\(script)" }
            let lines = out.split(separator: "\n").count
            DispatchQueue.main.async {
                self.report = out
                self.showReport = true
                self.busy = false
                self.showToast(self.t("体检完成，输出 \(lines) 行", "Health check done, \(lines) lines"), ok: true)
                self.log.insert(LogEntry(time: Date(),
                                         title: self.t("执行体检脚本", "Run health script"),
                                         detail: self.t("mac-health.sh，输出 \(lines) 行", "mac-health.sh, \(lines) lines"),
                                         ok: true), at: 0)
            }
        }
    }
}

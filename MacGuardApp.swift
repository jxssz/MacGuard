import SwiftUI
import AppKit

/// 菜单栏图标：从 App Bundle 加载 SVG 矢量图标（18pt 紧凑尺寸，无模糊）
enum MenuBarGlyph {
    static let image: NSImage = {
        guard let url = Bundle.main.url(forResource: "menubar-icon", withExtension: "svg"),
              let image = NSImage(contentsOf: url) else {
            // 回退：尝试加载 PNG
            if let url = Bundle.main.url(forResource: "menubar-white-18pt", withExtension: "png"),
               let image = NSImage(contentsOf: url) {
                image.isTemplate = true
                image.size = NSSize(width: 15, height: 18)
                return image
            }
            // 最终回退：系统符号
            let canvas = NSSize(width: 16, height: 16)
            let img = NSImage(size: canvas, flipped: false) { rect in
                let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
                if let shield = NSImage(systemSymbolName: "shield", accessibilityDescription: nil)?
                    .withSymbolConfiguration(cfg) {
                    shield.draw(in: NSRect(x: 1.4, y: 1.2, width: 13.6, height: 13.6),
                                from: .zero, operation: .sourceOver, fraction: 1.0)
                }
                NSColor.black.set()
                let rows: [(CGFloat, CGFloat)] = [(5.0, 4.4), (5.0, 3.6), (5.0, 3.0)]
                let ys: [CGFloat] = [9.4, 8.0, 6.6]
                for (i, r) in rows.enumerated() {
                    let rect = NSRect(x: r.0, y: ys[i], width: r.1, height: 1.0)
                    NSBezierPath(roundedRect: rect, xRadius: 0.5, yRadius: 0.5).fill()
                }
                return true
            }
            img.isTemplate = true
            return img
        }
        image.isTemplate = true
        // SVG viewBox 为 54×66.5，按比例缩放到 18pt 高度
        image.size = NSSize(width: 15, height: 18)
        return image
    }()
}

final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !((UserDefaults.standard.object(forKey: "pg.background") as? Bool) ?? true)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 单实例：登录项可能拉起多份，谁后启动谁退出，避免开两份
        if let id = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
                .filter { $0.processIdentifier != getpid() }
            if let first = others.first {
                first.activate(options: [.activateAllWindows])
                exit(0)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { AppDelegate.widenToolbar() }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { AppDelegate.widenToolbar() }
    }

    /// 在工具栏里插一个弹性空白，把右侧那组按钮顶到最右边
    static func widenToolbar() {
        for w in NSApp.windows {
            guard let tb = w.toolbar else { continue }
            if tb.items.contains(where: { $0.itemIdentifier == .flexibleSpace }) { continue }
            if tb.items.count >= 2 {
                tb.insertItem(withItemIdentifier: .flexibleSpace, at: 1)
            }
        }
    }

    /// 从菜单栏图标唤起主面板
    static func showPanel() {
        NSApp.activate(ignoringOtherApps: true)
        for w in NSApp.windows where w.canBecomeMain {
            w.makeKeyAndOrderFront(nil)
            return
        }
        NSWorkspace.shared.open(Bundle.main.bundleURL)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for w in sender.windows where w.canBecomeMain {
                w.makeKeyAndOrderFront(nil)
                break
            }
        }
        return true
    }
}

@main
struct MacGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var monitor = Monitor()

    var body: some Scene {
        WindowGroup("进程守护", id: "main") {
            ContentView(monitor: monitor)
                .onAppear { monitor.start() }
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1100, height: 720)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("关于进程守护") {
                    let a = NSAlert()
                    a.messageText = monitor.t("进程守护", "Process Guard")
                    a.informativeText = monitor.t("本机系统监控面板。所有数据都在本机采集，不连网、不上传。清理只结束堆积的系统子进程，不删文件、不改系统设置。",
                                                  "On-device system monitor. Everything is collected locally. Cleanup only ends piled-up system child processes; no files or settings are touched.")
                    a.runModal()
                }
            }
            CommandGroup(after: .newItem) {
                Button(monitor.t("立即刷新", "Refresh now")) { monitor.refresh() }
                    .keyboardShortcut("r", modifiers: .command)
                Button(monitor.t("立即清理一次", "Clean once now")) { monitor.clean() }
                    .keyboardShortcut("k", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarContent(monitor: monitor)
        } label: {
            Image(nsImage: MenuBarGlyph.image)
        }
        .menuBarExtraStyle(.menu)
    }
}


struct MenuBarContent: View {
    @ObservedObject var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(monitor.t("打开面板", "Open panel")) {
            NSApp.activate(ignoringOtherApps: true)
            if let w = NSApp.windows.first(where: { $0.canBecomeMain && $0.isVisible }) {
                w.makeKeyAndOrderFront(nil)
            } else {
                openWindow(id: "main")
            }
        }
        Divider()
        Button(monitor.t("立即刷新", "Refresh now")) { monitor.refresh() }
        Button(monitor.t("立即清理", "Clean now")) { monitor.clean() }
        Divider()
        Button(monitor.t("退出", "Quit")) { NSApp.terminate(nil) }
    }
}

import SwiftUI

enum Pane: String, CaseIterable, Identifiable {
    case overview, services, processes, logs, sources, settings

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .overview: return "chart.bar.xaxis"
        case .services: return "square.stack.3d.up"
        case .processes: return "list.bullet.rectangle"
        case .logs: return "clock.arrow.circlepath"
        case .sources: return "magnifyingglass"
        case .settings: return "gearshape"
        }
    }

    var zh: String {
        switch self {
        case .overview: return "概览"
        case .services: return "系统服务"
        case .processes: return "进程"
        case .logs: return "操作记录"
        case .sources: return "数据来源"
        case .settings: return "设置"
        }
    }

    var en: String {
        switch self {
        case .overview: return "Overview"
        case .services: return "Services"
        case .processes: return "Processes"
        case .logs: return "Activity"
        case .sources: return "Sources"
        case .settings: return "Settings"
        }
    }

    func title(_ lang: Lang) -> String { lang == .zh ? zh : en }
}

extension View {
    @ViewBuilder
    func hideWindowTitle() -> some View {
        if #available(macOS 15.0, *) {
            self.toolbar(removing: .title)
        } else {
            self
        }
    }
}

// MARK: - 配色（白天用暖白，不刺眼）

enum Palette {
    static func isLight(_ mode: ThemeMode) -> Bool {
        switch mode {
        case .light: return true
        case .dark: return false
        case .system:
            let match = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
            return match != .darkAqua
        }
    }
    static func scheme(_ m: ThemeMode) -> ColorScheme {
        switch m {
        case .light: return .light
        case .dark: return .dark
        case .system:
            return NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
        }
    }
    static func bg(_ m: ThemeMode) -> Color {
        isLight(m) ? Color(red: 0.984, green: 0.969, blue: 0.941) : Color(nsColor: .windowBackgroundColor)
    }
    static func side(_ m: ThemeMode) -> Color {
        isLight(m) ? Color(red: 0.965, green: 0.939, blue: 0.902) : Color(nsColor: .underPageBackgroundColor)
    }
    static func card(_ m: ThemeMode) -> Color {
        isLight(m) ? Color(red: 1.0, green: 0.995, blue: 0.985) : Color(nsColor: .controlBackgroundColor)
    }
    static func stroke(_ m: ThemeMode) -> Color {
        isLight(m) ? Color(red: 0.88, green: 0.855, blue: 0.80) : Color.secondary.opacity(0.15)
    }
}

// MARK: - 主视图

struct ContentView: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: monitor.sidebarCollapsed ? 64 : 198)
                .clipped()
            Divider()
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: 0)
                .padding(.leading, 20)
                .padding(.trailing, 20)
                .padding(.top, 12)
                .padding(.bottom, 6)

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                statusBar
            }
        }
        .background(Palette.bg(monitor.theme))
        .environment(\.colorScheme, Palette.scheme(monitor.theme))
        .animation(.easeInOut(duration: 0.24), value: monitor.sidebarCollapsed)
        .overlay(alignment: .topTrailing) { toastLayer }
        .hideWindowTitle()
        .toolbar { toolbarContent }
        .sheet(isPresented: $monitor.showReport) {
            ReportSheet(monitor: monitor)
        }
    }

    // MARK: 侧栏

    private var sidebar: some View {
        VStack(spacing: 2) {
            ForEach(Pane.allCases) { p in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color.accentColor)
                        .frame(width: 3, height: 16)
                        .opacity(monitor.pane == p ? 1 : 0)
                    Image(systemName: p.icon)
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 20)
                        .foregroundStyle(monitor.pane == p ? Color.accentColor : .secondary)
                    if !monitor.sidebarCollapsed {
                        Text(p.title(monitor.lang))
                            .font(.callout.weight(monitor.pane == p ? .medium : .regular))
                            .foregroundStyle(monitor.pane == p ? Color.primary : .secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
                .onTapGesture { monitor.pane = p }
                .help(p.title(monitor.lang))
            }

            Spacer()

            Divider()
            HStack(spacing: 6) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .symbolEffect(.pulse, options: .repeating)
                if !monitor.sidebarCollapsed {
                    Text(monitor.t("本机采集", "On-device"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .padding(.top, 8)
        .padding(.horizontal, 6)
        .background(Palette.side(monitor.theme))
    }

    // MARK: 内容区

    @ViewBuilder
    private var detail: some View {
        switch monitor.pane {
        case .overview: OverviewPane(monitor: monitor)
        case .services: ServicesPane(monitor: monitor)
        case .processes: ProcessesPane(monitor: monitor)
        case .logs: LogsPane(monitor: monitor)
        case .sources: SourcesPane(monitor: monitor)
        case .settings: SettingsPane(monitor: monitor)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button {
                withAnimation(.easeInOut(duration: 0.24)) { monitor.sidebarCollapsed.toggle() }
            } label: {
                Image(systemName: "sidebar.left")
            }
            .help(monitor.t("收起/展开侧栏", "Toggle sidebar"))
            .focusable(false)
            .focusEffectDisabled()
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                monitor.refresh()
            } label: {
                Label(monitor.t("刷新", "Refresh"), systemImage: "arrow.clockwise")
            }
            .help(monitor.t("立即重新采集数据", "Re-collect metrics now"))

            Button {
                monitor.runScript()
            } label: {
                Label(monitor.t("体检脚本", "Health script"), systemImage: "stethoscope")
            }
            .help(monitor.t("完整报告", "Full report"))
        }
    }

    // MARK: 悬浮提示（不占布局）

    @ViewBuilder
    private var toastLayer: some View {
        if let toast = monitor.toast {
            HStack(spacing: 8) {
                Image(systemName: toast.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(toast.ok ? .green : .orange)
                Text(toast.text)
                    .font(.callout.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.18)))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .padding(.top, 12)
            .padding(.trailing, 16)
            .transition(.asymmetric(
                insertion: .scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity),
                removal: .scale(scale: 0.97, anchor: .topTrailing).combined(with: .opacity)))
            .animation(.spring(response: 0.42, dampingFraction: 0.72), value: monitor.toast)
            .onTapGesture { monitor.dismissToast() }
        }
    }

    // MARK: 状态栏

    private var statusBar: some View {
        HStack(spacing: 16) {
            Label(monitor.t("更新于 \(monitor.snap.updated.formatted(date: .omitted, time: .standard))",
                            "Updated \(monitor.snap.updated.formatted(date: .omitted, time: .standard))"),
                  systemImage: "clock")
            if let c = monitor.lastClean, c.killed > 0 {
                Label(monitor.t("上次清理 \(c.killed) 个 · 释放 \(Int(c.freedMB)) MB",
                                "Last run: \(c.killed) ended · \(Int(c.freedMB)) MB freed"),
                      systemImage: "arrow.down.circle")
                    .foregroundStyle(.secondary)
            }
            if monitor.autoCleanRunning {
                Label(monitor.t("持续抑制中", "Guard active"), systemImage: "shield.lefthalf.filled")
                    .foregroundStyle(.green)
            }
            Spacer()
            Text(monitor.t("\(monitor.snap.procCount) 进程 · \(monitor.snap.leakTotal) 个堆积实例",
                           "\(monitor.snap.procCount) processes · \(monitor.snap.leakTotal) piled up"))
            Text("swap \(String(format: "%.2f", monitor.snap.swapGB)) GB")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(Palette.side(monitor.theme))
    }
}

// 侧栏收起按钮（收起到 64pt 只留图标，不会完全关闭）
struct ToolbarNavToggle: View {
    @ObservedObject var monitor: Monitor
    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.24)) { monitor.sidebarCollapsed.toggle() }
        } label: {
            Label(monitor.t("收起/展开侧栏", "Toggle sidebar"), systemImage: "sidebar.leading")
        }
        .help(monitor.t("收起后只留图标，不会完全消失", "Collapsing keeps icons visible"))
    }
}

// MARK: - 概览

struct OverviewPane: View {
    @ObservedObject var monitor: Monitor
    private var s: Snapshot { monitor.snap }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                systemStrip
                healthSection
                memorySection
                cpuSection
            }
            .padding(20)
        }
    }

    private var systemStrip: some View {
        HStack(spacing: 0) {
            info(monitor.t("机型", "Model"), "\(s.model) · \(s.cpuName)")
            Divider().frame(height: 26)
            info(monitor.t("系统", "System"), "macOS \(s.osVersion)")
            Divider().frame(height: 26)
            info(monitor.t("运行时长", "Uptime"), monitor.uptimeText)
            Divider().frame(height: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(monitor.t("负载 1/5/15 分 · \(s.cores) 核", "Load 1/5/15 min · \(s.cores) cores"))
                    .font(.caption).foregroundStyle(.secondary)
                Text(s.loadAvg).font(.callout.weight(.medium)).lineLimit(1)
                Text(monitor.t("1 分 · 5 分 · 15 分", "1 min · 5 min · 15 min"))
                    .font(.system(size: 9)).foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
    }

    private func info(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.medium)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }

    private var healthSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(monitor.t("健康三指标", "Three health checks"),
                         trailing: monitor.t("判定依据：内存换页 / 内存压力 / 散热降频",
                                            "Based on: pageouts / memory pressure / throttling"))
            VStack(spacing: 0) {
                healthRow(ok: s.swapOK,
                          title: monitor.t("内存够不够用", "Is memory enough?"),
                          value: s.swapOK
                            ? monitor.t("0 GB · 够用，没往硬盘倒内存", "0 GB · enough, nothing spilled to disk")
                            : String(format: monitor.t("%.2f GB · 已开始往硬盘倒内存", "%.2f GB · spilling to disk"), s.swapGB),
                          src: "sysctl vm.swapusage · swap")
                Divider()
                healthRow(ok: s.memOK,
                          title: monitor.t("系统评估可用内存", "Memory available (system view)"),
                          value: s.freePct < 0 ? monitor.t("读取失败", "unavailable") : "\(s.freePct)%",
                          src: "memory_pressure · jetsam")
                Divider()
                healthRow(ok: s.thermalOK,
                          title: monitor.t("散热与降频", "Thermals & throttling"),
                          value: s.thermalOK
                            ? monitor.t("不烫 · 满速运行", "Cool · full speed")
                            : monitor.t("已降频至 \(s.thermalLimit)%", "Throttled to \(s.thermalLimit)%"),
                          src: "pmset -g therm · thermalmonitord")
            }
            .background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))

            Text(monitor.t("swap 通俗解释：内存快满时，系统会把不常用的内容临时写到硬盘，这就是“换页”。这一项是 0，说明内存一直够用。",
                           "swap in plain words: when RAM fills up, macOS parks cold content on disk. This row is 0, so memory never ran out."))
                .font(.caption)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func healthRow(ok: Bool, title: String, value: String, src: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? .green : .orange)
                .font(.system(size: 15))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout).foregroundStyle(.secondary)
                Text(src).font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            Text(value).font(.callout.weight(.semibold)).monospacedDigit()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var memorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(monitor.t("内存构成", "Memory composition"),
                         trailing: "\(monitor.t("物理", "Physical")) \(String(format: "%.0f", s.anonGB + s.cacheGB + s.wiredGB + s.compGB + s.freeGB)) GB")
            MemoryBar(snap: s)
            HStack(spacing: 22) {
                legend(monitor.t("应用", "Apps"), s.anonGB, .blue)
                legend(monitor.t("文件缓存", "File cache"), s.cacheGB, .teal)
                legend(monitor.t("有线", "Wired"), s.wiredGB, .orange)
                legend(monitor.t("压缩", "Compressed"), s.compGB, .purple)
                legend(monitor.t("空闲", "Free"), s.freeGB, .gray)
            }
            .padding(.top, 2)
        }
    }

    private func legend(_ name: String, _ gb: Double, _ color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 9, height: 9)
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(String(format: "%.1f", gb)).font(.caption.weight(.medium)).monospacedDigit()
        }
    }

    private var cpuSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(monitor.t("CPU 占用前五", "Top 5 by CPU"),
                         trailing: monitor.t("瞬时采样 · 数据来自 top", "Live sample · from top"))
            VStack(spacing: 0) {
                ForEach(Array(s.topProcs.prefix(5).enumerated()), id: \.element.id) { idx, p in
                    if idx > 0 { Divider() }
                    HStack(spacing: 12) {
                        Text(p.name)
                            .font(.callout)
                            .lineLimit(1)
                            .frame(width: 190, alignment: .leading)
                        Text(p.owner)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text(String(format: "%.1f%%", p.cpu))
                            .font(.callout.monospacedDigit().weight(.medium))
                            .foregroundStyle(p.cpu > 60 ? .red : .primary)
                            .frame(width: 60, alignment: .trailing)
                        Text("\(Int(p.memMB)) MB")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 66, alignment: .trailing)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }
            }
            .background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func sectionTitle(_ t: String, trailing: String) -> some View {
        HStack {
            Text(t).font(.headline)
            Spacer()
            Text(trailing).font(.caption).foregroundStyle(.tertiary)
        }
    }
}

struct MemoryBar: View {
    let snap: Snapshot

    var body: some View {
        GeometryReader { geo in
            let total = max(0.01, snap.anonGB + snap.cacheGB + snap.wiredGB + snap.compGB + snap.freeGB)
            HStack(spacing: 2) {
                seg(snap.anonGB, total, geo.size.width, .blue)
                seg(snap.cacheGB, total, geo.size.width, .teal)
                seg(snap.wiredGB, total, geo.size.width, .orange)
                seg(snap.compGB, total, geo.size.width, .purple)
                seg(snap.freeGB, total, geo.size.width, .gray)
            }
        }
        .frame(height: 22)
        .background(.quaternary.opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func seg(_ value: Double, _ total: Double, _ width: CGFloat, _ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color.opacity(0.85))
            .frame(width: max(0, width * CGFloat(value / total) - 2))
    }
}

// MARK: - 系统服务

struct ServicesPane: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(monitor.t("堆积型系统服务", "Piling-up system services"))
                        .font(.title3.weight(.semibold))
                    Text(monitor.t("这些是苹果系统框架按需拉起的子进程，不属于任何第三方软件：Spotlight 语义索引和 GPU 着色器编译，各开一条连接就新起一个进程，用完不回收，于是越攒越多。可以清，但系统会立刻按需再拉起来，想长期压住请打开下面的「持续抑制」。",
                                   "These are child processes that macOS frameworks spawn on demand — semantic indexing and GPU shader compiling. Each connection adds an instance that is never reclaimed. You can end them, but macOS respawns them on demand; enable “Persistent guard” below to keep the count low."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ForEach(monitor.snap.services) { svc in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(svc.name)
                                .font(.system(.body, design: .monospaced).weight(.medium))
                            Spacer()
                            Text(monitor.t("\(svc.count) 个实例", "\(svc.count) instances"))
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .foregroundStyle(color(svc.count))
                            statusPill(svc.count)
                        }
                        Text(purposeText(svc))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Label(svc.framework, systemImage: "shippingbox")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.card(monitor.theme), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Palette.stroke(monitor.theme), lineWidth: 1)
                    )
                }

                Text(monitor.t("清理入口和「持续抑制」都在设置页。清理只会结束上面两类子进程，不删文件、不改系统设置。",
                               "Cleanup and Persistent guard live in Settings. Cleanup only ends those child processes — no files or system settings touched."))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
        }
    }

    private func purposeText(_ svc: ServiceRow) -> String {
        guard monitor.lang == .en else { return svc.purpose }
        if svc.name.contains("SetStoreUpdateService") {
            return "Biome semantic index · Spotlight search / Siri suggestions / App Intents"
        }
        if svc.name.contains("MTLCompilerService") {
            return "GPU shader compiling · shared by WindowServer, Chrome, Doubao"
        }
        return svc.purpose
    }

    private func color(_ n: Int) -> Color {
        n <= 4 ? .green : (n <= 10 ? .orange : .red)
    }

    private func statusPill(_ n: Int) -> some View {
        let text = n <= 4
            ? monitor.t("正常", "OK")
            : (n <= 10 ? monitor.t("偏多", "High") : monitor.t("已堆积", "Piled up"))
        return Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(color(n).opacity(0.15), in: Capsule())
            .foregroundStyle(color(n))
    }
}

// MARK: - 进程

struct ProcessesPane: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(monitor.t("CPU 占用前 18", "Top 18 by CPU")).font(.title3.weight(.semibold))
                    Text(monitor.t("按瞬时 CPU 排序，归属列显示进程来自哪个 app 或系统组件。",
                                   "Sorted by current CPU. The owner column shows which app or system component it belongs to."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(monitor.t("\(monitor.snap.procCount) 个进程在跑", "\(monitor.snap.procCount) processes running"))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(20)

            Table(monitor.snap.topProcs, selection: $monitor.selectedProc) {
                TableColumn("PID") { r in
                    Text("\(r.pid)").monospacedDigit().foregroundStyle(.secondary)
                }
                .width(56)
                TableColumn(monitor.t("进程", "Process")) { r in
                    Text(r.name).lineLimit(1)
                }
                .width(min: 130, ideal: 180)
                TableColumn(monitor.t("归属", "Owner")) { r in
                    Text(r.owner).lineLimit(1).foregroundStyle(.secondary)
                }
                .width(min: 150, ideal: 220)
                TableColumn("CPU %") { r in
                    Text(String(format: "%.1f", r.cpu))
                        .monospacedDigit()
                        .foregroundStyle(r.cpu > 60 ? .red : .primary)
                }
                .width(70)
                TableColumn(monitor.t("内存 MB", "Memory MB")) { r in
                    Text(String(format: "%.0f", r.memMB)).monospacedDigit()
                }
                .width(80)
            }
            .tableStyle(.inset(alternatesRowBackgrounds: true))
            .padding(.horizontal, 12)

            if !monitor.snap.rosetta.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(monitor.t("Rosetta 转译：\(monitor.snap.rosetta.joined(separator: "、")) · Intel 二进制在 M 系列芯片上效率减半",
                                   "Rosetta: \(monitor.snap.rosetta.joined(separator: ", ")) · Intel binaries run slower on Apple silicon"))
                        .font(.callout)
                }
                .padding(14)
            }
        }
    }
}

// MARK: - 操作记录

struct LogsPane: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(monitor.t("操作记录", "Activity")).font(.title3.weight(.semibold))
                    Text(monitor.t("每次清理、复查、体检都会留下来，方便对照。",
                                   "Every cleanup, recheck and health run is recorded here."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(monitor.t("共 \(monitor.log.count) 条", "\(monitor.log.count) entries"))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(20)

            Divider()

            if monitor.log.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(monitor.t("还没有记录", "Nothing yet"))
                        .font(.callout.weight(.medium))
                    Text(monitor.t("去「系统服务」点一次清理，或跑一次体检脚本，这里就会有前后对比。",
                                   "Run a cleanup in Services or a health check, and the before/after lands here."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(monitor.log) { entry in
                            HStack(alignment: .top, spacing: 12) {
                                Text(entry.time.formatted(date: .omitted, time: .standard))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 78, alignment: .leading)
                                Image(systemName: entry.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(entry.ok ? .green : .red)
                                    .frame(width: 16, alignment: .leading)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.title)
                                        .font(.callout.weight(.medium))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(entry.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 11)
                            Divider().padding(.leading, 20)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 数据来源

struct SourcesPane: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        SourcesContent(lang: monitor.lang)
    }
}

// MARK: - 设置

struct SettingsPane: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(monitor.t("设置", "Settings"))
                    .font(.title3.weight(.semibold))

                card(monitor.t("外观", "Appearance")) {
                    VStack(alignment: .leading, spacing: 10) {
                        rowLabel(monitor.t("主题", "Theme"))
                        Picker("", selection: $monitor.theme) {
                            ForEach(ThemeMode.allCases) { m in
                                Text(m.title(monitor.lang)).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        HStack(spacing: 8) {
                            Image(systemName: monitor.theme.icon)
                                .foregroundStyle(.secondary)
                            Text(monitor.t("当前跟随系统时会用系统外观；白天/黑夜强制固定。",
                                           "System follows macOS appearance; Light/Dark force it."))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                card(monitor.t("语言", "Language")) {
                    VStack(alignment: .leading, spacing: 10) {
                        rowLabel(monitor.t("界面语言", "Interface language"))
                        Picker("", selection: $monitor.lang) {
                            ForEach(Lang.allCases) { l in
                                Text(l.label).tag(l)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }

                card(monitor.t("清理", "Cleanup")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Button {
                                monitor.clean()
                            } label: {
                                Label(monitor.t("立即清理一次", "Clean once now"), systemImage: "wand.and.stars")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(monitor.busy)

                            Text(monitor.t("只结束堆积的系统子进程，不删文件、不改设置。",
                                           "Only ends piled-up child processes. No files, no settings changes."))
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Toggle(monitor.t("持续抑制（每分钟自动清一次）", "Persistent guard (auto clean every minute)"),
                               isOn: $monitor.autoClean)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        Text(monitor.t("打开后，只在堆积数超过 4 时才动手，平时完全不打扰。",
                                       "When on, it only acts when more than 4 instances piled up."))
                            .font(.caption).foregroundStyle(.tertiary)
                    }
                }

                card(monitor.t("运行方式", "Running")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(monitor.t("开机自启动", "Launch at login"), isOn: $monitor.launchAtLogin)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        Toggle(monitor.t("关窗仅收起", "Hide on window close"), isOn: $monitor.backgroundRun)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        Text(monitor.t("打开后，点红点是收起窗口、进程继续监控；点 Dock 图标展开。",
                                       "When on, the red button hides the window and the process keeps watching; click the Dock icon to bring it back."))
                            .font(.caption).foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                card(monitor.t("关于", "About")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(monitor.t("进程守护 · 本机系统监控面板", "Process Guard · on-device monitor"))
                            .font(.callout.weight(.medium))
                        Text(monitor.t("所有数据来自本机采集、不上传。", "All data is collected on this Mac; nothing is uploaded."))
                            .font(.caption).foregroundStyle(.secondary)
                        Text(monitor.t("版本：1.0", "Version: 1.0"))
                            .font(.caption).foregroundStyle(.tertiary)
                    }
                }

                Spacer(minLength: 20)
            }
            .padding(20)
        }
    }

    private func rowLabel(_ t: String) -> some View {
        Text(t).font(.callout).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card(monitor.theme), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Palette.stroke(monitor.theme), lineWidth: 1)
        )
    }
}

// MARK: - 弹窗

struct ReportSheet: View {
    @ObservedObject var monitor: Monitor

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(monitor.t("体检报告", "Health report")).font(.headline)
                Spacer()
                Button(monitor.t("关闭", "Close")) { monitor.showReport = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(14)
            Divider()
            ScrollView {
                Text(monitor.report)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        }
        .frame(width: 720, height: 620)
    }
}

struct SourcesContent: View {
    let lang: Lang

    private func T(_ zh: String, _ en: String) -> String { lang == .zh ? zh : en }

    private var blocks: [(String, [String])] {
        [
            (T("指标采集", "Metrics"), [
                T("内存换页 swap        sysctl vm.swapusage → XNU 内核虚拟内存子系统",
                  "swap                 sysctl vm.swapusage → XNU VM subsystem"),
                T("可用内存百分比     memory_pressure → kern.memorystatus_vm_pressure_level / jetsam",
                  "Available memory %   memory_pressure → kern.memorystatus_vm_pressure_level / jetsam"),
                T("应用·缓存·有线内存 vm_stat → Mach host_statistics64，页大小 16384 字节",
                  "App/cache/wired      vm_stat → Mach host_statistics64, 16384-byte pages"),
                T("进程数量           ps -axo pid,rss,comm → BSD 进程表",
                  "Process count        ps -axo pid,rss,comm → BSD process table"),
                T("CPU 占用           top 两次采样 → host_processor_info / task_info",
                  "CPU usage            top double sample → host_processor_info / task_info"),
                T("散热与降频         pmset -g therm → thermalmonitord + powerd",
                  "Thermals             pmset -g therm → thermalmonitord + powerd")
            ]),
            (T("堆积型系统服务", "Piled-up services"), [
                "SetStoreUpdateService",
                T("  路径   /System/Library/PrivateFrameworks/CascadeSets.framework/…/SetStoreUpdateService.xpc",
                  "  path   /System/Library/PrivateFrameworks/CascadeSets.framework/…/SetStoreUpdateService.xpc"),
                T("  标识   com.apple.SetStoreUpdateService", "  id     com.apple.SetStoreUpdateService"),
                T("  调用方 com.apple.Biome:BiomeCascade", "  caller com.apple.Biome:BiomeCascade"),
                T("  服务   Spotlight 语义搜索、Siri 建议、App Intents",
                  "  serves Spotlight semantic search, Siri suggestions, App Intents"),
                "",
                "MTLCompilerService",
                T("  路径   /System/Library/Frameworks/Metal.framework/…/MTLCompilerService.xpc",
                  "  path   /System/Library/Frameworks/Metal.framework/…/MTLCompilerService.xpc"),
                T("  标识   com.apple.MTLCompilerService", "  id     com.apple.MTLCompilerService"),
                T("  服务   WindowServer、Chrome、豆包，任何 GPU 绘制",
                  "  serves WindowServer, Chrome, Doubao — any GPU drawing")
            ]),
            (T("进程归属", "Process owners"), [
                T("/Applications/…        该 app 自带，含 Doubao、Chrome、FlClash",
                  "/Applications/…        bundled with the app (Doubao, Chrome, FlClash)"),
                T("WindowServer            SkyLight.framework，所有 GUI 共用",
                  "WindowServer            SkyLight.framework, shared by all GUI"),
                T("mds_stores              Metadata.framework，Spotlight 索引",
                  "mds_stores              Metadata.framework, Spotlight indexing"),
                T("node                    豆包 MCP 插件 McpService.xpc 拉起",
                  "node                    launched by Doubao MCP plugin McpService.xpc"),
                T("/System/…               系统自带组件", "/System/…               built-in components")
            ]),
            (T("体检脚本", "Health script"), [
                T("机型     sysctl hw.model / machdep.cpu.brand_string",
                  "model    sysctl hw.model / machdep.cpu.brand_string"),
                T("系统     sw_vers", "system   sw_vers"),
                T("负载     uptime / vm.loadavg", "load     uptime / vm.loadavg"),
                T("自启     launchctl list + ~/Library/LaunchAgents", "loginitems launchctl list + ~/Library/LaunchAgents"),
                T("磁盘     APFS statfs", "disk     APFS statfs"),
                T("Rosetta  读 Mach-O 头部 cputype，x86_64 跑在 arm64 上即转译",
                  "Rosetta  reads Mach-O cputype; x86_64 on arm64 means translated")
            ]),
            (T("三类归纳", "Three families"), [
                T("你自己的     豆包、Chrome、FlClash、Mos、Snipaste、腾讯柠檬",
                  "Yours         Doubao, Chrome, FlClash, Mos, Snipaste, Tencent Lemon"),
                T("系统框架派生 Biome、Metal、Spotlight、SkyLight",
                  "Framework     Biome, Metal, Spotlight, SkyLight"),
                T("内核         XNU 的虚拟内存、进程表、I/O 栈",
                  "Kernel        XNU VM, process table, I/O stack")
            ])
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(block.0).font(.headline)
                        ForEach(Array(block.1.enumerated()), id: \.offset) { _, line in
                            Text(line.isEmpty ? " " : line)
                                .font(.system(size: 12, design: .monospaced))
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}

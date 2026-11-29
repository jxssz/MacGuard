import Foundation

// MARK: - 命令执行

enum Shell {
    @discardableResult
    static func run(_ script: String) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = ["-c", script]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        do { try p.run() } catch { return "" }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(data: data, encoding: .utf8) ?? ""
    }
}

// MARK: - 数据结构

struct ProcRow: Identifiable {
    let id: Int
    let pid: Int
    let name: String
    let owner: String
    let path: String
    let cpu: Double
    let memMB: Double
}

struct ServiceRow: Identifiable {
    var id: String { name }
    let name: String
    let framework: String
    let purpose: String
    let count: Int
}

struct Snapshot {
    var model: String = "-"
    var cpuName: String = "-"
    var osVersion: String = "-"
    var ramGB: Int = 0
    var cores: Int = 8
    var uptime: String = "-"
    var loadAvg: String = "-"

    var swapGB: Double = 0
    var freePct: Int = -1
    var anonGB: Double = 0
    var wiredGB: Double = 0
    var compGB: Double = 0
    var cacheGB: Double = 0
    var freeGB: Double = 0

    var procCount: Int = 0
    var services: [ServiceRow] = []
    var topProcs: [ProcRow] = []
    var rosetta: [String] = []
    var thermalLimit: Int = 100
    var updated: Date = Date()

    var swapOK: Bool { swapGB < 0.01 }
    var thermalOK: Bool { thermalLimit >= 100 }
    var memOK: Bool { freePct < 0 || freePct >= 60 }
    var leakTotal: Int { services.reduce(0) { $0 + $1.count } }
}

// MARK: - 采集

enum Collector {

    static func owner(for path: String) -> String {
        if path.hasPrefix("/Applications/") {
            let name = path.dropFirst("/Applications/".count)
            return name.split(separator: "/").first.map(String.init) ?? String(name)
        }
        if path.hasPrefix("/System/Applications/") {
            let name = path.dropFirst("/System/Applications/".count)
            return name.split(separator: "/").first.map(String.init) ?? String(name)
        }
        if path.contains("mds_stores") || path.contains("mdworker") { return "Spotlight 索引" }
        if path.contains("WindowServer") { return "SkyLight · 显示合成" }
        if path.contains("MTLCompiler") { return "Metal · 着色器" }
        if path.contains("Kernel") || path == "kernel_task" { return "内核" }
        if path.hasPrefix("/System/") || path.hasPrefix("/usr/libexec") || path.hasPrefix("/usr/sbin") {
            return "系统 · " + (path as NSString).lastPathComponent
        }
        return (path as NSString).lastPathComponent
    }

    static func collect() -> Snapshot {
        var s = Snapshot()

        let script = """
        echo "##SYS"; sw_vers -productVersion; sysctl -n hw.model; sysctl -n machdep.cpu.brand_string; sysctl -n hw.memsize; sysctl -n hw.ncpu; uptime
        echo "##LOAD"; sysctl -n vm.loadavg
        echo "##SWAP"; sysctl -n vm.swapusage
        echo "##MP"; memory_pressure 2>/dev/null | grep 'free percentage'
        echo "##PAGE"; sysctl -n hw.pagesize
        echo "##VM"; vm_stat
        echo "##PS"; ps -axo pid,rss,comm
        echo "##CPU"; top -l 2 -s 1 -o cpu -n 25 -stats pid,cpu 2>/dev/null
        echo "##THERM"; pmset -g therm 2>/dev/null
        echo "##SS"; pgrep -f SetStoreUpdateService | wc -l
        echo "##MTL"; pgrep -f MTLCompilerService | wc -l
        echo "##ROSETTA"; ps -axo comm= | grep "^/Applications/" | sort -u | while IFS= read -r p; do
            [ -e "$p" ] || continue
            info=$(lipo -info "$p" 2>/dev/null)
            case "$info" in
              *arm64*) ;;
              *x86_64*) basename "$p" ;;
            esac
        done
        echo "##END"
        """
        let raw = Shell.run(script)
        var sec: [String: [String]] = [:]
        var cur = ""
        for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
            let t = String(line)
            if t.hasPrefix("##") { cur = String(t.dropFirst(2)); sec[cur] = [] }
            else if !cur.isEmpty { sec[cur, default: []].append(t) }
        }

        // 系统信息
        let sys = sec["SYS"] ?? []
        if sys.count >= 6 {
            s.osVersion = sys[0]
            s.model = sys[1]
            s.cpuName = sys[2]
            s.ramGB = (Int(sys[3]) ?? 0) / 1_073_741_824
            s.cores = Int(sys[4].trimmingCharacters(in: .whitespaces)) ?? 8
            let upSec = Int(ProcessInfo.processInfo.systemUptime)
            s.uptime = "\(upSec / 3600) 小时 \((upSec % 3600) / 60) 分 \(upSec % 60) 秒"
        }
        if let load = (sec["LOAD"] ?? []).first {
            let parts = load.replacingOccurrences(of: "{", with: "").replacingOccurrences(of: "}", with: "")
                .split(separator: " ").filter { $0 != "" }
            if parts.count >= 3 {
                s.loadAvg = String(format: "%.2f / %.2f / %.2f",
                                   Double(parts[0]) ?? 0, Double(parts[1]) ?? 0, Double(parts[2]) ?? 0)
            }
        }

        // swap
        if let line = (sec["SWAP"] ?? []).first, let r = line.range(of: "used = ") {
            let rest = line[r.upperBound...]
            let num = rest.prefix { $0.isNumber || $0 == "." }
            let unit = rest.dropFirst(num.count).trimmingCharacters(in: .whitespaces)
            if let v = Double(num) { s.swapGB = unit.hasPrefix("G") ? v : v / 1024 }
        }

        // 内存压力
        if let line = (sec["MP"] ?? []).first, let r = line.range(of: "percentage: ") {
            s.freePct = Int(line[r.upperBound...].prefix { $0.isNumber }) ?? -1
        }

        // 页大小与 vm_stat
        let pageSize = Double((sec["PAGE"] ?? []).first ?? "16384") ?? 16384
        var stat: [String: Double] = [:]
        for line in sec["VM"] ?? [] {
            guard let c = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<c]).trimmingCharacters(in: .whitespaces)
            let val = line[line.index(after: c)...].trimmingCharacters(in: .whitespaces)
            if let v = Double(val.prefix { $0.isNumber }) { stat[key] = v }
        }
        func gb(_ k: String) -> Double { (stat[k] ?? 0) * pageSize / 1_073_741_824 }
        s.anonGB = gb("Anonymous pages")
        s.wiredGB = gb("Pages wired down")
        s.compGB = gb("Pages occupied by compressor")
        s.cacheGB = gb("File-backed pages")
        s.freeGB = gb("Pages free")

        // 进程表
        var psRows: [(Int, Double, String)] = []
        for line in sec["PS"] ?? [] {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("PID") || t.isEmpty { continue }
            let parts = t.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count >= 3,
                  let pid = Int(parts[0].trimmingCharacters(in: .whitespaces)),
                  let rss = Double(parts[1].trimmingCharacters(in: .whitespaces)) else { continue }
            psRows.append((pid, rss / 1024.0, String(parts[2])))
        }
        s.procCount = psRows.count

        // CPU 采样
        var cpuMap: [(Int, Double)] = []
        for line in sec["CPU"] ?? [] {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("PID") || t.isEmpty { continue }
            let parts = t.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count >= 2 else { continue }
            let p0 = parts[0].trimmingCharacters(in: .whitespaces)
            let p1 = parts[1].trimmingCharacters(in: .whitespaces)
            guard let pid = Int(p0), let cpu = Double(p1) else { continue }
            cpuMap.append((pid, cpu))
        }
        cpuMap.sort { $0.1 > $1.1 }

        let byPid = Dictionary(uniqueKeysWithValues: psRows.map { ($0.0, $0) })
        var rows: [ProcRow] = []
        for (pid, cpu) in cpuMap.prefix(18) {
            guard let info = byPid[pid] else { continue }
            let path = info.2
            var name = (path as NSString).lastPathComponent
            if let r = path.range(of: "/Applications/"), let d = path[r.upperBound...].range(of: ".app") {
                name = String(path[r.upperBound...][..<d.lowerBound])
            } else if path.contains("Doubao Browser Helper") { name = "豆包渲染进程" }
            rows.append(ProcRow(id: pid, pid: pid, name: name,
                                owner: owner(for: path), path: path,
                                cpu: cpu, memMB: info.1))
        }
        s.topProcs = rows

        // 热节流
        let therm = (sec["THERM"] ?? []).joined(separator: "\n")
        if therm.contains("No thermal warning") { s.thermalLimit = 100 }
        else if let r = therm.range(of: "CPU_Speed_Limit") {
            let d = therm[r.upperBound...].drop { !$0.isNumber }.prefix { $0.isNumber }
            s.thermalLimit = Int(d) ?? 100
        }

        // 服务
        let ss = Int(((sec["SS"] ?? []).first ?? "0").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let mtl = Int(((sec["MTL"] ?? []).first ?? "0").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        s.services = [
            ServiceRow(name: "SetStoreUpdateService",
                       framework: "CascadeSets.framework",
                       purpose: "Biome 语义索引 · Spotlight 搜索 / Siri 建议 / App Intents",
                       count: ss),
            ServiceRow(name: "MTLCompilerService",
                       framework: "Metal.framework",
                       purpose: "GPU 着色器编译 · WindowServer / Chrome / 豆包共用",
                       count: mtl)
        ]

        s.rosetta = (sec["ROSETTA"] ?? []).filter { !$0.isEmpty && !$0.hasPrefix("##") }
        s.updated = Date()
        return s
    }
}

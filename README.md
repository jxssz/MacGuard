<div align="center">

<img src="docs/assets/banner.svg" alt="进程守护 · Process Guard" width="100%">

<br>

![macOS](https://img.shields.io/badge/macOS-14.0+-000000?style=for-the-badge&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-333333?style=for-the-badge&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI%20%2B%20AppKit-0A84FF?style=for-the-badge&logo=swift&logoColor=white)
![Version](https://img.shields.io/badge/version-2.0-blue?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)
![On-device](https://img.shields.io/badge/data-on--device%20only-brightgreen?style=for-the-badge)
![Stars](https://img.shields.io/github/stars/jxssz/MacGuard?style=for-the-badge&logo=github)

**中文** | [English](README.en.md)

</div>

> 🛡️ **核心功能：自动处理因进程堆积引起的 Mac 性能下降、发热发烫与风扇狂转。**
>
> 一些系统服务进程会无限堆积，悄悄吃满内存、逼高负载，等你察觉时已经卡顿、发烫、风扇起飞。进程守护常驻菜单栏盯着它们，在堆积失控前**自动清理**，防止内存过载把机器拖垮。
>
> 所有数据都在本机采集，**不连网、不上传**。清理只结束堆积的系统子进程，不删文件、不改系统设置。

---

## 📑 目录

- [它解决什么问题](#-它解决什么问题)
- [展示](#-展示)
- [功能一览](#-功能一览)
- [清理机制](#-清理机制)
- [数据来源](#-数据来源)
- [隐私](#-隐私)
- [系统要求](#-系统要求)
- [构建与运行](#-构建与运行)
- [使用要点](#-使用要点)
- [项目结构](#-项目结构)
- [常见问题](#-常见问题)
- [已知限制](#-已知限制)
- [许可](#-许可)

---

## 🎯 它解决什么问题

macOS 有两个系统服务是「每来一条连接就新起一个进程、用完不回收」的：

| 服务 | 所属框架 | 干什么的 |
|---|---|---|
| 🔍 `SetStoreUpdateService` | CascadeSets.framework | Biome 语义索引，支撑 Spotlight 语义搜索、Siri 建议、App Intents |
| 🎨 `MTLCompilerService` | Metal.framework | GPU 着色器编译，WindowServer、Chrome 等所有 GPU 绘制共用 |

正常时只有几个，堆积时能攒到几十个，每个都占着内存和进程表。它们不属于任何第三方软件，活动监视器里混在一堆系统进程中很难分辨，更没人告诉你「这一坨是可以清的」。

堆积的代价是一条连锁反应：

**进程越攒越多 → 内存被吃满、开始 swap 和压缩 → CPU 与内存压力升高 → 机身发热发烫 → 风扇狂转、触发热降频 → 整机卡顿掉帧。**

进程守护做的事：把这类堆积 **单独数出来、标出来**，并在开启「持续抑制」后每分钟自动巡查、超限自动清理 —— 不需要你盯着面板手动处理。清掉之后系统会按需重新拉起（这是正常机制），所以它解决的是「堆积失控」，不是「禁用服务」：把数量长期压在低位，内存不被吃满，发热和风扇也就不会被点起来。

---

## ✨ 展示

<div align="center">

<img src="docs/assets/logo.svg" alt="进程守护 Logo" width="180">

<br><br>

| 🖥️ 桌面图标 | 🌙 菜单栏（深色） | ☀️ 菜单栏（浅色） |
|:---:|:---:|:---:|
| 渐变圆角底 + 立体分层盾牌 | 白色实体盾牌模板图 | 黑色实体盾牌模板图 |
| `AppIcon.icns` | SVG 矢量 · 自动反色 | SVG 矢量 · 自动反色 |

</div>

**面板速览**（六个页签，每 15 秒自动刷新）：

| 页签 | 看什么 |
|---|---|
| 📊 概览 | 健康三指标（swap / 内存压力 / 热降频）、内存五段构成、CPU 前五 |
| 🧩 系统服务 | 两类堆积服务的实时计数，三档状态：🟢 正常 · 🟠 偏多 · 🔴 已堆积 |
| 📋 进程 | CPU 前 18 + 归属列 + Rosetta 转译提醒 |
| 🕘 操作记录 | 每次清理与复查的前后对比，全部留档 |
| 🔎 数据来源 | 每个指标对应哪条命令、哪个内核子系统，摊开写明 |
| ⚙️ 设置 | 主题 / 语言 / 持续抑制 / 开机自启 / 关窗收起 |

---

## 🚀 功能一览

### 🤖 核心：自动处理

- **持续抑制（自动清理）**：开启后每分钟巡查一次，堆积总数超过 4 自动清理，在内存被吃满、机器发烫之前就把堆积压下去，全程不用人工干预
- **两轮清扫 + 6 秒复查**：针对 launchd 秒级拉起的特性设计，清理结果可验证，不是清了个寂寞（细节见「清理机制」）
- **手动兜底**：菜单栏或 ⌘K 随时一键清理；概览页健康三指标让你一眼看出内存是否过载、是否已被热降频

### 📊 概览

- **系统信息条**：机型与芯片（`hw.model` / `machdep.cpu.brand_string`）、macOS 版本、运行时长、1/5/15 分钟负载与核心数
- **健康三指标**：用三个能落地的数判断机器状态，而不是甩一堆看不懂的曲线
  - 💾 内存够不够用：swap 使用量（`vm.swapusage`），0 GB 说明内存从没被迫往硬盘倒腾
  - 🧠 系统评估可用内存：`memory_pressure` 给出的空闲百分比
  - 🌡️ 散热与降频：`pmset -g therm` 的 `CPU_Speed_Limit`，低于 100 即已被热节流
- **内存构成**：来自 `vm_stat` 的五段构成条 —— 应用（匿名页）、文件缓存、有线、压缩、空闲，单位 GB
- **CPU 占用前五**：瞬时采样榜单，含归属与内存占用

### 🧩 系统服务

- 两类堆积型服务的实时实例数，三档状态徽标：**≤4 正常（绿）· 5–10 偏多（橙）· >10 已堆积（红）**
- 每个服务标注所属框架与实际用途，不搞「点此加速」式恐吓文案

### 📋 进程

- **CPU 占用前 18** 的表格：PID、进程名、**归属**、CPU %、内存 MB
- 归属列是本应用的一个重点：进程按可执行路径归类到它来自哪个 App 或系统组件（例如 `/Applications/…` 归到对应 App，`mdworker` 归到 Spotlight 索引，`WindowServer` 归到 SkyLight 显示合成）
- **Rosetta 提示**：扫描 `/Applications` 下的二进制，用 `lipo -info` 判断是否只有 x86_64 切片，在 Apple 芯片上靠转译运行的应用会被单独列出提醒

### 🕘 操作记录

每次清理、6 秒后复查、体检的执行结果都会留档，带时间与前后对比（结束多少个、释放多少 MB、进程总数变化），方便判断清理是否有效、回升是否正常。

### 🔎 数据来源

把每个指标的出处摊开写明：哪条命令、对应哪个内核/框架子系统（见下文「数据来源」表）。不引用任何第三方数据源。

### ⚙️ 设置

- 🎨 **主题**：跟随系统 / 白天 / 黑夜，切换即时生效
- 🌐 **语言**：中文 / English，全界面即时切换
- 🧹 **立即清理一次**（⌘K）
- 🔁 **持续抑制**：开启后每分钟检查一次，仅当堆积总数超过 4 时才自动清理，平时不打扰
- 🚀 **开机自启动**：走系统 `SMAppService` 登录项登记，开关状态与「系统设置 → 通用 → 登录项」双向同步；若系统要求批准，会提示去登录项里允许
- 🪟 **关窗仅收起**：开启后点关闭按钮只是收起窗口，进程继续在后台监控；点 Dock 图标重新展开

### 🛡️ 菜单栏

- 常驻盾牌模板图标（SVG 矢量，`isTemplate` 自动适配浅/深色菜单栏）
- 菜单提供：打开面板、立即刷新、立即清理、退出

---

## 🧹 清理机制

清理不是无脑 `pkill` 一遍就报功，针对的是 launchd 的按需拉起行为：

1. 先采集一次，统计当前两类服务的实例数与它们的总 RSS
2. **两轮清扫**：`pkill` 两类服务，间隔 0.6 秒再扫一轮 —— 因为 launchd 会在约 0.7 秒内把服务拉回来，只扫一轮只能「看起来清掉」
3. 再次采集，产出结果：结束实例数、释放内存（MB）、全机进程总数前后变化、耗时
4. **6 秒后复查**：再采集一次，把回升数写回结果与操作记录，并明确标注「系统按需重启，回升属正常」
5. 若开启持续抑制，后台每分钟重复判断，堆积总数 > 4 才执行静默清理

清理范围严格限定在上述两类系统子进程，不结束任何用户应用或其它系统进程。

---

## 🔬 数据来源

全部指标由一次集中采集完成（`Metrics.swift` 中 `Collector.collect()` 拼装一条 shell 脚本，按段解析输出），来源如下：

| 指标 | 命令 / 接口 | 对应子系统 |
|---|---|---|
| 机型、芯片、内存、核心数 | `sysctl hw.model / machdep.cpu.brand_string / hw.memsize / hw.ncpu` | 内核 sysctl |
| 系统版本 | `sw_vers -productVersion` | — |
| 负载 | `sysctl vm.loadavg`、`uptime` | XNU 调度 |
| swap 使用量 | `sysctl vm.swapusage` | XNU 虚拟内存 |
| 可用内存百分比 | `memory_pressure` | kern.memorystatus / jetsam |
| 内存构成 | `vm_stat`（页大小取 `hw.pagesize`） | Mach `host_statistics64` |
| 进程表与内存 | `ps -axo pid,rss,comm` | BSD 进程表 |
| CPU 占用 | `top -l 2` 两次采样 | `host_processor_info` / `task_info` |
| 散热降频 | `pmset -g therm` | thermalmonitord + powerd |
| 堆积服务计数 | `pgrep -f SetStoreUpdateService` / `MTLCompilerService` | — |
| Rosetta 检测 | 对 `/Applications` 二进制执行 `lipo -info` | Mach-O 切片 |

---

## 🔒 隐私

- 🚫 不连网：应用没有任何网络请求代码，采集全部来自本机命令
- 🚫 不上传、不埋点、不写日志文件（操作记录只存在内存中，退出即消失）
- 🚫 不需要任何权限申请：不读用户文件，清理动作只涉及结束进程

---

## 💻 系统要求

- macOS 14.0 或更高
- Apple 芯片（构建脚本的目标为 `arm64-apple-macosx14.0`）
- 构建需要 Xcode 命令行工具（提供 `swiftc`）

---

## 🔨 构建与运行

本项目没有 Xcode 工程文件，直接用 `swiftc` 编译源码并由脚本组装 `.app`：

```bash
git clone https://github.com/jxssz/MacGuard.git
cd MacGuard
./build.sh
open "进程守护.app"
```

`build.sh` 做的事：

1. `swiftc -O` 编译四个源文件（`MacGuardApp.swift`、`Metrics.swift`、`Monitor.swift`、`ContentView.swift`）
2. 组装 `进程守护.app` 的标准目录结构并生成 `Info.plist`（Bundle ID `local.jinxiao.processguard`，版本 2.0，`LSUIElement` 菜单栏应用）
3. 拷入 `AppIcon.icns` 与 `menubar-icon.svg`
4. 用 ad-hoc 签名（`codesign --sign -`）临时签名

> ⚠️ ad-hoc 签名意味着首次打开可能被 Gatekeeper 拦一次，在 Finder 里右键 →「打开」即可；这不是上架签名版本。

---

## ⌨️ 使用要点

- 快捷键：**⌘R** 立即刷新，**⌘K** 立即清理一次
- 单实例保护：重复启动时，后启动的实例会激活已有窗口并自行退出，不会开两份
- 看不懂 swap 是什么没关系，概览页里有通俗解释；判断机器健不健康，看健康三指标的三盏灯就够了

### 命令行调试参数

启动时可带参数直接打开指定页签或状态（主要用于调试与截图）：

| 参数 | 作用 |
|---|---|
| `--pane-services` / `--pane-processes` / `--pane-logs` / `--pane-settings` / `--pane-sources` | 启动即打开对应页签 |
| `--autoclean` | 启动 1.2 秒后自动清理一次 |
| `--lang-en` | 以英文界面启动 |
| `--light` / `--dark` | 强制白天 / 黑夜主题 |
| `--collapsed` | 侧边栏收起状态启动 |

---

## 🗂️ 项目结构

| 文件 | 作用 |
|---|---|
| `MacGuardApp.swift` | 入口：`@main`、菜单栏图标加载（SVG 模板图）、单实例保护、菜单栏菜单、关于弹窗 |
| `Metrics.swift` | 数据层：`Shell` 命令执行、`Snapshot` 快照结构、`Collector` 集中采集与解析、进程归属判定 |
| `Monitor.swift` | 状态层：`Monitor` 状态对象 —— 定时刷新、清理流程、持续抑制、登录项登记、主题/语言/后台运行等设置状态、操作记录与 Toast |
| `ContentView.swift` | 界面层：侧边栏与六个页签（概览 / 系统服务 / 进程 / 操作记录 / 数据来源 / 设置）、内存构成条、体检报告弹窗 |
| `build.sh` | 编译 + 组装 `.app` + ad-hoc 签名 |
| `AppIcon.icns` | 桌面应用图标 |
| `menubar-icon.svg` | 菜单栏矢量模板图标（紧贴画布、无留白，运行时按 15×18pt 显示） |
| `docs/assets/logo.svg` | README 展示用 Logo |
| `docs/assets/banner.svg` | README 顶部横幅 |
| `makeicon.swift` | 图标制作辅助脚本（不参与 App 构建） |
| `maskicon.swift` | 图标裁切辅助脚本（不参与 App 构建） |
| `ICON_REPLACEMENT_REPORT.md` | 一次图标替换的交付记录 |

---

## ❓ 常见问题

### Mac 风扇狂转、机身发热发烫，是怎么回事？

常见原因之一是系统进程堆积：某些服务进程越攒越多，内存被吃满后系统开始 swap 和内存压缩，CPU 与内存压力一起升高，机器就会发热、风扇狂转、甚至热降频卡顿。打开进程守护看「系统服务」页签，如果两类服务数量已经标红，就是它在作怪，清理或开启持续抑制即可。

### MTLCompilerService 是什么？数量很多、占用高正常吗？

它是 Metal 框架的 GPU 着色器编译服务，WindowServer、浏览器等所有做 GPU 绘制的程序共用。问题在于它「每条连接新起一个进程、用完不回收」，用久了能堆积几十个。单个不高、成堆就是负担，清掉后系统会按需重新拉起，不影响使用。

### SetStoreUpdateService 是什么？占内存可以结束吗？

它是 CascadeSets / Biome 的语义索引服务，支撑 Spotlight 语义搜索和 Siri 建议，同样是按连接起进程、不回收。可以结束：结束的只是堆积的实例，服务本身由系统按需重启，不会删任何索引文件。

### Mac 内存快满了、swap 使用量很高怎么办？

先看进程守护概览页的健康三指标：swap 大于 0 说明内存已经不够用在往硬盘倒腾。除了关掉不用的大应用，也要排查这类看不见的系统进程堆积 —— 它们不在你打开的软件列表里，关应用关不掉它们。

### 清理完进程又回来了，是不是没清干净？

不是。这两类服务由 launchd 按需拉起，有程序连接就会重新出现，属正常机制。进程守护解决的是「堆积失控」：把数量从几十个压回个位数并长期保持低位，而不是让它永远为零。开启「持续抑制」后每分钟自动巡查，超限自动清理。

### 清理会不会误伤其它进程、删我的文件？

不会。清理范围严格限定在 `SetStoreUpdateService` 与 `MTLCompilerService` 两类系统子进程，不结束任何用户应用，不删文件、不改系统设置，全程本机运行、不联网不上传。

---

## ⚠️ 已知限制

- **清理后回升是正常现象**：两类服务由系统按需拉起，清理压的是堆积量，不是把服务关掉；想长期保持低位请开「持续抑制」
- **仅 Apple 芯片**：构建目标写死 arm64，Intel 机型需要自行调整 `build.sh` 的 `-target`
- **体检脚本入口**（`Monitor.runScript()`）目前写的是作者本机的一条脚本路径，其它机器上该入口不可用，属于待拆出的个人功能
- 设置页「关于」里写的版本号（1.0）与 `Info.plist` 的 2.0 不一致，以 `Info.plist` 为准

---

## 📄 许可

本项目基于 [MIT License](LICENSE) 开源。

---

<div align="center">

**进程守护 · Process Guard** — 本机采集，本地守护。

</div>

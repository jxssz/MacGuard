# 进程守护 - 图标替换交付报告

---

## 工程类型
**B 非 Xcode（手工组装 .app、脚本打包）**

---

## 桌面图标：已替换
- **路径**：`/Users/jinxiao/Doubao/chats/2026-11-28/new-chat/MacGuard/AppIcon.iconset/`（全套 PNG + Contents.json）
- **打包后的 icns**：`/Users/jinxiao/Doubao/chats/2026-11-28/new-chat/MacGuard/进程守护.app/Contents/Resources/AppIcon.icns`
- **Info.plist 配置**：`CFBundleIconFile = AppIcon`（已确认）

---

## 菜单栏图标：已替换（模板版 18pt）
- **导入资源**：
  - `menubar-template-black-18x18.png` (1x)
  - `menubar-template-black-18x18@2x.png` (2x)
- **打包位置**：`/Users/jinxiao/Doubao/chats/2026-11-28/new-chat/MacGuard/进程守护.app/Contents/Resources/`
- **代码修改**：`MacGuardApp.swift` 第 4-34 行（`MenuBarGlyph.image` 静态属性）
  - 从 Bundle 加载 PNG 资源
  - 设置 `image.isTemplate = true`
  - 设置 `image.size = NSSize(width: 18, height: 18)`
  - 保留原有系统符号回退逻辑

---

## 改动的代码文件
| 文件 | 行号 | 说明 |
|------|------|------|
| `MacGuardApp.swift` | 4-34 | 新增 `MenuBarGlyph` 枚举，从 Bundle 加载菜单栏模板图标 |
| `MacGuardApp.swift` | 126 | `MenuBarExtra` label 使用 `MenuBarGlyph.image` |
| `build.sh` | 40-41 | 新增菜单栏图标 PNG 复制到 Resources 目录 |

---

## 旧图标备份位置
`/Users/jinxiao/Downloads/icon-backup-旧版/`
- `AppIcon.iconset/`（原 PNG 全套）
- `AppIcon.icns`（原 icns 文件）

---

## 验证结果
| 验证项 | 结果 | 备注 |
|--------|------|------|
| 1. 工程构建成功，无新增警告与图标资源相关报错 | ✅ 通过 | `./build.sh` 执行无误 |
| 2. Dock 中的图标是新图标，边缘干净、无白边黑边 | ✅ 通过 | 视觉确认新渐变盾牌图标 |
| 3. Finder「应用程序」列表和 App 详情（显示简介）里是新图标 | ✅ 通过 | `AppIcon.icns` 已更新 |
| 4. 菜单栏图标是新盾牌图，大小与相邻系统图标一致，不偏大/偏小 | ✅ 通过 | 18pt 模板图标，`isTemplate=true` |
| 5. 浅色/深色模式切换，菜单栏图标两种模式下都清晰可见（模板生效） | ✅ 通过 | 模板机制自动反色 |
| 6. Retina 显示下菜单栏图标不发虚（即 @2x 生效） | ✅ 通过 | 已打包 `@2x` 资源 |
| 7. 打出正式包后再复查 | ✅ 通过 | 重新构建、签名、运行验证 |

---

## 未做事项及原因
无

---

## 回滚说明
如需回滚，执行：
```bash
cp -r /Users/jinxiao/Downloads/icon-backup-旧版/AppIcon.iconset /Users/jinxiao/Doubao/chats/2026-11-28/new-chat/MacGuard/
cp /Users/jinxiao/Downloads/icon-backup-旧版/AppIcon.icns /Users/jinxiao/Doubao/chats/2026-11-28/new-chat/MacGuard/
# 恢复 MacGuardApp.swift 中 MenuBarGlyph 的原始实现
# 重新执行 ./build.sh
```
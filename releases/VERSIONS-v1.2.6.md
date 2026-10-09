# PiPocket 交付版本清单 — v1.2.6 (195)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 23:5x。
> 本批 = **F6 Pi Packages 选型 + 安全评估**（ISSUE-086）：唯一代码改动 = **安装确认框安全提示**；
> 另一半交付物 = **选型清单与判据**（结论：**本批不预装任何第三方包**）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.6 / 195** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.6-arm64-release.apk` |
| 体积 | **72,280,350 B** |
| sha256 | `0641E48182EADF648C61CD1C2D3DF61F271325154B7C8E83B1157086069486B6` |
| 上一版（交付） | v1.2.5 72,280,826 B sha256 `70440E1E…D9F5F` ⇒ **不同**（−476 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.6/195，**数据保留**）；**手机 PMA110 本轮未接入** |
| 代码基线 | HEAD **`a2d2a26`**（`feat(settings): F6 安装确认框安全提示…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-086 F6）

### 2.1 安全评估（事实全部回源 pi 1.0.4 随包资产）

| 事实 | 出处 |
|---|---|
| 用户级安装落点 = **`<agentDir>/npm`**（App 内即 `pihome/npm`）——与 `auth.json`（API 凭证）**同处 App 私有目录** | `core/package-manager.js:1730-1741` |
| npm 调用 = `install <spec> --prefix <root> --legacy-peer-deps`，**没有 `--ignore-scripts`** ⇒ 依赖包的 `preinstall/install/postinstall` **会在安装时执行** | `core/package-manager.js:1525` |
| 扩展包**在 pi 进程内**加载（源码注释原文），与引擎同权限：文件（含凭证）、网络、工具 | `core/package-manager.js:1506-1509` |
| 包类型 = `extensions`/`skills`/`prompts`/`themes` ⇒ **前两者可执行/可注入，后两者是数据** | `core/package-manager.js:71` |
| 沙盒不具备：git / 外部 CLI / LSP server ⇒ 依赖它们的包装不了或跑不起来 | MEMORY §4；ISSUE-047/048 |
| 现 App 通道：原样回显确认 → `pi install`，结果只显示原文（**App 不判成败** —— pi 参数错误时退出码仍是 0） | `settings_page.dart:445-523` |

### 2.2 代码（唯一改动）

`settings_page.dart` 的 `_cliInstall()` 确认框新增四行安全提示（安装即代码 / npm 安装脚本会执行 /
可读写私有目录含凭证 / 无签名与来源校验 ⇒ 优先数据包），按钮文案改为 **「我已了解，安装」**。
**不改**输入框语义、不改后续 `pi install` 流程。

### 2.3 选型结论（交付物之一，落 `RESEARCH.md` R17 + ISSUE-086 §3）

判据 = ① 是否本项目/移动端真实缺口 ② 数据包 vs 代码包 ③ token 增量（D12） ④ 是否触碰 D16 四项 ⑤ 是否依赖沙盒不具备之物。

- **不装**：`pi-mcp-adapter`/`pi-mcp-extension`（与内置 MCP 重复、且前者会接管内置实现）、`billion-context`（pi 已内置 compaction）、
  `pi-subagents`/`pi-background-tasks`（D16 ③ 多会话并行/后台任务）、`@langfuse/…`（把 prompt 发第三方 ⇒ D8 隐私）、
  `pi-lens`（无 LSP）、`pi-claude-bridge`（无外部 CLI）、`pi-powerline-footer`（TUI 专有）。
- **待评（不预装）**：`pi-web-access`、`@juicesharp/rpiv-ask-user-question`、`@juicesharp/rpiv-todo`
  （扩展 UI 通道现只承诺 `setTitle/setStatus/setWidget` ⇒ 交互能否承载未验证）。
- **样板**：`bigpowers`/`ponytail` 等 **skill（数据包）** ⇒ 优先级：数据包 > 代码包。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 30/30 文件全绿（本项无纯逻辑改动）              ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.6 / versionCode=195 ✅
真机验页            → 确认框逐字含四行安全提示 + 「我已了解，安装」；非白 0.9997 ✅
未安装证明          → 点「取消」退出；`packages` 仍 0 项；设备无残留 node 进程 ✅
```

## 4. 本轮确立的口径

- **App 侧不做「防供应链」的承诺**：npm 生态无签名/来源校验是上游事实，App 能给的是**知情提示**（本轮已加）。
- **数据包（skills/prompts）与代码包（extensions）分级对待**：前者零执行风险，后者需逐个人工评估 —— 已写入 RESEARCH R17 与本文档。
- （沿用）真机对话框交互：**按钮位置随内容撑开而漂移，必须每次重新 dump 现算中心点**（本项第二次按新坐标一次点中）。

## 5. 遗留（如实）

① 「待评」三项的实际可用性**未验证**（需受控安装 + 网络 + 卸载路径 + 回归）⇒ RESEARCH **U14**；
② App **不判 `pi install` 成败**（只显示原文）—— 现状如实记录，未改（判据须看输出文本，见 MEMORY）；
③ 手机侧装机未验；
④ 本项**未做**任何真实安装（含卸载路径演练），故「装一个扩展后 App 的行为」未取真机证据。

## 6. 证据

- 真机：`_scratch/f6-verify-2026-10-09/README.md`（截图 + `uiautomator` 结构 + 未安装证明 + 坐标漂移坑）
- 机制回源：`core/package-manager.js:71,1506-1525,1730-1741`；功能书 §10.2:975-992、§6.2:605
- 选型：`RESEARCH.md` **R17**（+ U14）；`pipocket/issues/ISSUE-086.md`

# PiPocket 交付版本清单 — v1.1.13 (125)

> 本文件是**唯一入库的交付记录**（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。哈希由 Lead 对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。
> 本版主题：**设计稿组件级对齐第一期**（用户指出「UI 与设计方案存在大量错误」后的整改）。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.13 / 125** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.13+125`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.13'` / `kAppVersionCode=125`） |
| 包名 | `com.pipocket.pipoc` / `com.pipocket.pipog` |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |

## 2. 产物与哈希

| 文件 | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.13-arm64-release.apk` | 72,177,950 | `FC40BC55EA104CAC29722D2D1FA6C8F5E89471AC02D0242AD181E4D2D656E842` |
| `releases/pipog-v1.1.13-arm64-release.apk` | 72,166,078 | `DBD5314133078C297EAF455FB67135BAF00A0C7CC7014E720DB7DE57F7EB6F4E` |

**签名**：`450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`（与 v1.1.0~v1.1.12 同证书）。
**版本闸门**：`aapt2 dump badging` → versionCode **125** / versionName **1.1.13**。

## 3. 本版内容（设计稿组件级对齐第一期）

对照 `UI-Design-Gemini/00-MASTER-INDEX-DESIGN-SYSTEM.md` §2 与 `renders/*_phone_portrait_*.png` 逐项整改：

1. **聊天顶栏（§2.1 两行架构）**：第 1 行 = 会话名 + 工作区路径（手机窄屏同样显示）+ **`👥 智能体团队 (N)`**
   按键 + 复制 + ⋮；第 2 行 = 模型/思考 chips + 右侧指标按设计顺序 `上下文 x% · $y · n 条`。
   团队弹层列出**三个真实协作角色**（主调度架构师 = 模型/引擎状态、工具执行器 = 内置工具数、
   自检与安全探针 = 上次自检回执），**不伪造设计稿里的演示数据**。
2. **工具卡（§2.1 消息流）**：MCP 工具名 `mcp__<server>__<tool>` 拆成可读的 `[MCP] server · tool`；
   徽标改为设计稿的「耗时 ✓」（如 `1.7s ✓`）；折叠态新增**一行结果摘要**。
3. **引擎栏（§2.1 右列 / §2.2）**：已加载卡片新增 **MCP 活跃节点 ×N**（配置数快读 + 活跃数惰性 CLI 探测，
   未探测完标注「MCP 配置 ×N」）；四大动作键（连通性自检 / 导出 HTML / 诊断包（三层脱敏）/ 停止引擎）在引擎页与会话右栏齐备。
4. **MCP 三页（`mcp_hub` / `mcp_drawer` / `mcp_oauth`）**：
   - hub：标题「MCP 服务器管理」+ 右上「＋ 添加 Server」；卡片 = 名称 / `命令:`或`URL:` / `暴露策略:` / 状态徽标
     （已连接 / 未连接 / 连接失败）+ http 徽标；项目级只读与 CLI 原文收进「诊断信息」折叠区。
   - drawer：**底部抽屉**表单，字段逐字对齐（服务器标识 / 执行命令（Command）/ 命令行参数（Args）/
     工具暴露等级），主按钮「**保存并重启引擎生效**」（保存后真实重启引擎）。
   - oauth：设备授权弹窗（🔑 + 「MCP OAuth 设备授权」+ 大号验证码 + **复制验证码** + **打开浏览器**）；
     「打开浏览器」走新增的原生 `openUrl`（`ACTION_VIEW`），拉不起时降级为「链接已复制」。
5. **设置页两级树（§2.3）**：**手机竖屏同样渲染左导航 + 右卡片**（128dp / ≥600 200dp / ≥1000 248dp），
   分组含新增的「**MCP 协议生态**」；手机/竖屏顶部为**该主题的签名模块条**。
6. **主题签名组件层**（新增 `app/lib/ui/theme_signature.dart`，18 种形态映射 22 套主题）：
   便当非对称模块 / 瑞士巨型排印 / 玻璃交错卡 / 野兽派粗描边硬投影 / 夸张巨字 / 纯平零影 / 多维分层 /
   软拟态枕垫 / OLED 磷光读数 / Hero 渐变（极光变体）/ 光泽药丸 / 章节标头（PiPoC）/ KPI+决策标签 /
   等宽性能矩阵 / 孟菲斯贴纸 / **Win95 渐变标题栏**（`[_][□][✕]`）/ **动圈 VU 表头** / PiPoG 单色行。
   全部数字取自真实运行态（pi 版本 / 工具数 / MCP / 会话 / 自检 / 引擎状态），**不编造遥测百分比**。

## 4. 验证状态

| 项 | 结论 |
|---|---|
| 宿主机闸门 | `dart analyze` → **No issues found!**；`tools/run-logic-tests.ps1` → **27/27** |
| 平板真机（Xiaomi Pad 7S Pro） | 顶栏两行（团队 3 / 路径 / 指标顺序）✅；工具卡 `bash · {…} · 0.0s ✓` + 结果摘要 ✅；引擎栏签名板三种形态实测（01 便当四格 / 17 Win95 标题栏 / 20 VU 表头）✅；MCP hub + 添加菜单 + drawer 表单 ✅ |
| 手机真机（OPPO PMA110，本轮新装 v1.1.12→v1.1.13） | 顶栏两行 ✅；**设置页两级树**（左导航 + 右卡片）✅；顶部主题签名模块（PiPoC CHAPTER 01）✅；MCP hub「＋ 添加 Server」✅ |
| 未覆盖（如实） | OAuth 真实端点（离线无 OAuth MCP）；其余 15 种签名形态未逐套截图（同一代码路径 + 3 种实测）；手机端 MCP 页曾出现「CLI 未返回 ⇒ 按钮置灰」，本版已加**双层超时护栏**（`runCli` kill + `Future.timeout`），待手机侧复验；`00-MASTER-INDEX` §3 的 220 张渲染图未逐张比对 |

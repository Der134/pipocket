# PiPocket 交付版本清单 — v1.2.12 (201)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 04:0x。
> 本批 = **ISSUE-090 聊天页底栏「会话统计」状态条 + 统计面板**（用户需求，附三张截图）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.12 / 201** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.12-arm64-release.apk` |
| 体积 | **72,292,054 B** |
| sha256 | `87F9375BCA9987E09627E261828A488A8871E6DD97522AFA3831BE6B43E58A78` |
| 上一版（交付） | v1.2.11 72,281,410 B sha256 `D39FDF5D…25F2` ⇒ **不同**（+10,644 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.12/201，数据保留） |

## 2. 变更

1. **底栏状态条**（与「Enter 发送 · Shift+Enter 换行…」**同一行**）：左＝`N 轮 · M 步 · K tok/s`，副串 `X tok · 缓存命中 Y%`；点击开面板。
2. **统计面板**：上半「会话统计」（轮次·步数 / 工具调用 / 模型用时 / 工具调用用时 / 首 token 平均 TTFT / 输出速度 TPS），
   下半「Token 用量」（总量 / 缓存命中 / 未缓存输入 / 缓存读取 / 缓存写入 / 输出 / 费用）。
3. **口径与 pi TUI 一致**（回源 `dist/modes/interactive/components/footer.js`）：用量按 `usage` 累加；
   缓存命中率 = `cacheRead/(input+cacheRead+cacheWrite)`。**时延类只能实时观测**（pi 不落时长）⇒ 历史/导入会话显示 `—`。
4. 新增 `tool_execution_start` 事件处理（此前完全忽略）⇒ 工具调用用时可测。
5. 纯逻辑模块 `app/lib/usage_metrics.dart`（与既有 `session_stats.dart` **职责不同**：后者扫会话文件得条数/费用）；
   新增 `usage_metrics_test.dart`（**36 断言**，含需求截图自带的两处算术恒等式）。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 33/33 文件全绿（新增 usage_metrics_test，36 断言）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.12 / versionCode=201 ✅
真机（历史会话）    → `4 轮 · 52 步 · —` + `1.6M tok · 缓存命中 95.2%`；面板 1,621,621 tok（算术自洽）✅
真机（实时会话）    → `1 轮 · 1 步 · 4 tok/s`；模型用时 1 秒 / **TTFT 802 毫秒** / TPS 4 tok/s ✅
```

## 4. 花费

**真实调用 1 次**（`reply with exactly STATSOK`，新会话）⇒ 面板显示 **`$0.0002`**。

## 5. 遗留（如实）

① 「步」口径 = 助手消息数（模型推进次数），若需 pi TUI 的更细定义要再对齐；
② `tool_execution_start` 配对率未统计（若个别工具不发 start，该次工具用时偏小）——本次实时样本工具调用为 0，未覆盖；
③ 历史/导入会话的时延类指标恒为 `—`（数据源限制）；
④ 手机窄屏只显示主串（未单独取手机截图验证）。

## 6. 证据

- ISSUE-090（需求拆解 / 口径 / 落地 / 真机 / 残余）
- `_scratch/stats-ui-2026-10-10/`：历史会话与实时会话的状态条与面板截图、验证与清理脚本
- 源码：`app/lib/usage_metrics.dart`、`app/lib/chat_reducer.dart`、`app/lib/ui/chat.dart`、`app/lib/chat_page.dart`、`app/test/logic/usage_metrics_test.dart`

# PiPocket 交付版本清单 — v1.2.9 (198)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 01:5x。
> 本批 = **ISSUE-088 带附图消息重复气泡**（回显去重失配）；同批完成 **B12 图片附件真机验证**与 **F5 图像生成能力判定**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.9 / 198** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.9-arm64-release.apk` |
| 体积 | **72,280,750 B** |
| sha256 | `2903E14715C21912C7065658AADA621890691CD83569EAE42CB40683208765D5` |
| 上一版（交付） | v1.2.8 72,280,418 B sha256 `8651422E…CD1B26` ⇒ **不同**（+332 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.9/198，数据保留）；手机 PMA110 仍 v1.2.6（未接入） |

## 2. 变更（ISSUE-088）

`chat_reducer.dart` 的用户回显去重是**精确文本比对**；带附件时 pi 会追加图片归一化注记 `[Image: original 2136x3200, displayed at 1335x2000 …]`
⇒ 本地文本与引擎回显不再逐字相等 ⇒ 引擎那条被当**新用户消息**吸收 ⇒ **同一条带图消息两条气泡**（v1.2.8 真机实测）。

**修复**：新增 `_matchPendingEcho()` —— 先精确匹配（原行为不变）；不中时**仅当**「引擎文本以本地文本开头，且追加段以 `[Image: …]` 开头」才认作同一条
（不做宽松前缀匹配：那会误吞「先发 hi、紧接着真发 hi there」）。`handleEvent` user 分支改用它。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 31/31 文件全绿（chat_reducer_test 新增 7 条去重断言，含 2 条负例）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.9 / versionCode=198 ✅
真机 A/B            → 同一操作：v1.2.8 **两条气泡** ⇒ v1.2.9 **一条气泡** ✅
```

## 4. 同批：B12 图片附件 + F5 能力判定（FACT）

- **B12 PASS**：`+` 附图（MIUI 文件选择器）→ 芯片 → 发送 → **视觉模型 `deepseek-flash` 回复图内文字**
  （v1.2.8 回 `MCP mcpmock · echo_text`、v1.2.9 回 `0:54 10月10日 周六` —— 均**只存在于附图内**）；
  用户消息里的图片被渲染成缩略图 + `图片 · image/png · 约 357.3 KB（点图放大）`（F5 输入侧渲染在**真实附图路径**下也成立）。
  pi 追加的 `[Image: original 2136x3200, displayed at 1335x2000 …]` 与目录 `inputLimits.images.resize`（max 2000×2000 / 4.5 MB）**吻合**。
- **F5 图像生成/分类器结论（FACT）**：三家凭证共 **35 个模型，`type` 全部是 `chat`**（无 `image` / `classifier`）
  ⇒ pi 的 codemode `models.generateImages()` / `models.classify()` **没有可用模型** ⇒ **受「能力/凭证」阻塞，不是预算**；
  要做得先加图像类凭证 + 目录出现 `image` 类型模型。零成本取证（临时 agent 目录 + 三家假 key + RPC `get_available_models`）。
- **成本（FACT）**：本轮**真实调用 2 次**（视觉转录各 <$0.01），UI 显示 `$0.00`。

## 5. 遗留（如实）

① **UNKNOWN**：v1.2.9 那轮助手回复正文字号/颜色偏小（疑似思考块误判或主题正文样式）**未判定**；
② **A3（compact stall）未做** —— 需 >20k tokens 会话；预估 **3–5 轮 ≈ $0.02–0.1**，且需先启用 Phase-4 诊断面；
③ 其它「引擎追加文本」路径是否也会造成同类回显失配，未逐一排查；
④ 手机侧 A11 仍停在主题 02 / v1.2.6（待用户回位后恢复 21 并续做）。

## 6. 证据

- `_scratch/paid-round-2026-10-10/README.md`（能力矩阵 + B12 两步 + 双/单气泡 A/B + 限制吻合 + 未做项与价格预估）
- 源码：`app/lib/chat_reducer.dart`、`app/test/logic/chat_reducer_test.dart`；ISSUE-088

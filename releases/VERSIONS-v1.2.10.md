# PiPocket 交付版本清单 — v1.2.10 (199)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 03:0x。
> 本批 = **B15 compact 诊断开关（UI 化）** + **过时文案更正**；并**借此把 A3 收尾**（拿到逐帧时间差）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.10 / 199** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.10-arm64-release.apk` |
| 体积 | **72,281,154 B** |
| sha256 | `6157A7A52E6625D4F698FAF0AF41D054EEB53631286A64E863B545E60690249A` |
| 上一版（交付） | v1.2.9 72,280,750 B sha256 `2903E147…8765D7` ⇒ **不同**（+404 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.10/199，数据保留） |

## 2. 变更

1. **B15：把 `diagCompactFrames` 做成 UI 开关**（设置 → 压缩与重试 →「compact 诊断帧（diagCompactFrames）」，注明**重启引擎生效**）。
   此前该键只是 `engine_args.json` 的**自定义键**（`EngineService._diagFrames = extra['diagCompactFrames'] == true`，`engine_service.dart:268`），
   而 `SettingsManager` 只能写 `args`/`namedArgs`/`extensions` ⇒ **普通用户在 App 里开不了诊断面**（release 版私有目录 adb 也不可写）⇒ A3 卡死。
   新增 `SettingsManager.setDiagCompactFrames()` / `diagCompactFrames()`：**写顶层键、关闭时删键**（不污染 `args`）。
2. **过时文案更正**（设置 → 图片）：原「图片/文件附件输入（聊天页相册/拍照）属 ISSUE-010 余项，批次3后排期」
   **早已不成立**（B12 真机已证可用）⇒ 改为如实说明：「聊天页「＋」已可附图/文件；模型侧收图上限 2000×2000 / ≤4.5 MB，pi 自动缩放并追加 `[Image: …]` 注记」。
3. **测试**：新增 `app/test/logic/diag_switch_test.dart`（**13 条**源码契约断言：引擎读键口径 / setter 写顶层键且关删除 / 不碰 args / UI 初值同源 / 回调接线 / 旧文案已移除）⇒ 逻辑测试 **31 → 32 文件**。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 32/32 文件全绿（新增 diag_switch_test）          ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.10 / versionCode=199 ✅
```

## 4. 同批：**A3 收尾**（FACT，诊断面第一次真正用上）

用 **~30.6k tokens** 会话（合成 JSONL 经 F3 `/import` 导入，零成本建上下文）触发**手动压缩**，引擎日志里的 Phase-4 诊断帧：

```
02:49:46 [diag →] type=compact            frame={"type":"compact","id":"r22"}
02:49:46 [diag ←] type=compaction_start   reason=manual      ← 请求→首帧 **12.68 ms**
02:49:53 [diag ←] type=compaction_end     reason=manual（含真实摘要） ← 请求→完成 **7,206 ms ≈ 7.2 s**
```

⇒ **拿到 A3 验收要求的「请求已发出 → 收到响应帧」端到端时间差**：**12.7 ms（首帧）／7.2 s（完成）**；
**本轮未复现 stall**（压缩正常完成并产出摘要）。对比：v1.2.9（无诊断面）那轮 App 侧**完全无痕**，
连 400 行引擎日志都没有一行 compact —— 这解释了 ISSUE-061「3 次 abort 无痕」的历史现象。

**小观察（如实）**：诊断帧的 `←` 行只落了 **compaction_start/end 事件帧**，**未落 RPC response 帧** ⇒
`elapsedMs=` 字段本次未出现（设计里它是「可选」）；时间差需按时间戳自行相减（本次即如此）。是否补落 response 帧，未拍板。

## 5. 花费（FACT）

本批真实调用 **2 次**（A3 轮 1 次 + 本轮 1 次，均为 ~30.6k 输入 token 的手动压缩）；
按项目同场景自测（30k compact = `$0.0287→$0.0307`）估算 **合计 ≈$0.004**，**远低于 $0.1 上限**。

## 6. 遗留（如实）

① 诊断帧缺 `elapsedMs`（未落 RPC response 帧，见 §4）；
② A3 只测了**单次成功压缩**：跨供应商对照、客户端中止（abort）样本**仍未做**；
③ 手机侧 A11 仍停在主题 02 / v1.2.6（待用户回位后恢复 21 并续做）；
④ 本轮"首次导入大会话后页面停在「正在导入」不刷新"的 UNKNOWN 仍未根因定位。

## 7. 证据

- `_scratch/a3-diag-2026-10-10/`（本轮：诊断开关开启/还原、压缩触发、**引擎日志诊断帧截图**）+ `_scratch/a3-stall-2026-10-10/`（上一轮：合成夹具与计时）
- 源码：`app/lib/settings_manager.dart`、`app/lib/settings_page.dart`、`app/test/logic/diag_switch_test.dart`；ISSUE-061（A3 收尾段）

# PiPocket 交付版本清单 — v1.2.16 (205)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **ISSUE-093 修复（方案 A：文本模型附图时提示 + 一键切视觉模型）** + **批次 B 真实失败态/中止取证**（用户批准）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §8（+ `shots/pb1_*.png`、`shots/pb2_*.png`、`shots/pb5_*.png`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.16 / 205**（`app/pubspec.yaml` 与 `app/lib/app_version.dart` 三处同步） |
| 产物 | `pipocket-v1.2.16-arm64-release.apk` |
| 体积 | **72,294,158 B** |
| sha256 | `E177810CA13B3539B421ED0BE1B6DF5DBC83EA9AF557202307A0242958CDB613` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.16**（覆盖安装，数据保留） |

**产物复核（AGENTS §5.2）**：与 v1.2.15 哈希不同 ✓；`releases/` 副本**双次读取一致** ✓；`zipfile.testzip()` = None ✓；
与**构建镜像产物**一致 ✓（装机后设备 `pm path` 哈希同批复核见交付时记录）。

## 2. ISSUE-093 修复（用户拍板方案 A）

**问题（FACT，批次 A 真机实测）**：模型不支持图像输入时（如 `deepseek-v4-pro`，目录 `input:["text"]`），
App 仍允许附图与发送，图片**未进模型可见输入**，模型只能回「I can't read the image…」；而气泡文案还写「已作为视觉输入」。

| 文件 | 改动 |
|---|---|
| `app/lib/attach.dart` | 新增纯函数 `modelSupportsImages`（读 `input` 含 `image`；缺字段/格式不符 ⇒ **保守判不支持**）、`findModel`、`visionModels`（同 provider 优先）；`composePrompt(..., {bool imagesSupported = true})` —— **不支持时文案改为**「（附件：图片 X——当前模型不支持图像输入，模型可能读不到这张图）」 |
| `app/lib/chat_page.dart` | `_pickAndAttach` 中**图片**附件在体积/类型闸口之后、加入待发送列表之前调 `_guardImageCapability`；弹 `piSheet` 三选一：**「切换到 <provider/id>（支持图像）」/「仍然添加（模型可能读不到）」/「取消」**；切换走 `set_model` 并回读 `get_state` 更新模型键；发送时把 `imagesSupported: _currentModelSupportsImage()` 传给 `composePrompt` |
| `app/test/logic/attach_test.dart` | +21 断言（能力判定 5 / findModel 5 / visionModels 3 / 文案 4 等） |
| `app/test/logic/vision_fallback_test.dart` | 新增 20 条接线契约（闸口在校验之后、图片才问、三选项、set_model、文案一致、目录未知不打扰） |

**真机验证（FACT，v1.2.16）**：
① 模型 `deepseek · deepseek-v4-pro` + 附图 ⇒ **弹窗出现**（标题「当前模型不支持图像输入」+ 正文含「模型看不到图」+ 三个选项）`shots/pb1_01_dialog.png`；
② 点「取消」⇒ **不添加附件**（芯片为空）；
③ 再附图 → 点「切换到 deepseek/deepseek-flash（支持图像）」⇒ **模型键变为 `deepseek · deepseek-flash` 且附件芯片 `pa3pic.png · 5KB` 保留**；
④ 随即发送 ⇒ 回复**只存在于图内**的串 **`PA3VISIONOK`**（1 次真实视觉调用，≈$0.001）。

## 3. 批次 B：真实失败态与中止（FACT，花费 ≈$0.003）

| 场景 | 真机表现 | 判定 |
|---|---|---|
| **402 余额不足**（`moonshotai-cn · kimi-k3`，真实 provider） | 错误卡 `⚠ **402 · 余额不足**` + 「对应供应商账户余额不足，请充值或更换供应商。」+ 「前往供应商设置 →」；会话 `$0.00`（未计费） | ✅ 归因正确且**可执行**（B2/B3 家族正样本） |
| **真中止**（长输出流式中点「停止」，`ui/chat.dart:981` 的停止键） | 错误卡标题 `⚠ **已中止**` ✓，但正文是**兜底 `请求失败。`**；明细 `原始错误：Request was aborted` | ⚠️ **B4 判据「正文不落兜底」未达成**（abort 已识别，正文无可执行说明）⇒ 已登记（见 §5） |
| **引擎被停**（顺带样本） | 聊天页出现 `引擎未运行 · 点击前往引擎页启动`；已流出的正文保留显示 | ✅ 可执行提示；**未做**：中断标记（正文无「已中断」标记） |
| **HTTP 空闲超时**（`httpIdleTimeoutMs`） | ✅ **已补跑（同日，零计费，见 [README §14](../../_scratch/paid-batch-a-2026-10-10/README.md)）**：`httpProxy` 指向黑洞 `127.0.0.1:9` + 超时 30 秒 ⇒ 错误卡 `⚠ 网络连接失败或超时` + `检查网络、代理（httpProxy）与空闲超时（httpIdleTimeoutMs）。` + `查看网络设置 →`；会话 `$0.00` | ✅（**更正原记载**） |

## 4. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 35/35 全部通过（+vision_fallback_test；attach_test +21 断言）  ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB)  EXIT=0  ✅
产物              → 双次读取一致 + testzip + 构建镜像一致                 ✅
装机              → 平板 1.2.16 覆盖安装（数据保留）                     ✅
花费（批次 B）    → ≈$0.003（402 未计费；两次长输出：一次完成 ≈$0.002、一次中止 ≈$0.001）
```

## 5. 未验证（如实，不计 PASS）

1. **B4 正文兜底**：`已中止` 的**正文**仍是 `请求失败。` —— 建议改为「已按你的要求中止；本次回复不完整」之类（一行文案 + 测试）；**未改**（需拍板）。
2. ~~**HTTP 空闲超时**真实样本未跑（批次 B 第三项）。~~ ⇒ **已补跑（同日，零计费）**：`httpProxy` 黑洞 `127.0.0.1:9` + 30 秒超时 ⇒ 错误卡归因正确；详见 [README §14](../../_scratch/paid-batch-a-2026-10-10/README.md)。
3. **中断标记**：中止后已流出的正文**无「已中断」标记**（只由错误卡表达）——未判定是否要加。
4. ISSUE-093 的「目录未知 ⇒ 不打扰」策略：`get_available_models` 失败时按「支持图像」处理（保守不打扰），
   代价是**离线/无凭证时不会提示**；未构造该场景。

# PiPocket 交付版本清单 — v1.2.17 (206)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **B4 修复（中止类错误不再落兜底）+ 批次 C 端到端取证（codemode / tool_search）**（用户拍板「都做」）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §9（+ `shots/pb6_*.png`、`shots/pc2_*.png`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.17 / 206**（`app/pubspec.yaml` 与 `app/lib/app_version.dart` 三处同步） |
| 产物 | `pipocket-v1.2.17-arm64-release.apk` |
| 体积 | **72,294,074 B** |
| sha256 | `919C07A03549BDECFF047D91A2FC39A87C8E256C6C9299A4F5E8CE7B1A802C7B` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.17**（覆盖安装，数据保留） |

**产物复核（AGENTS §5.2）**：与 v1.2.16 哈希不同 ✓；`releases/` 副本**双次读取一致** ✓；`zipfile.testzip()` = None ✓；与**构建镜像**一致 ✓。

## 2. B4 修复：中止类错误不再落兜底（用户拍板「现在就修」）

**问题（FACT，v1.2.16 真机样本）**：长输出流式中点「停止」后，错误卡标题是 `⚠ 已中止` ✓，
但**正文是兜底 `请求失败。`**（明细 `原始错误：Request was aborted`）——中止是用户主动动作，正文却没有可执行说明。

**根因**：`chat_reducer.friendlyError()` 的分支表里**没有 abort/取消类** ⇒ 落到最后的 `else`（`chat_reducer.dart:188-189` 的 `请求失败。`）。

**修复（一处分支 + 测试）**：在网络分支之后、兜底之前加：
```dart
} else if (lower.contains('aborted') || lower.contains('cancelled') ||
    lower.contains('canceled') || lower.contains('terminated') ||
    r.contains('已中止') || r.contains('已取消')) {
  action = '已按你的要求中止，本次回复不完整 → 可直接重发，或继续提问从当前上下文接着走。';
}
```
`friendly_error_test` **+16 断言**（7 个中止关键词 + 原始错误保留 + 5 条顺序回归 + 兜底回归）⇒ 逻辑测试 **35/35**。

**真机验证（FACT，v1.2.17）**：同样流程再中止一次 ⇒ 错误卡 = **`⚠ 已中止`** / 正文
**`已按你的要求中止，本次回复不完整 → 可直接重发，或继续提问从当前上下文接着走。`** / 明细 `原始错误：Request was aborted`；
**不再出现 `请求失败。`**（`shots/pb6_02_aborted.png`）。

## 3. 批次 C：codemode / tool_search 端到端（FACT，花费 <$0.01）

方法：设置 → 内置工具，按**行主序**开启 `codemode`（第 5 行左）与 `tool_search`（第 5 行右）
⇒ 开关快照 `[T,T,T,T,T,F,F,F,F,F]` → `[T,T,T,T,T,F,F,F,T,T]`（grep/find/ls 仍关 ✓）→ **重启引擎**。

| 项 | 结果 | 证据 |
|---|---|---|
| **codemode**（模型发起 → 脚本内调 bash） | 工具卡 `codemode` + **`执行成功 · 0.0s ✓`** + **入参条** `{ "code": "return await tools.bash({ command: \"echo CODEOK\", timeout: null });" }` + 输出 **`CODEOK`**；统计条 `1 轮 · 2 步 · 5.2k tok` | `shots/pc2_01_codemode.png` |
| **tool_search** | 工具卡 `tool_search` + **`执行成功 · 0.0s ✓`** + 真实回执 `No matching tools found. The bash tool is already loaded …, so tool_search has nothing new to return…` ⇒ 工具真的执行且回执诚实 | `shots/pc2_02_toolsearch.png` |

**还原（FACT）**：两开关回 `F`、引擎重启；探针会话与 `$` 记录见证据包。

## 4. 闸门

```
dart analyze      → No issues found!                        ✅
逻辑测试          → 35/35 全部通过（friendly_error +16 断言）  ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB)  EXIT=0  ✅
产物              → 双读一致 + testzip + 构建镜像一致          ✅
装机              → 平板 1.2.17 覆盖安装（数据保留）           ✅
```

## 5. 未验证（如实，不计 PASS）

1. ~~**`httpIdleTimeoutMs` 真实超时样本仍未跑**：本轮两次尝试都因**设置项定位**失败而中止（第二次还误触桌面图标打开了第三方 App，已 force-stop 并恢复）；~~ ⇒ **已补跑（同日，零计费，见 [README §14](../../_scratch/paid-batch-a-2026-10-10/README.md)）**：改用**黑洞代理**手法（`httpProxy=http://127.0.0.1:9` + 超时 30 秒）一次成功；
   下一次改用「列出卡内全部可点值芯片 + 按文本匹配」的方式定位，预计 ≈$0.002。
2. **steer / followUp 真机抽样**（批次 C 顺带项）未做。
3. 中止后**已流出正文无「已中断」标记**（仅错误卡表达）——未判定是否要加。

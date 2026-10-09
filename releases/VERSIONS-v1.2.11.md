# PiPocket 交付版本清单 — v1.2.11 (200)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 03:3x。
> 本批 = **ISSUE-089 诊断包脱敏漏口修复**（安全向）；同批把 **A3 的另一半**做完（跨供应商对照 + 客户端中止样本）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.11 / 200** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.11-arm64-release.apk` |
| 体积 | **72,281,410 B** |
| sha256 | `D39FDF5DABF5DE1212708375E69C6FE7AE3181FA826104E06A0BE744E01F25F2` |
| 上一版（交付） | v1.2.10 72,281,154 B sha256 `6157A7A5…249A` ⇒ **不同**（+256 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.11/200，数据保留） |

## 2. 变更（ISSUE-089：脱敏漏口）

**缺陷（真机实测发现）**：引擎日志/诊断帧的脱敏只认三类 —— `sk-` 前缀 token、`Bearer <token>`、
JSON 凭据字段（`key|apiKey|api_key|token|password`）。但 **provider 的错误文本会原样回显账号/密钥标识**：

- Moonshot/Kimi 429：`... org-038d9cf6df854204a9fef58f9e9bd55f <ak-fcqugx8chnc111cfmhd1> is suspended ...`
- opencode-go 429：`... "metadata":{"workspace":"wrk_01M2MQTFGAC70S4F1DNB016XFA", ...}`

⇒ 这些标识既进**引擎日志**、也进**导出的诊断包**（AGENTS §5.4「宁可误伤不可漏」要求脱敏）。

**修复**（`app/lib/engine_log.dart`）：
1. token 前缀族扩为 `sk|ak|pk|rk|api|key|tok|token` + `-`/`_`，保留「前缀+4 位」便于辨认（`ak-fcqu***`）；
2. 新增**平台标识符**规则：`org|wrk|acct|account|team|project|workspace|tenant|user|uid` + `-`/`_` + ≥8 位 ⇒ 只留前缀（`org-***`／`wrk-***`）；
3. 新增 `<id>` 形态 ⇒ `<***>`；
4. 顺序：JSON 字段 → token 前缀 → 平台标识 → `<id>` → Bearer（保证 `<sk-…>` 先被打码）。

**测试**：`compact_diag_frame_test.dart` 增补 **11 条**断言（ak-/org-/wrk_ 三类**真实样本**必须被打码且只留前缀、
`<裸 id>` 归一 `<***>`、**3 条负例**保证正常文本不被误伤：`compaction_start` / `user-agent` / `key-value pairs ok`）。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 32/32 文件全绿（compact_diag_frame_test +11 断言）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.11 / versionCode=200 ✅
真机验证（脱敏）    → 导出诊断包 36,574 字节：三处真实标识 **0 泄露**，且出现 `ak-fcqu***` / `org-***` / `wrk-***` ✅
```

## 4. 同批：**A3 另一半**（跨供应商对照 + 客户端中止样本；FACT）

同一份 **~30.6k tokens** 合成会话（经 F3 `/import` 导入，零成本），分别用不同供应商触发**手动压缩**，
从 Phase-4 诊断帧取「请求已发出 → 收到响应帧」时间差：

| 供应商 / 模型 | 结果 | `elapsedMs` |
|---|---|---|
| `deepseek` · deepseek-v4-pro | **成功**（含真实摘要） | **7,206 ms** |
| `moonshotai-cn` · kimi-k3 | 失败 **429 账户余额不足（账号被暂停）** | **807 ms** |
| `opencode-go` · qwen3.8-max | 失败 **429 Go 月度用量上限（GoUsageLimitError）** | **1,039 ms** |
| `deepseek` · deepseek-v4-pro（**中止样本**） | **`aborted:true` / `willRetry:false` / `error:"Compaction cancelled"`** | **7,078 ms** |

⇒ **客户端中止终于有痕**（历史现象是「3 次 abort 在 logcat/诊断包均无痕」）：本期日志明确留下
`[diag →] compact` → `compaction_start` → `compaction_end(aborted:true)` → `response(success:false, error=Compaction cancelled)`，
随后 `引擎退出：已停止 code=143`（= 我在 2 秒后手动停引擎所致的客户端中止）。

**两条更正（对上一轮自己的结论）**：
① 「诊断帧未落 RPC response 帧 ⇒ 无 `elapsedMs`」**错** —— response 帧确实落盘且**带 `elapsedMs`**
（本轮 807 / 1,039 / 7,078 ms 均可见）；上一轮只是没滚到那一行。
② 「qwen3.8-max 那次未发出请求」**错** —— 它发了（id=r30，1,039 ms 失败）；当时读到的是**滞后的日志视图**。

**顺带得到的用户侧事实（FACT）**：`moonshotai-cn` 账户**余额不足已被暂停**、`opencode-go` **月度用量已达上限**
（这两条与 App 无关，但会影响你选模型）。

## 5. 花费（FACT）

本轮真实调用：成功的 deepseek 压缩 1 次（~30.6k 输入 ≈ $0.002）+ 一次中止（同量级，可能部分计费）+ 两次被拒的 429（**未计费**）
⇒ 合计 **≈$0.005 以内**，未超 $0.1 上限。

## 6. 遗留（如实）

① 跨供应商样本只覆盖 3 家（其余 20+ 模型未测）；`aborted` 样本只有「停引擎」这一种触发方式
（App 侧压缩期间**没有停止按钮** ⇒ 历史那种「用户点停止」路径在本版**不可达**，需另立小项）；
② 诊断帧里 `<ak-…>` 形态保留为 `<ak-fcqu***>`（密钥已打码，但前缀仍在）——可接受，未再收紧；
③ 手机侧 A11 仍停在主题 02 / v1.2.6（待用户回位）。

## 7. 证据

- `_scratch/a3-cross-2026-10-10/`（跨供应商与中止样本的引擎日志截图、诊断包脱敏前后对照、还原脚本）
- `_scratch/a3-diag-2026-10-10/`（B15 开关与首轮诊断帧）
- 源码：`app/lib/engine_log.dart`、`app/test/logic/compact_diag_frame_test.dart`；ISSUE-089、ISSUE-061（A3 收尾段二）

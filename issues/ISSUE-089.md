# ISSUE-089 诊断包脱敏漏口：provider 回显的 `ak-` / `org-` / `wrk_` 标识未被打码

> **状态**：✅ **已修复 + 真机验证（2026-10-10，v1.2.11 / 200）**。
> **发现方式**：A3 跨供应商对照时，Kimi 429 与 opencode-go 429 的**原始错误文本**出现在引擎日志与诊断帧里。

## 1. 缺陷（FACT）

`app/lib/engine_log.dart` 的 `redactLine()` 只覆盖三类：
`sk-` 前缀长 token、`Bearer <token>`、JSON 凭据字段（`key|apiKey|api_key|token|password`）。

真机实测的**绕过样本**（provider 错误文本原样回显）：
- `... Your account org-038d9cf6df854204a9fef58f9e9bd55f <ak-fcqugx8chnc111cfmhd1> is suspended ...`（Moonshot 429）
- `... "metadata":{"workspace":"wrk_01M2MQTFGAC70S4F1DNB016XFA","limitName":"monthly"} ...`（opencode-go 429）

⇒ 这些标识**既落引擎日志、也进导出的诊断包**（而诊断包是「可外发」的交付物）⇒ 违反 AGENTS §5.4「宁可误伤不可漏」。

## 2. 修复（FACT）

`redactLine()` 扩为五条规则（顺序：JSON 字段 → token 前缀 → 平台标识 → `<id>` → Bearer）：
1. token 前缀族 `sk|ak|pk|rk|api|key|tok|token` + `-`/`_` ⇒ 保留「前缀+4 位」（`ak-fcqu***`）；
2. 平台标识符 `org|wrk|acct|account|team|project|workspace|tenant|user|uid` + `-`/`_` + ≥8 位 ⇒ 只留前缀（`org-***`／`wrk-***`）；
3. `<[A-Za-z0-9_-]{8,}>` ⇒ `<***>`。

## 3. 验证（FACT）

| 层 | 判据 | 结果 |
|---|---|---|
| 单测 | 三类**真实样本**被打码且只留前缀；`<裸 id>` ⇒ `<***>`；**3 条负例**（`compaction_start`／`user-agent`／`key-value pairs ok`）不被误伤 | ✅ `compact_diag_frame_test.dart` +11 断言，32/32 全绿 |
| 真机 | **导出诊断包**（`/sdcard/Android/data/com.pipocket.pipoc/files/diagnostics/…`，36,574 字节）：`ak-fcqugx8chnc111cfmhd1`／`org-038d9cf6df854204a9fef58f9e9bd55f`／`wrk_01M2MQTFGAC70S4F1DNB016XFA` **全部为 False**；`ak-fcqu***`／`org-***`／`wrk-***` **均为 True** | ✅ |

## 4. 未验证 / 残余（如实）

- **UNKNOWN**：其它供应商的标识形态（如 AWS `AKIA…`、Google `AIza…`、Stripe `sk_live_…`）未逐一取真机样本；
  按现有前缀族，`AKIA…`（无分隔符）与 `AIza…` **不会**被命中 —— 需要时再补规则（本轮不扩，避免过度误伤）。
- 诊断帧里 `<ak-…>` 保留为 `<ak-fcqu***>`（密钥已打码、前缀仍在）：**可接受**，未再收紧。
- 本轮**未**做「诊断包内容审计脚本」（逐条扫描导出包是否含疑似密钥形态）；若要做，可另立小项。

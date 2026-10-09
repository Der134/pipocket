# PiPocket 交付版本清单 — v1.2.7 (196)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 00:4x。
> 本批 = **A5（会话类 RPC 补成功位校验，ISSUE-075 同族）** + **A1 真机收尾验证**（空会话首条实跑，随本版一并取证）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.7 / 196** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.7-arm64-release.apk` |
| 体积 | **72,280,498 B** |
| sha256 | `6CE5DA196691C0A603C603B2BA49D42DD668E4F90D36A04A4798E4F768B839AE` |
| 上一版（交付） | v1.2.6 72,280,350 B sha256 `0641E481…486B6` ⇒ **不同**（+148 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.7/196，数据保留）；**手机 PMA110 实装 v1.2.6**（本轮 A11 做到一半，用户取走手机 ⇒ 未升到本版、亦未回退） |
| 代码基线 | HEAD **`309a4a8`**（`fix(session): A5 会话类 RPC 补成功位校验…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（A5）

`EngineService.rpc()` 对任何 response 帧都正常返回 ⇒ 不看 `success` 的方法把失败当成功。
本版让 **`exportHtml` / `forkPoints` / `forkFrom` / `cloneSession` / `renameCurrent`** 都走
`_ensureRpcOk`（`export_html` / `get_fork_messages` / `fork` / `clone` / `set_session_name`），且**先校验后副作用**。

修掉的具体假成功：

| 方法 | 原坏行为 | 现在 |
|---|---|---|
| `exportHtml` | 失败仍弹「已导出：<路径>」而文件不存在 | 抛 `RpcException` ⇒ 调用点 `_toast('导出失败：…')` |
| `cloneSession` | 失败仍弹「已克隆为新会话」且刷新会话文件 | 抛错 ⇒ `_toast('克隆失败：…')` |
| `forkFrom` | 失败仍弹「已分叉到新会话」 | 抛错 ⇒ `_toast('分叉失败：…')` |
| `renameCurrent` | 空名 pi 回 `success:false` ⇒ 弹「已重命名」而名字没变 | 抛错 ⇒ `_toast('失败: …')` |
| `forkPoints` | 失败返回空表 ⇒ UI 说「没有可分叉的用户消息」 | 抛错 ⇒ `_toast('读取分叉点失败: …')` |

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 30/30 文件全绿（rpc_result_guard_test 新增 19 条契约断言）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.7 / versionCode=196 ✅
真机失败路径        → 停引擎后「克隆」/「导出 HTML」均给出可见 snackbar（原为假成功）✅
引擎状态            → 验证后已恢复运行（引擎页复检「停止引擎」）✅
```

## 4. A1 真机收尾（同批取证，FACT）

- **FACT**：设置页「默认供应商 / 模型」= 「（未设置 · 由引擎按可用凭证自动选择）」（出厂不设默认模型已生效）；
- **FACT**：新建空会话（0 条 / 上下文 0%）首条消息 `reply with exactly A1CHECKOK` ⇒ 回复 **`A1CHECKOK`**，**无 410、无错误卡**；
- **FACT**：随包资产 `dist/core/model-resolver.js:40` = `"opencode-go": "kimi-k3"`（旧 0.87.1 为曾被 410 的 `kimi-k2.6`）⇒ 根因已随 ISSUE-079 换代消除；
- **成本**：**1 次真实调用**，会话列表显示 `<$0.01`；
- **UNKNOWN**：`kimi-k3` 在该网关的实际可用性（本机未配该供应商凭证，命中 `deepseek-v4-pro`）。

## 5. 遗留（如实）

① A5 的「**引擎运行中 pi 回 `success:false`**」真机样本未构造（本机验的是「引擎未运行」路径）⇒ 该分支由源码契约断言覆盖；
② `fork`/`clone`/`new_session` 回执里的 `cancelled: true` 仍**不区分**（`success:true`+`cancelled:true` 视为成功）⇒ 已记 TODO 残余；
③ A1 候选处置 ②（App 侧 410 友好归因 + 一键切）仍未拍板；
④ **手机侧状态**：A11 做到「主题 02」即被中断 ⇒ 手机 pipoc 实装 **v1.2.6**、主题停在 **02**（03–07 那批是否已应用 = **UNKNOWN**），
   待用户方便时回退主题到 21 并继续 22 套复核。

## 6. 证据

- A5：`_scratch/a5-verify-2026-10-10/README.md`（缺陷表 + 改动 + 两条真机失败路径截图 + 局限）
- A1：`_scratch/a1-verify-2026-10-10/README.md`（三步验证 + 根因回源 + 成本 + 残余）
- 源码：`app/lib/session_manager.dart`、`app/test/logic/rpc_result_guard_test.dart`

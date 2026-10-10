# ISSUE-096 — npm 入口缺失时留下指向不存在文件的陈旧 `npmCommand`

> 立项：2026-10-10（B14 降级路径真机取证时发现，试验包 `run-as` 读私有目录）。
> 状态：✅ **已修复 + 真机验证（v1.2.23 / 212）**。
> 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §16（`pb7.txt` / `pb8.txt`）。

## 1【做什么】

**现象（FACT）**：删掉 `<support>/npm` 后 ——
- `files/npm/bin/npm-cli.js` **不存在**；
- 但 `files/pihome/settings.json` 里 `npmCommand` **仍指向它**：`[…/libnode.so, …/files/npm/bin/npm-cli.js]`；
- 「删目录 + 重启 App」前后 `settings.json` **sha256 逐字节相同**（`049ab90f…`）⇒ 启动流程**没有清理**它。

**根因（FACT）**：`_injectNpmCommand()` 在入口不存在时 **直接 `return`**（`engine_service.dart`，O8 原始实现），
只做「不注入」，没有做「清掉自己写过的那条」 ⇒ 留下**悬空路径**。
后果：pi 的 `npm:` 会 spawn 一个不存在的路径，而 B14 的降级不变量承诺的是退回 **`spawn npm ENOENT`**（可预期）。

## 2【怎么改的】

入口不存在分支改为：**只清「本 App 自己写过的」那条**（末项以 `npm-cli.js` 结尾）并落盘，然后 return；
用户自定义的 `npmCommand`（末项不是 `npm-cli.js`）保持不动 —— 与既有「尊重用户自定义」口径一致。

测试：`test/logic/npm_degrade_test.dart`（12 条：入口缺失分支 5 条 + 入口存在分支 3 条 + ISSUE-097 三条 + 定位 1 条）。

## 3【验收标准】

- [x] 入口缺失 + 陈旧键存在 ⇒ 启动后键被移除（真机：`npmCommand` 由路径变 **None**）。
- [x] 引擎仍能启动（真机：pid 8829）。
- [x] 用户自定义 `npmCommand` 不被清/不被覆盖（契约断言）。
- [x] 闸门：analyze 0 + 逻辑测试 40/40 + 单包构建 + 三处哈希一致 + 装机 1.2.23。

## 4【被什么阻塞】

无（已闭环）。相关：**ISSUE-097**（npm 目录丢失不自愈，v1.2.24 修）。

# ISSUE-097 — `<support>/npm` 目录丢失后不会自愈（引擎照跑、npm 能力静默消失、UI 无提示）

> 立项：2026-10-10（B14/ISSUE-096 取证时连带发现，官方包重启后 `npmCommand` 仍为「默认」）。
> 状态：✅ **已修复 + 真机验证（v1.2.24 / 213）**。
> 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §16（`shell_rows*.txt`）。

## 1【做什么】

**现象（FACT）**：设备上 `<support>/npm` 被删除后，装回**官方包**并重启 App，
`设置 → Shell` 的 `npm 命令（npmCommand）` 仍显示 **`默认`** ⇒ npm 目录**没有被重建**。

**根因（FACT，代码）**：
- `extractNpm()`（解压 npm.tgz → `<support>/npm`）只被 `EngineSetup.extractPi()` 调用；
- 而 `extractPi()` **只由用户点「安装引擎资产」**（`ui/engine_page.dart:270`）或资产版本过期时触发；
- `EngineService.start()` 只调 `_injectNpmCommand()`（入口不存在 ⇒ 不注入，见 ISSUE-096）。

⇒ 已 marker 命中的机子上，被清掉/丢掉的 `<support>/npm` **永远不会回来**：
引擎照常启动，`npm:` 装包能力静默消失，UI 也没有任何提示（`assetsStatus().installed` 只看 `pi-apk` 的 marker + cli，不看 npm）。

## 2【怎么改的】

`EngineService.start()` 在 `_injectNpmCommand()` **之前**补一次**幂等**调用：

```dart
// ISSUE-097：入口存在时 extractNpm() 只做一次 existsSync，缺失才解压
try { await EngineSetup.extractNpm(); } catch (_) {}
await _injectNpmCommand(nativeDir);
```

`extractNpm()` 自带短路（`if (entry.existsSync() && !force) return;`）⇒ 健康机器零额外成本。

## 3【验收标准】

- [x] npm 目录缺失时，引擎启动**自动重建**（真机：`npmCommand` 从「默认」变为 `…/npm/bin/npm-cli.js` 路径）。
- [x] 健康机器不重复解压（契约断言：短路条件仍在）。
- [x] 与 ISSUE-096 组合后语义自洽：缺失 ⇒ 先补目录 ⇒ 再注入；补不回 ⇒ 清掉陈旧键（不悬空）。
- [x] 闸门：analyze 0 + 逻辑测试 40/40 + 单包构建 + **三处哈希一致**（含设备拉回 `base.apk`）+ 装机 1.2.24。

## 4【被什么阻塞】

无（已闭环）。残余（UNKNOWN）：启动路径同步解压 3.4 MB tgz 对**冷启动耗时**的影响未实测（仅在缺失时发生）。

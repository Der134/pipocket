# PiPocket 交付版本清单 — v1.2.24 (213)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **ISSUE-097 修复**：`npm` 目录丢失**不会自愈**（引擎启动前补一次幂等 `extractNpm()`）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §16（+ `shell_rows*.txt`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.24 / 213** |
| 产物 | `pipocket-v1.2.24-arm64-release.apk` |
| 体积 | **72,327,050 B** |
| sha256 | `AF5A6C4FC8A2E776C9CF69BEC5FF6E7086F5CE7DC61EEA384E3DB580E2A9DC2A` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.24**（覆盖安装，数据保留） |

产物复核：与 v1.2.23 哈希不同 ✓；`releases/` **双读一致** ✓；`zipfile.testzip()` = None ✓；
与构建镜像**一致**，且与设备 `pm path` 拉回的 `base.apk` **三处同哈希** ✓。

## 2. ISSUE-097：npm 目录丢失不自愈（B14 取证时连带发现）

**取证（FACT）**：删掉 `<support>/npm` 后，**即使装回官方包并重启 App**，`设置 → Shell` 的
`npm 命令（npmCommand）` 仍显示 **`默认`**（键不存在）—— 说明 npm 目录**没有被重建**。

**根因（FACT，代码）**：`extractNpm()` 只在 `EngineSetup.extractPi()` 内被调用，而 `extractPi()`
**只由用户点「安装引擎资产」**（`ui/engine_page.dart:270`，或资产版本过期时）触发；
`EngineService.start()` 只调 `_injectNpmCommand()`。⇒ 已 marker 命中的机子上，被清掉/丢掉的 `<support>/npm`
**永远不会回来**：引擎照常启动、`npm:` 装包能力静默消失、UI 无任何提示。

**修复**（`engine_service.dart:start()`，`_injectNpmCommand` **之前**）：

```dart
// ISSUE-097：幂等 —— 入口存在时 extractNpm() 只做一次 existsSync，缺失才解压
try { await EngineSetup.extractNpm(); } catch (_) {}
await _injectNpmCommand(nativeDir);
```

`extractNpm()` 自带短路（`if (entry.existsSync() && !force) return;`）⇒ 健康机器零成本，缺失机器自愈。

**真机验证（FACT）**：设备上 `<support>/npm` **处于缺失状态**、`npmCommand` 为 `默认`；装上 v1.2.24 后重开 App ⇒
`npm 命令（npmCommand）` = **`/data/app/~~ckXN1eKs…/lib/arm64/libnode.so /data/user/0/com.pipocket.pip…/npm/bin/npm-cli.js`**
⇒ **npm 目录被自动解压回来 + 注入成功** ✓（一次安装同时验证了自愈与 npm 能力恢复）。

## 3. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 40/40 全部通过（npm_degrade_test 12 条，含 ISSUE-097 三条）  ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (69.0MB)  EXIT=0  ✅
产物 / 装机       → 双读 + zip + 镜像一致 + 设备拉回同哈希；平板 1.2.24    ✅
```

## 4. 未验证（如实）

1. 自愈路径在**真实「漏打 npm.tgz 的包」**上的表现未复现（本轮用的是「官方包 + 目录被人为删除」）；两者都走同一 `extractNpm()` 分支。
2. `extractNpm()` 在启动路径是**同步等待**（3.4 MB tgz 解压）；本轮未测其对**冷启动耗时**的影响（只在缺失时发生，健康机器仅一次 `existsSync`）。

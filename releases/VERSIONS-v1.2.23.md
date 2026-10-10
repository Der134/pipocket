# PiPocket 交付版本清单 — v1.2.23 (212)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **ISSUE-096 修复**（npm 入口缺失时不再留下指向不存在文件的陈旧 `npmCommand`）+ **B14 降级路径真机取证**
> + **B5/B6 设备级取证**（`engine_active` marker 时机 / 被系统杀进程自愈 / 冷启动自动拉起）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §16（+ `pb5_*`–`pb9_*`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.23 / 212** |
| 产物 | `pipocket-v1.2.23-arm64-release.apk` |
| 体积 | **72,327,038 B** |
| sha256 | `DA3C71D9183AC8662EC1FB234D8AD5FE0D47D853FFBA153EA5C155950750609E` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.23**（覆盖安装，数据保留）→ 随后升 v1.2.24 |

产物复核：与 v1.2.22 哈希不同 ✓；`releases/` **双读一致** ✓；`zipfile.testzip()` = None ✓；与构建镜像一致 ✓。

## 2. ISSUE-096：npm 入口缺失时的陈旧 `npmCommand`（真机发现）

**取证（FACT，B14 降级路径）**：在试验包上 `run-as rm -rf files/npm` ⇒
`files/npm/bin/npm-cli.js` 不存在，但 `settings.json` 里 **`npmCommand` 仍指向它**（`…/files/npm/bin/npm-cli.js`），
且「删目录 + 重启 App」前后 `settings.json` **sha256 逐字节相同**（`049ab90f…`）⇒ **没有清理**。
后果：pi 的 `npm:` 会 spawn 一个**不存在的路径**，而不是文档承诺的 `spawn npm ENOENT`（B14 的「降级不变量」）。

**修复**（`engine_service.dart:_injectNpmCommand`）：入口不存在时**不再直接 return**，而是
**只清「本 App 自己写过的那条」**（末项以 `npm-cli.js` 结尾）—— 用户自定义的 `npmCommand` 不动。

**真机验证（FACT）**：装上有修复的包后重开 App ⇒ `npmCommand` 由「陈旧路径」变为 **None**、`npm-cli.js` 仍缺失、
**引擎照常启动**（pid 8829）⇒ B14 两项验收（引擎可启动 / 无 `npmCommand`）同时达成。

## 3. B5 / B6：设备级取证（`engine_active` marker + 被杀自愈 + 冷启动自动拉起）

**使能件（本轮方法学，见 LESSONS L50）**：造一个 **debug 但用 release 密钥签名** 的试验包
（仅在**镜像**里改 `android/app/build.gradle.kts` 的 `buildTypes.debug.signingConfig = release`）⇒
可 `adb install -r` **覆盖官方包保数据** + 可 `run-as` 读私有目录。试验包不入 `releases/`。

| 项 | 真机结果（FACT） |
|---|---|
| **B5-① marker 写入时机** | 引擎启动后 `files/engine_active` 存在，内容 = ISO 时间戳（`2026-10-10T14:52:38.848338`） |
| **B5-② 用户显式停止** | 点「停止引擎」⇒ marker **被删除**（`ls` 报 No such file）；引擎卡变 `引擎已停止` |
| **B5-③ 再启动** | marker **重新写入**且时间戳更新（`14:53:02.600684`） |
| **B5-④ 冷启动自动拉起** | 杀引擎进程（pid 6186）→ `am force-stop` → 重开（**未点「启动引擎」**）⇒ 引擎 **pid 7102 自动出现**、marker 仍在、引擎卡 `引擎运行中` ⇒ `autoResumeIfNeeded()` 生效 |
| **B6 被系统杀自愈** | `run-as kill -9 5680` ⇒ +2s 进程消失、**+8s 新 pid 6186**（退避 1s/2s/4s）、引擎卡 **`已自愈 1 次`**（基线 0 → 1）、marker 保留 ⇒ 恢复判据成立 |

数据保全复核：`install -r` 后 `files/pihome/sessions/` 仍 **5 个文件**（用户会话未丢）✓。

## 4. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 40/40 全部通过（+npm_degrade_test 12 条）          ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (69.0MB)  EXIT=0  ✅
产物 / 装机       → 双读 + zip + 镜像一致；平板 1.2.23 覆盖安装         ✅
```

## 5. 残余（如实）

1. B14 的原始形态是「**漏打 npm.tgz 的新装机**」；本轮为避免清空用户数据（会话 + 凭证），
   改用「已装机上删 `<support>/npm` + 空 npm.tgz 试验包」构造等价降级态 ⇒ 两项验收判据一致，但**未做全新安装复现**。
2. 试验包为 debug 版（体积 143.9 MB、含调试符号），**不入 `releases/`**；验证后已装回官方包。

# ISSUE-078 O8 / 内置 npm 接入：`npm:` 来源从 `spawn npm ENOENT` 到真机可用

> **状态**：✅ **已实现 + 真机端到端 PASS（2026-09-29 phase-86，v1.1.10/122 平板 Xiaomi Pad 7S Pro）**。
> **拍板**：用户（2026-09-29）决定 **O8 投入**（把 npm 真接上）。
> **前置**：`docs/acceptance.md` §6 O8（原「未验证」条目）、`docs/acceptance.md` §5（`npm:` 当时已死）、
> ISSUE-064 C1（对话框曾把 `npm:` 摘掉）、ISSUE-047/048（`git:` 系列判死）。
> **资产口径**：`assetVersion` **5 → 6**；随 v1.1.10/122 交付。

---

## 1. 背景（本 issue 要还的那笔账）

- **原状**：2026-09-23 真机实测 `pi install npm:lodash` → **`spawn npm ENOENT`**（退出码 1）
  （`docs/acceptance.md:51`）。`docs/acceptance.md:106` / `:124` 同结论：`execve("node")` 与 `npm`/`npx` 均不可用。
- **机制**：pi 的 `getNpmCommand()` 默认返回**裸 `npm`**；引擎沙盒的 `PATH` 里**没有任何 App 目录**；
  设备上唯一确定可 `exec` 的是 `nativeLibraryDir` 里的 `libnode.so`
  ⇒ 必须显式把 `npmCommand` 写成 argv 数组（原分析见 `docs/acceptance.md:192`）。
- **代价原先只是估计**：那条 O8 行原写「npm 的 JS 包约 5MB 入资产 + bump `assetVersion`，**必须先真机实测**（ISSUE-048 的教训）」——
  本 issue 就是把「必须真机实测」这一条做完。
- **旁证（`node` 已在，npm 缺）**：O2 已把 `BASH_ENV` + `PIPOCKET_NODE_BIN` 注入引擎 env，
  bash 里 `node -v` = `v26.4.0`；但 `npm`/`npx` 仍不可用（`docs/acceptance.md:124`）。

## 2. 接口契约（本次落地的事实）

| 项 | 实测值 |
|---|---|
| 资产文件 | `app/assets/engine/npm.tgz` —— **3,389,735 B**，sha256 `D596315B33430B6DE56243F4F19AC3C8DD4C285C508B465A16A49ACAA303BC1E` |
| 来源 | `D:\Programs\nodejs\node_modules\npm`（**npm 11.19.0**，整棵目录，含其自带的 `node_modules`）；**全程离线，未触网** |
| 解压实测（本次独立复核） | **1,948 文件 / 13,208,036 B**；tgz **顶层唯一目录 `npm/`**；入口 `npm/bin/npm-cli.js` 存在 |
| 清单版本 | `app/assets/engine/engine_manifest.json` = `{"assetVersion": 6, "piVersion": "0.87.1"}`（`assetVersion` **5 → 6**，`piVersion` 不变） |
| pubspec | `app/pubspec.yaml:63` 已是目录通配 `- assets/engine/` ⇒ **未改**（新增资产无需逐文件登记） |
| 兼容性 | npm 11.19.0 `engines.node = ^20.17.0 \|\| >=22.9.0`；设备内嵌 `jniLibs/arm64-v8a/libnode.so` = **v26.4.0** ⇒ **满足** |
| 注入契约 | `settings.json` 的 `npmCommand = [<nativeLibraryDir>/libnode.so, <support>/npm/bin/npm-cli.js]` |

## 3. 代码位置

| 位置 | 内容 |
|---|---|
| `app/lib/engine_setup.dart:51` | `_npmTgzAsset = 'assets/engine/npm.tgz'` |
| `app/lib/engine_setup.dart:77-78` | `npmCli()` —— 内置 npm 入口（`_injectNpmCommand` 与解压流程**共用同一路径口径**） |
| `app/lib/engine_setup.dart:208-227` | `extractNpm()`：目标 `<support>/npm/`；**幂等判据 = `bin/npm-cli.js` 是否存在**；与 `extractPi` 同款 `rel.skip(1)` 剥顶层目录 |
| `app/lib/engine_setup.dart:164` | marker 命中（pi 已在）分支也调 `extractNpm()` ⇒ 老装机补 npm |
| `app/lib/engine_setup.dart:216`（`extractNpm`） | npm 解压；**方法体内整体 `try/catch` 静默** ⇒ 所有调用点自动继承降级（降级策略与修正由来见 §5） |
| `app/lib/engine_setup.dart:164` / `:190` | marker 命中分支与全量解压分支都只写 `await extractNpm();`，**无需**在调用点再包 |
| `app/lib/engine_service.dart:491-517` | `_injectNpmCommand()`：**只在入口文件存在时才写** `npmCommand`；用户已自定义（`cur.last` 不以 `npm-cli.js` 结尾）则**尊重不覆盖** |
| `app/lib/engine_service.dart:263` | 调用时机 = 与 `_injectShellPath` **同一时机**（引擎启动前） |
| `app/lib/engine_setup.dart:210-215` | 注释口径：npm **不参与 pi 的 marker 语义** —— marker 仍只记 pi 的 `assetVersion`，「npm 装没装」只由入口文件是否存在回答 |

## 4. 真机端到端证据（平板 `02888C1205441540`，v1.1.10/122）

**① 注入真的发生**（诊断包 `settings.json` 逐字）：

```
"npmCommand": ["/data/app/~~…/lib/arm64/libnode.so", "/data/user/0/com.pipocket.pipoc/files/npm/bin/npm-cli.js"]
```

- 该注入**只在入口文件存在时**才发生（`engine_service.dart:503`）⇒ 这一行**同时证明**：
  真机上 `extractNpm` 成功、且 `<support>/npm/bin/npm-cli.js` 已落盘。

**② 安装**：`pi install npm:is-number` → `packages` 计数 **0 项 → 1 项**；`pi list` 原文（退出码 **0**）：

```
> pi list
User packages:
npm:is-number
/data/user/0/com.pipocket.pipoc/files/pihome/npm/node_modules/is-number
```

**③ 卸载**：`pi remove npm:is-number` → `packages` 回 **0 项**（退出码 0，耗时 1s），原文：

```
Removing npm:is-number...
removed 1 package, and audited 4 packages in 495ms
found 0 vulnerabilities
Removed npm:is-number
```

- 「`audited 4 packages`」= npm 的 **audit 子流程真的跑起来了** ⇒ 不是只把文件解压出来的空壳，**npm 完整可用**。

**④ 反例（登记，避免误用）**：`pi remove is-number`（**裸包名**）→ `[stderr] No matching package found for is-number`
（退出码 1）⇒ **移除必须用完整标识 `npm:<pkg>`**。这与 ISSUE-066 记的「pi 路径键语义」同源，不是新缺陷。
UI 侧对应文案已同步（`app/lib/settings_page.dart:464-466`）。

## 5. 降级策略（Lead 集成修正）

- **原则**：`extractNpm` 失败**不得连累 pi 安装**。npm 只是**可选的扩展来源**，而引擎资产是 App 的**硬前置** ——
  若让异常抛出去，一个漏打 `npm.tgz` 的包会让「安装引擎资产」**整体失败、App 完全不可用**（风险不对称）。
- **已落地（2026-09-29 phase-86，修正版）**：降级不变量做在 **`extractNpm` 方法内部**
  （`app/lib/engine_setup.dart` 的 `extractNpm`：方法体整体 `try/catch` 静默）⇒ **所有调用点自动继承**，
  不依赖调用方逐个包 `try/catch`。
- **降级后果（可控且可解释）**：入口文件不存在 ⇒ `_injectNpmCommand` **不注入** ⇒ `npm:` 装包退回
  **`spawn npm ENOENT`**（即 O8 之前的行为），**不会**把 pi 指向一个不存在的路径
  （`engine_service.dart:498-500` 的注释同义）。
- **npm.tgz 是否真的进包**由**构建侧核对**（本轮已核对：§2 的 size/sha256 与 `assetVersion 6`）。
- **修正由来（如实登记）**：首版把 `try/catch` 包在**调用点**上，而 `extractPi` 有**两处**调用 `extractNpm` ——
  marker 命中分支（`engine_setup.dart:164`）当时**漏包** ⇒ 在「pi 已装（marker 命中）+ 本次包漏打 `npm.tgz`」
  这一组合下，`rootBundle.load` 的异常会冒泡到「安装引擎资产」调用方，拿不到本节的静默降级。
  **已改为把降级做进 `extractNpm` 方法内部**（结构性修复：新增调用点自动受保护），该组合不再存在问题。
- **⚠️ HEAD ↔ 产物差异（如实登记）**：上述修正发生在 **v1.1.10/122 构建之后** ⇒ **交付的 v1.1.10 APK 内仍是
  「调用点只包全量分支」的旧写法**；因该路径在包内 `npm.tgz` 确实存在时**不可达**（§2 已核对进包），
  对 v1.1.10 的实际行为**无影响**；修正随**下一版构建**交付。

## 6. 文案口径（随本项改动）

| 位置 | 改动 |
|---|---|
| `app/lib/settings_page.dart:404-417` | 装包对话框恢复 `npm:` 写法（`hintText: 'npm:包名 或 ./local/path'`，helper 说明 npm 走内置 npm、`git:/https:/ssh:` 仍不可用） |
| `app/lib/settings_page.dart:464-466` | 移除对话框提示改为「**完整标识（如 npm:is-number）**」+ 说明只填裸包名 pi 会报 `No matching package found` |
| `app/lib/settings_page.dart:901-903` | 权限警告**删掉「App 不提供任何在线安装」** —— `npm:` 现在**会从 npm 源拉取远端代码**，警告改为「两条来源都请先确认可信」 |
| `app/lib/settings_page.dart:976-980` | packages 行 sub 改为「**npm 来源可用（App 内置 npm，需先装好引擎资产，O8）**· git 来源仍不可用（引擎沙盒无 git，ISSUE-047/048）」 |

## 7. 体积代价（如实）

| 项 | 数值 |
|---|---|
| APK（pipoc，arm64） | **70,357,349 B（v1.1.8）→ 73,747,214 B（v1.1.10）**，**+3,389,865 B**（≈ `npm.tgz` 3,389,735 B + 代码） |
| 设备落盘 | **+13.21 MB**（解压后 13,208,036 B） |
| 可选瘦身（**未实施**） | 删 npm 包内 `docs/` + `man/` 可省 **548,388 B**（**-16.2%**） |

## 8. 未验证 / 边界（如实）

- `[未验证]` **npm 落盘后的可写性 / 权限细节**：JS 无需 exec 位，按理不会出现 ISSUE-048 那类
  SELinux 拒 exec 私有目录文件的问题，但**本轮未单独验证**（只验证了 `pi install/remove/list` 端到端可用）。
- `[未验证]` §5 修正后的降级路径本身**仍无法在真机构造**（需要「漏打 `npm.tgz` 的包」这一条件）；
  现有结论为代码级（`extractNpm` 方法体内整体 `try/catch`，见 §5）。
- `[未验证]` **`git:` / `https:` / `ssh:` 来源仍不可用**（引擎沙盒无 git，ISSUE-047/048 结论不变）——
  本轮**没有**触碰这条路径。
- `[未验证]` npm **自带的 `node_modules`**（整棵目录入包）在真机上是否有未被走到的冗余；
  瘦身只做了**静态字节估算**（`docs/`+`man/` = 548,388 B），**未在真机上验证瘦身后仍可用**。
- `[未验证]` 手机档（OPPO PMA110）**未复测**本项；§4 的证据全部来自平板。

## 9. 关联

- `docs/acceptance.md` §6 **O8**、§5（`npm:` 当时已死）、`:106`/`:124`（`npm`/`npx` 不可用）、`:192`（原 O8 分析）
- ISSUE-064 C1（装包对话框曾把 `npm:` 摘掉）、ISSUE-066（`pi remove` 裸包名语义）、
  ISSUE-047 / ISSUE-048（`git:` 系列判死，本轮不变）、ISSUE-073（同批交付：D-C 已修）
- 交付：`releases/pipoc-v1.1.10-arm64-release.apk`（73,747,214 B，sha256 `5925E93E…A4ECBA`）、
  `releases/pipog-v1.1.10-arm64-release.apk`（73,735,398 B，sha256 `E9A21F36…289EC8`）；
  两包同签名 `450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`；
  `aapt2`：versionCode **122** / versionName **1.1.10** / compileSdk 36 / targetSdk 36 / `com.pipocket.pipoc|pipog`。
  （v1.1.9/121 是同一 phase 内的中间产物，只装过测试机、**从未交付**，已删除并升版为 1.1.10/122，
  避免 phase-84 消除过的「同号不同内容」反模式。）
- 校验脚本（既存）：`tools/check-engine-npm-tgz.dart`（只读校验 tgz 可被 Dart 解开）、
  `app/test/logic/npm_asset_contract_test.dart`（9 条资产契约断言，属 24/24 逻辑测试之一）。
- **口径提醒**：`docs/acceptance.md` §6 的 **O8 行**已由该文件 owner 于同日（2026-09-29 phase-86）更新为
  「✅ **已实现并真机 PASS（2026-09-29 phase-86，v1.1.10/122）**，见 `ISSUE-078`」，并保留了原「未验证」推导原文；
  本轮**未由本文作者改动该文件**（不在写盘范围）—— 核对位置：`docs/acceptance.md:211`。
  同文件 §6 的 **O12（ISSUE-061 stall）行**不属于本 issue 范围。

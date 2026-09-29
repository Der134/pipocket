# PiPocket 交付版本清单 — v1.1.10 (122)

> 本文件是**唯一入库的交付记录**：`releases/*.apk` 按仓库约定被 `.gitignore` 排除，
> 二进制不入库（每个 70MB 级），因此哈希与校验口径以此文件为准。
> 生成时间：2026-09-29（phase-86）。哈希由 Lead 在落盘后对 `releases/` 交付副本复算。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.10 / 122** |
| 来源 | `app/pubspec.yaml:19`（`version: 1.1.10+122`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.10'` / `kAppVersionCode=122`） |
| 包名 | `com.pipocket.pipoc`（PiPoC）、`com.pipocket.pipog`（PiPoG） |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| ABI | 归档声明 `arm64-v8a`（插件 AAR 另带 `armeabi-v7a`/`x86_64` 的少量 `.so`） |

## 2. 产物与哈希

| 文件（工作区路径） | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.10-arm64-release.apk` | 73,747,214 | `5925E93E36094017BFDB89505F6D497F0C9057129781BFFF70EAFFB457A4ECBA` |
| `releases/pipog-v1.1.10-arm64-release.apk` | 73,735,398 | `E9A21F363DB66E70FEF264013F8904FED308DAA8AEF9C65D6FAA4BF011289EC8` |

**签名**（两 flavor 同一证书，`apksigner verify --print-certs`）：

```
Signer #1 certificate SHA-256 digest: 450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556
```

与 v1.1.1 / v1.1.4 / v1.1.5 / v1.1.6 / v1.1.7 / v1.1.8 一致 ⇒ 同签名覆盖安装保留数据。

**体积变化**：v1.1.8 = 70,357,349 B → v1.1.10 = 73,747,214 B（**+3,389,865 B**）。
增量几乎全部是 **O8 新增的内置 npm 资产**（`app/assets/engine/npm.tgz` = 3,389,735 B），其余为代码。
> v1.1.9 / 121 是**同一 phase 内的中间产物**：只在测试机上装过、**从未交付**，已从 `releases/` 移除并
> 升版为 1.1.10/122 —— 目的是避免 phase-84 专门消除过的「同号不同内容」反模式。

## 3. 构建口径（可复现）

- 私有副本（不在仓库内）：`F:\workspace\tb86-build`，`robocopy` 同步 `pipocket\app`（**含 `.dart_tool` 与 `pubspec.lock`**）。
- 环境：`JAVA_HOME=C:\Program Files\Java\jdk-22`（**必须钉住**）、`GRADLE_USER_HOME=F:\workspace\.gradle-home-tb`、
  `GRADLE_OPTS=-Dorg.gradle.workers.max=1 -Dorg.gradle.vfs.watch=false`、清 `HTTP(S)_PROXY`/`ALL_PROXY`、`--no-pub`。
- 命令：`flutter build apk --release --flavor pipoc|pipog --target-platform=android-arm64 --no-pub`。
- 耗时：**113.5s**（pipoc 13.6s + pipog 51.5s，Gradle 缓存热；本轮首次冷构建另有一次 5m25s 的失败尝试，见 §6）。
- **源码冻结校验**：构建前后对 9 个关键文件比对 SHA-256 ⇒ **drift = 0**
  （`pubspec.yaml` / `pubspec.lock` / `app_version.dart` / `main.dart` / `ui/nav.dart` / `engine_service.dart` /
  `engine_setup.dart` / `session_manager.dart` / `assets/engine/engine_manifest.json`）。
- **`npm.tgz` 确实进包**：APK 内 `assets/flutter_assets/assets/engine/npm.tgz` = 3,389,735 B（与入库文件同尺寸）。
  > 依据：`app/pubspec.yaml:63` 是目录通配 `- assets/engine/`，与 `pi.tgz` 同机制 ⇒ **pubspec 零改动**。

## 4. 验证状态

| 项 | 结论 |
|---|---|
| 版本闸门 | `aapt2 dump badging`：`com.pipocket.pipoc`/`pipog` 均 **versionCode=122 / versionName=1.1.10**，compileSdk 36 / targetSdk 36 |
| 签名 | `apksigner`：`450abf95…10b556`（两包一致） |
| 宿主机闸门 | `dart analyze app` → **No issues found!**（exit 0）；`tools/run-logic-tests.ps1` → **24/24 全部通过**（基线 19 → 24） |
| 平板真机（Xiaomi Pad 7S Pro `02888C1205441540`，Android 16 / HyperOS） | ✅ 装机 `install -r --user 0` **Success**；**122 / 1.1.10**；`firstInstallTime` 2026-09-26 12:41:19 **未变**（未 uninstall / 未 `pm clear`）；凭证 **3 家**（opencode-go / deepseek / moonshotai-cn）保留；rail `v1.1.10`；四栏并置；`logcat -d` **321,296 行**、`overflowed`/`RenderFlex`/`FlutterError` **0 命中**；三处自检回执同为 `上次自检 1.7s ✓`（ISSUE-072 不回归） |
| 手机真机（OPPO PMA110 `3B1647011PA00000`，ColorOS） | ⚠️ 本版**未装机**：装机的是同 phase 中间产物 **1.1.9/121**（1.1.8/120 → 1.1.9/121，`firstInstallTime` 2026-09-26 14:27:43 **未变**，签名前后一致）。**ISSUE-069 几何验收即在该 v1.1.9/121 上完成** —— `app/lib/ui/nav.dart` 在 1.1.9 → 1.1.10 之间**未改动**（本版只补了 `sessions_page`/`settings_page`/`engine_page` 的文案与成功提示），故该结论对本版同样成立。手机在验收后从 adb 掉线，**v1.1.10 手机侧装机与回归未做** |
| ISSUE-069（横屏 IME 遮 rail） | ✅ **真机 PASS**：键盘态四项 ∩ IME 全 **0px**，且与实现者预测**逐像素一致**；点击穿透 PASS；无键盘横屏与竖屏回归 PASS |
| ISSUE-075（会话切换静默 no-op） | ✅ **真机 PASS**：同会话 → `已是当前会话`；真实切换 → `已切换到：<标题>`（**归因已更正**，见 §5） |
| ISSUE-073 D-C（运行态资产过期条） | ✅ 文案修复真机可见 + 资产升级链路真机走通；⚠️ **`reconcile()` 回前台重算在 release 上无法构造**（无 `run-as` 改不了 marker）⇒ 仅代码级 + 契约测试 |
| ISSUE-061（compact stall 诊断面） | ✅ **诊断面真机 PASS**（私有副本强制开帧的**诊断版 APK**，非本交付版）：落 `[diag →] type=compact` 与 `[diag ←] compaction_start / compaction_end / type=response elapsedMs=10`；⚠️ **stall / 跨供应商对照仍「不可判定」**（>20k tokens 大会话复现未做） |
| O8（内置 npm） | ✅ **真机端到端 PASS**：`npmCommand` 注入（诊断包 settings.json 逐字）→ `pi install npm:is-number` **0→1 项** → `pi list` 有记录 → `pi remove npm:is-number` **removed 1 package, audited 4 packages in 495ms**（退出码 0）→ 回 **0 项**。原 `spawn npm ENOENT` 已消除 |
| 未覆盖 | **完整的 APK ↔ HEAD mtime 全量对账**仍未做（`docs/acceptance.md` §6 O1）；本轮只做了「源码冻结 drift=0 + 产物 sha256 与落地文件逐字节一致」。另：**手机侧未装本版**（只有同 phase 的 1.1.9/121），故手机侧回归只覆盖到 1.1.9 |
| ⚠️ **HEAD ↔ 产物差异**（1 处，如实登记） | `app/lib/engine_setup.dart` 的 **`extractNpm` 降级修正**（把 `try/catch` 从「调用点」移入「方法体内」，使 marker 命中分支也受保护）发生在**本版构建之后** ⇒ **v1.1.10 的 APK 内仍是「调用点只包全量分支」的旧写法**。该路径仅在「包内漏打 `npm.tgz`」时可达，而本版 APK 已核对**确含** `npm.tgz`（§3）⇒ **对 v1.1.10 的实际行为无影响**；修正随**下一版构建**交付（详见 `issues/ISSUE-078.md` §5） |

## 5. 本版真机结论摘要

- **ISSUE-069（手机横屏 792dp，观测版本 v1.1.9/121）**：IME 顶边 577px；修复后 rail 四项 bounds = 引擎 `[232,164][312,260]`、
  会话 `[232,268][312,365]`、聊天 `[232,373][312,469]`、设置 `[232,477][312,573]`，**∩IME 全 0px**；
  修复前基线为 会话/聊天/设置各被覆盖 176px = 44dp（合计 132dp = 导航栈 68.0%，本轮独立复现）；
  键盘态点「设置」`(272,525)` 真的切页（点击穿透 PASS）；无键盘横屏四项与基线**逐字相同**；
  竖屏走底部 `PiBottomNav`（`x=0..1440, y=2876..3104`，无 rail）。
  **代价（如实）**：IME 态点击目标约 24dp×20dp，低于 Material 48dp 建议值。
- **ISSUE-075（平板）**：原 issue 的判据（点击前后 dump 字节数不变）**测不到**「列表当前行高亮」这一纯颜色变化
  ⇒ 原「确认缺陷」的归因**不成立**；真实缺口是「成功后无文字反馈、也不跳页」。本版补了成功 toast。
- **O8（平板）**：诊断包 settings.json 逐字
  `"npmCommand": ["/data/app/~~…/lib/arm64/libnode.so", "/data/user/0/com.pipocket.pipoc/files/npm/bin/npm-cli.js"]`；
  该注入**只在入口文件存在时发生** ⇒ 同时证明 `extractNpm` 真机成功。
  `pi list` 原文：`> pi list / User packages: / npm:is-number / /data/user/0/com.pipocket.pipoc/files/pihome/npm/node_modules/is-number /（退出码 0）`。
  反例登记：`pi remove is-number`（裸包名）→ `No matching package found`（退出码 1）⇒ 移除需完整标识（对话框提示已改）。
- **设备收尾**：平板测试会话已删（仅剩用户 1 条 13 条会话）、引擎已停、`/sdcard` 顶层 `*.xml`/`*.png` 0 残留、竖屏。

## 6. 环境坑（本轮新增，值得进 README/记忆）

1. **Flutter 的 `%APPDATA%\.flutter_settings` 里 `android-sdk` 优先于 `ANDROID_HOME`**（`android_sdk.dart:86-90`）。
   本机该值指向**已不存在**的 `C:\Users\12648\AppData\Local\Android\Sdk`（SDK 已被移到 `D:\Android\Sdk`）⇒
   `flutter config --android-sdk D:\Android\Sdk` 才修好；`app/android/local.properties`（gitignored）同步改。
2. **私有副本的 keystore 路径**：`key.properties` 的 `storeFile=../../releases/pipocket-release.keystore` 相对 `android/` 解析
   ⇒ 副本放在 `F:\workspace\` 下会指向 `F:\workspace\releases\`，需把 keystore 放到那里（不改任何构建配置）。
3. 本机 SDK 只有 `platforms/android-37.0`，而项目 `compileSdk = flutter.compileSdkVersion = 36` —— 构建**照常通过**。
4. **PowerShell 函数参数不能叫 `$Args`**（PS 自动变量冲突 → splat 静默失效 → adb 完全不执行且**不报错**）。
5. `uiautomator` 抽取 rail 项必须加「最左带」约束（如 `x2 <= 0.2×屏宽`），否则在桌面/非前台时会误匹配同名节点
   （实测桌面图标「设置」被当成 rail 项）；配套必须有 `mCurrentFocus` 焦点检查。
6. `input keyevent 4` 会被 Shell 的 `PopScope` 变成「退到后台」（不是收键盘）；收键盘后要重新拉回前台再取证。
7. **确认类对话框必须先点确认按钮才算发出请求**：本轮在 compact 上踩过 —— 只打开了
   「立即压缩上下文」对话框就以为已发起，导致「诊断帧一行都没有」被一度误判为诊断不落盘。
   判据：`_toast('压缩中…')` 出现才代表流程真的启动。
8. 手机旋转：`settings put system user_rotation 1` 在 OPPO 上**无效**，要用 `wm user-rotation lock 1`；
   而 `wm user-rotation free` 会把它退回竖屏（竖屏走底部 Tab，rail 不存在 ⇒ 探针「最左带」自然落空）。

## 7. 与上一版的关系

- `releases/` 中 v1.0.x ~ v1.1.8 全部保留（含清单 `VERSIONS-v1.1.7.md` / `VERSIONS-v1.1.8.md`）。
- v1.1.10 相对 v1.1.8 的功能改动：
  1. **ISSUE-069**：`PiRail` 消费 `viewInsets.bottom`，键盘挤压时切「紧凑轨道」（四项均分可见高度），横屏键盘遮 rail 修复；
  2. **ISSUE-075**：会话切换/新建校验 RPC 成功位（失败不再静默）+ 同会话点击提示 + **成功切换提示**；
  3. **ISSUE-073 D-C**：回前台对账重算资产过期状态（`refreshAssetsStaleness()`），提示条文案改为「设备已装 X、内嵌 Y」；
  4. **ISSUE-061**：诊断帧落盘能力（`diagCompactFrames`，**默认关**，成对落出/入帧 + `elapsedMs`）；
  5. **O8**：内置 npm（资产 `npm.tgz` = npm 11.19.0，`assetVersion` 5 → 6）+ `npmCommand` 注入 + 相关文案如实化；
  6. 版本号 bump（121 → 122）与 `settings_page` / `engine_page` 若干文案如实化。
- **升级须知**：`assetVersion` 已 5 → 6 ⇒ 覆盖安装本版后**首启会提示「引擎资产已过期」**，
  需在引擎页点「重装引擎资产」后才能启动引擎（既有防线的预期行为，本轮真机已走通）。

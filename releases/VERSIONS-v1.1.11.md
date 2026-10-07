# PiPocket 交付版本清单 — v1.1.11 (123)

> 本文件是**唯一入库的交付记录**：`releases/*.apk` 按仓库约定被 `.gitignore` 排除，二进制不入库，
> 因此哈希与校验口径以此文件为准。
> 生成时间：2026-10-08。哈希由 Lead 在落盘后对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.11 / 123** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.11+123`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.11'` / `kAppVersionCode=123`） |
| 包名 | `com.pipocket.pipoc`（PiPoC）、`com.pipocket.pipog`（PiPoG） |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| ABI | 归档声明 `arm64-v8a` |

## 2. 产物与哈希

| 文件（工作区路径） | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.11-arm64-release.apk` | 75,261,202 | `358DE7CE45F7C9D98EF4227C9FFC4BC2BC114B048CFAC4409BA1304B4B3433EE` |
| `releases/pipog-v1.1.11-arm64-release.apk` | 75,249,322 | `AF429147E8EDF90836A6F3C5500E699CD75AA84D1EA27E464A90D2CED899CDAB` |

**签名**（两 flavor 同一证书，`apksigner verify --print-certs`）：

```
Signer #1 certificate SHA-256 digest: 450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556
```

与 v1.1.0~v1.1.10 一致 ⇒ **同签名覆盖安装保留数据**。

**体积变化**：v1.1.10 = 73,747,214 B → v1.1.11 = 75,261,202 B（**+1,513,988 B**）。
增量主体 = **11 族 OFL 字体资产**（`app/assets/fonts/` 新增源文件 ≈ 2.8 MiB，APK 内压缩后净增 ≈1.4 MiB）
+ 22 套主题代码（`theme_specs/tokens/theme_picker/theme_effects`）。

## 3. 本版内容（UI-Design-Gemini 22 套主题实装）

- **22 套主题运行时可切换**：规格 `app/lib/ui/theme_specs.dart`（纯 Dart）→ `PiTokens` 投影；
  选择器 `ui/theme_picker.dart`；特效 `ui/theme_effects.dart`；官方 21 PiPoC / 22 PiPoG 保留浅/深双亮度，
  其余 20 套按设计固有亮度固定；旧 `theme.style` 自动迁移（warm→21 / cool→22）。
- **页面结构（主索引 §2）**：聊天页两行标头（模型/思考 chips + 指标并入第 2 行）、**移除输入框上方统计条**；
  引擎栏工作区卡与按钮之间加「主题签名板」（真实数据，不伪造遥测）。
- **字体资产**：11 族 OFL（Plus Jakarta Sans / Inter / Space Grotesk / Orbitron / Syne / Outfit / Manrope /
  Cinzel / Newsreader / Righteous / VT323 / IBM Plex Mono），中文走 Noto fallback；
  许可文本 `assets/fonts/OFL-*.txt`，来源 google/fonts（归档于 `_scratch/fonts-2026-10-08/`）。
- 决策：根 `DECISIONS.md` D18；来源：`UI-Design-Gemini/`。

## 4. 构建口径（可复现）

- 私有副本：`F:\workspace\pipocket-rel-build\app`（`robocopy /MIR`，排除 `build/.dart_tool/.gradle*/key.properties/local.properties`）。
- 环境：`JAVA_HOME=C:\Program Files\Java\jdk-22`、`GRADLE_USER_HOME=F:\workspace\.gradle-home-b`。
- 命令：`flutter build apk --release --flavor pipoc|pipog --target-platform=android-arm64`（前台执行）。
- 耗时：pipoc 33.8s / pipog 32.1s（Gradle 缓存热）。
- 落盘后对 `releases/` 副本复算 SHA-256 ⇒ 与上表逐字节一致（Lead 实测）。

## 5. 验证状态

| 项 | 结论 |
|---|---|
| 版本闸门 | `aapt2 dump badging`：两包 **versionCode=123 / versionName=1.1.11**；compileSdk 36 / targetSdk 36 |
| 签名 | `apksigner`：`450abf95…10b556`（两包一致） |
| 宿主机闸门 | `dart analyze`（app 目录）→ **No issues found!**；`tools/run-logic-tests.ps1` → **26/26 全部通过**（新增 `theme_specs_test` 26 断言） |
| 平板真机（Xiaomi Pad 7S Pro `02888C1205441540`） | ✅ 两包 `install -r` Success、版本 1.1.11；**A11：22 套主题逐套截图**（`_scratch/theme-verify-2026-10-08/a11_*.png`）+ 逐张复核（3 张签名板拼图 + 1 张 22 宫格总览；主题身份与编号逐一对上）；pipog 官方深色 **22 DARK** 生效 |
| 未覆盖（如实） | **手机侧（OPPO PMA110）按用户要求延后复验**（本轮仅平板）；逐主题「像素级还原」不承诺（按令牌级 + 签名特效验收，残余 TODO A11）；**MCP UI 未含**（阻塞 ISSUE-079，见 TODO A12） |

## 6. 设备收尾

- 平板：pipoc 停留 21 PiPoC（默认）；pipog 停留 22 深色（官方默认）；`/sdcard` 临时截图/dump 已清理。
- 旧版 APK 全部保留（未删任何历史产物）；本版新增 `releases/pipoc|pipog-v1.1.11-*.apk`。

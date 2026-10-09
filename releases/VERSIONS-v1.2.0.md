# PiPocket 交付版本清单 — v1.2.0 (189)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 21:0x。
> 本批 = **PiPoC / PiPoG 合并为单 App**（用户 2026-10-09 拍板）+ **F1 codemode / tool_search 开关**（默认关）。
> ⚠️ **打包方式自本版起变更**：**单包**（不再有 pipoc/pipog 两个 APK），构建不再带 `--flavor`。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.0 / 189** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.0-arm64-release.apk` |
| 体积 | **72,216,786 B** |
| sha256 | `28502D28E125F50F4FEE108EF8A6CCA4C00AF9738F7D8F8BCF78492E8368A238` |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（同包名同签名 ⇒ **数据保留**）；**手机 PMA110 本轮未接入** |

## 2. 变更

### 2.1 合并为单 App（DECISIONS D22）

- 删 Gradle 双 flavor：`applicationId` 固定 `com.pipocket.pipoc`；4 个 manifestPlaceholder 移入 `defaultConfig`。
- 删 flavor 源集 `android/app/src/{pipoc,pipog}`；`app_name` 与 5 档启动图标并入 `src/main/res`
  （**新增 `main/res/values/strings.xml`：`app_name = PiPocket`**；缺该资源会 AAPT 链接失败，实测踩到）。
- Dart：`theme.dart` 去掉 `appFlavor`；`piDefaultThemeIdForFlavor()` → `const piDefaultThemeId = 'pipoc'`（死代码清除）。
- 默认主题固定 **21 PiPoC**；22 套主题**仍运行时可切换**（22 = PiPoG 深色）。
- 旧数据不迁移（用户拍板）；平板上的旧 `com.pipocket.pipog`（v1.1.59）不再交付，卸载与否由用户决定。

### 2.2 F1：codemode / tool_search 开关（ISSUE-081）

- `settings_merge.dart` 纯函数 `toolStatesFrom` / `toggleTool` + 清单常量（8 原生 + 2 内置扩展，**扩展默认关**）。
- `settings_manager.dart` 委托纯函数；`settings_page.dart` 工具组说明 + 左导航徽标 8 → 10。
- 开关写入 `settings.json` 的 `defaultTools`；**重启引擎后生效**（UI 已明示）。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                     ✅
逻辑测试            → 28/28（27 → 28，新增 tool_list_test） ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物哈希            → 与上一版（pipoc v1.1.75 6B2FEAD2…）不同 ✅
装机                → 平板 Success；versionName=1.2.0 / versionCode=189 ✅
应用标签            → aapt2: application-label: 'PiPocket'  ✅
真机验页            → 非白像素比 0.9995（无整页空白）      ✅
数据保留            → 引擎就绪 deepseek-v4-pro（凭证/配置未丢） ✅
F1 UI 链路          → 开关 ON → 强制重启 App 后仍 ON ⇒ 落盘 settings.json ✅（验完恢复默认关）
```

## 4. 本轮确立的口径

- **单包构建**：`flutter build apk --release --target-platform=android-arm64`（**不再带 `--flavor`**）。
- **产物命名**：`pipocket-vX.Y.Z-arm64-release.apk`（历史 `pipoc-*/pipog-*` 仅存于旧版记录）。
- **镜像首次构建**需 `flutter pub get --offline`（本机 pub.dev 不可达）→ 之后用 `--no-pub`。
- 真机点按坐标（平板**竖屏**）：rail「设置」≈ y 813；设置页工具开关行 y = 1401/1531/1661/1791/**1921（codemode）**。

## 5. 遗留（如实）

① 手机侧装机未验（PMA110 未接入）；② 「默认主题固定 21」未做全新安装对照（本机为覆盖升级）；
③ codemode **端到端脚本执行**未跑（需真实模型调用）；④ 平板上的旧 pipog 应用仍在（v1.1.59）。

## 6. 证据

`_scratch/merge-v1.2.0-2026-10-09/README.md`（含 01/05/10/11/12 截图与像素判据）；
`_scratch/codemode-activation-probe-2026-10-09/`（引擎级 A/B：tools 8→9、+2,112 B/请求）；
`_scratch/u9-probe-2026-10-09/`（U9 运行时探针）。

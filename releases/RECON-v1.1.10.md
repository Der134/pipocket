# APK ↔ 源码对账报告 — v1.1.10 / 122（B9 收口）

> 生成：2026-10-10。背景：`acceptance.md` §6 O1 / [TODO.md](../../TODO.md) B9 —— 「v1.1.10 的完整 APK ↔ HEAD
> 逐文件 mtime 反查」此前只做了「源码冻结 drift=0 + 产物 sha256」，未重做。本轮在 **v1.1.10 的独立构建副本仍在盘上**
> （`F:\workspace\tb86-build`）的条件下补做，并给出结论与边界。

## 1. 结论（FACT）

**对账通过：交付的 v1.1.10 APK 与构建副本逐字节一致；构建副本内没有晚于构建时刻的源文件改动；
唯一的已知偏差（F-020）在文件级被复核确认。**

| # | 判据 | 结果 | 证据 |
|---|------|------|------|
| 1 | `releases/` 副本 sha256 = 历史交付记录 | ✅ pipoc `5925E93E36094017BFDB89505F6D497F0C9057129781BFFF70EAFFB457A4ECBA`（73,747,214 B）；pipog `E9A21F363DB66E70FEF264013F8904FED308DAA8AEF9C65D6FAA4BF011289EC8`（73,735,398 B） | `VERSIONS-v1.1.10.md:99` 与本轮独立复算一致 |
| 2 | `releases/` 副本 = 构建副本产物（**逐字节**） | ✅ 两个 flavor 都相同（sha256 逐一相等） | `sha256sum tb86-build/build/app/outputs/flutter-apk/app-{pipoc,pipog}-release.apk` |
| 3 | 产物内资产版本与时代口径一致 | ✅ `assets/flutter_assets/assets/engine/engine_manifest.json` = `{"assetVersion":6,"piVersion":"0.87.1"}`；`npm.tgz` = 3,389,735 B | `zipfile` 直读 APK |
| 4 | 逐文件 mtime 反查 | ✅ 构建副本（180 文件，排除 `build/`/`.dart_tool/`/`.gradle*`）中**没有**任何源文件晚于 pipoc 14:18:21 / pipog 14:19:15 的构建时刻 | `_scratch/b9-recon-2026-10-10/tb86-build-manifest.tsv`（`awk` 过滤 = 0 行） |
| 5 | 已知偏差（F-020）文件级复核 | ✅ 构建副本 `lib/engine_setup.dart` 是**旧写法**（降级 try/catch 在 `extractPi` 调用点，:188-198）；仓库修正 `9539fde` 把降级**移入 `extractNpm` 方法体**（「本方法绝不抛异常」，:208-238）⇒ 交付的 v1.1.10 **不含**该修正 | `diff --strip-trailing-cr -w 9539fde:app/lib/engine_setup.dart tb86-build/lib/engine_setup.dart` |

## 2. 方法（可复现）

```bash
# ① 产物对账
sha256sum F:/workspace/pi-mobile/pipocket/releases/pipoc-v1.1.10-arm64-release.apk \
          F:/workspace/tb86-build/build/app/outputs/flutter-apk/app-pipoc-release.apk   # 两者相等
# ② mtime 反查（清单 + 阈值过滤）
find tb86-build -type f ! -path "./build/*" ! -path "./.dart_tool/*" ! -path "./.gradle*" \
  | xargs stat → manifest.tsv；awk '$3 > "2026-09-29 14:19:15"' → 0 行
# ③ 已知偏差复核
git show 9539fde:app/lib/engine_setup.dart | diff -w - tb86-build/lib/engine_setup.dart
```

## 3. 边界（如实，哪些做不到）

1. **无法把 Dart AOT 机器码逐文件映射回源码**：`libapp.so` 没有源文件粒度信息，因此「APK 内每一个源文件的字节」
   不可直接核对 —— 对账只能落在（a）构建产物逐字节一致、（b）构建副本的源文件集合与时间界、（c）已知偏差交叉验证
   这三个可判据上。**本报告不声称做到了 AOT 反编译级对账**。
2. 构建副本的**源文件时间界**成立的前提是「该副本自 v1.1.10 构建后未被复用/覆盖」：現有旁证 = `pubspec.yaml`
   仍是 `1.1.10+122`、两个 flavor 的产物与 `releases/` 逐字节相同；但**不排除**后续构建复用同一目录后被清理的可能
   （未发现此类痕迹）。
3. `tb86-build` 属**构建副本、不入 git**（[MEMORY.md](../../MEMORY.md) §5/§7），其存在是环境事实而非交付约定；
   本对账因此一次性成立，不构成后续版本的自动对账。

## 4. 处置

- [x] B9 结案：判据 = 上表 1–5；结论 = **对账通过（含已知偏差 F-020）**。
- [x] `releases/HASH-LEDGER.tsv`（B13 同批）：补 `v1.0.0~v1.1.6` 在内全部 **115 个 APK** 的 sha256 台账。
- [ ] 后续版本不再承诺 AOT 级对账；「源码冻结 drift=0 + 产物 sha256 + 构建副本三处对齐」为现行口径。

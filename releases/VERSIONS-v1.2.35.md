# PiPocket 交付版本清单 — v1.2.35 (224)

> 生成：2026-10-10。本批 = **A13 色彩管线复核更正（最终交付）**：v1.2.34 起把 v1.2.31 的「稿也做 P3→sRGB」
> 误读逐处回退为**稿直读值**，并在设备复核后修掉 skeuomorphic 的 VU 表盘/指针与面板渐变。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §30–§31；教训 [LESSONS.md](../../LESSONS.md) **L56**、
> 规则 [AGENTS.md](../../AGENTS.md) §5.3（稿一律直读、只转真机）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.35 / 224** |
| 产物 | `pipocket-v1.2.35-arm64-release.apk` · **72,330,606 B** |
| sha256 | `118D02C96B727F76F507BEDF92E92C1133471D1575308A0C3A7B8FCC0CF9D6FD` |
| 装机 | 平板 `02888C1205441540` ✅（覆盖安装，数据保留，`lastUpdateTime=20:41:39`） |
| 三处同哈希 | 构建镜像 `app-release.apk`（20:39）= `releases/` 副本（20:40，双读 + `zipfile.testzip()` 通过）= 设备 `pm path` 拉回 `base.apk` ✅ |

## 2. 改动（相对 v1.2.33；v1.2.34 为同批中间构建，产物已被本版覆盖、未入 `releases/`）

| 位置 | v1.2.25→v1.2.31 误值（「两侧同转」产物） | 更正为（**稿直读**） | 依据 |
|---|---|---|---|
| `theme_specs.dart` bento accent | `#0054D8` | **`#1E56D0`** | 稿 hero 原像素 + 规格 §二「Card 核心统领块」 |
| `theme_signature.dart` neubrutalism 遥测三格 | `#FCDC30`/`#00E4E8`/`#FC54C8` | **`#FFDE59`/`#5CE1E6`/`#FF66C4`** | 稿原像素逐字节（= v1.1.49 原实现值） |
| `theme_signature.dart` skeuomorphic 面板渐变 | `#63381C→#522C14` | **`#5A3821→#3A2312→#341F10`**（三段） | 稿逐行采样（中段 = 规格「马鞍棕皮革基底」`#3A2312`） |
| `tokens.dart` 04 徽标底 | `#FFDC33` | **`#FFDE59`** | 稿 π logo / 模型键原像素 |
| `tokens.dart` 15 徽标底 | `#5D6C30` | **`#606C38`** | 稿原像素 + 规格「草木鼠尾草绿」 |
| `theme_specs.dart` aurora 主键晕 | `#00F998` | **`#00F5A0`** | 稿贴边原像素（= 该套 accent） |
| `theme_signature.dart` skeuomorphic VU（本版新增修复） | track=`bgRaised`、ink=alt2 | **表盘 `#F7F3E8` + 指针 `Color(t.spec.error)`（`#D01414`）+ 刻度 `#3A2312`**，表盘内小字改深色 | 稿/规格「VU Meter Face」「VU Needle」 |

**未改**：aurora 卡面晕 `#00695F`（增量向量近似，绝对色受 mesh 画布限制）；bento 日志块「稿蓝 / 规格深」**维持规格**
（如需按稿改 `codeBg`，需单独拍板）。

## 3. 闸门与验证

| 项 | 结果 |
|---|---|
| 契约 | `theme_fidelity_test` + `theme_repaint_test` 随值更新 ✅ |
| 闸门 | `dart analyze` **0 issues** / `tools/run-logic-tests.ps1` **45/45 通过** / 单包构建 / 产物双读 + zip + 镜像一致 / 装机 ✅ |
| 设备量化（qv2，P3→sRGB vs 稿直读） | bento hero **Δ2.8**、neubrutalism 三格 **3.7/2.2/3.6**、04 徽标 **3.7**、15 徽标 **4.0**、skeuo 面板 **5.0**、21 pipoc 独立对照 **5.7** ⇒ **全部 ≤10** ✅ |
| 设备剖面（qv3） | skeuomorphic 顶/中/底带 `#57361F`/`#372010`/`#331D0E` 对稿 Δ≈1/5/3（v1.2.31 旧图中带 Δ≈30） ✅ |
| VU 表盘（qv5） | `#F7F3E8` 命中 **26,179 px**、指针 `#D01314` 命中 ✅ |
| 覆盖率重算（qq5，正确管线） | 平板 3 布局 × 22 套：**中位 100%、最低 86%**、三布局均 <90% 的主题 = **无** ⇒ 原「候选收敛（bento/neubrutalism/skeuomorphic）」**作废** |
| App 回归 | v1.2.35 / 引擎运行中 / 5 条用户会话 / 主题回 21 pipoc / `accel=1` ✅ |

## 4. 残余（如实）

1. aurora 卡面晕为**增量向量近似**（绝对色不可达，画布是 mesh 渐变）。
2. bento 日志块：稿画成 hero 蓝、规格定义为深色 ⇒ 实现**维持规格**（机有/稿无的反向差异，已定性、未改码）。
3. v1.2.34 与 v1.2.35 的构建边界按 mtime 重建（同一工作区连续两次构建），源码级差异不可再二分；
   **以 v1.2.35 为唯一交付物**。
4. 手机侧未复装本版（本轮仅平板）。

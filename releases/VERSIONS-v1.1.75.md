# PiPocket 交付版本清单 — v1.1.75 (187)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 13:2x。
> 本批 = **手机线（PMA110）首轮修复**：composer pill 高度向稿靠拢（P-1，部分达成）。

## 1. 版本与产物
| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.75 / 187** |
| pipoc | 72,218,974 B · sha256 `6B2FEAD2E8A8494986C7B678C422B56504EA97A37EE5F5BCB4E606484B14EC37` |
| pipog | 72,207,106 B · sha256 `093D6010BF009A4B4CFFC9E9D73C81FDB442BD8F3F9C4F7EC78585535C62F604` |
| 装机 | **双端均已装 v1.1.75（pipoc）**：平板 `02888C1205441540` + 手机 `3B1647011PA00000`（`Success`） |

## 2. 修复（P-1：手机 composer pill 过高）

**FACT（稿）**：`pipoc_phone_portrait_chat.png` 逐行扫描 ⇒ pill 填充 `#FFFFFF`、边 `#E5E1D6`，**外高 37 dp**（y 716..753）。
**FACT（机，修前）**：`EditText` 高 42 dp + `padding 5×2` ⇒ pill **52 dp**（Δ15）。

| 改动（`chat.dart` composer） | 修前 | 修后 |
|---|---|---|
| `constraints.minHeight`（dense） | 42 | **32** |
| `padding`（dense） | 5 | **2.5** |
| `InputDecoration.contentPadding.vertical`（dense） | 10 | **6** |

**FACT（真机复验）**：手机 `EditText` 仍 42 dp ⇒ **pill 实测 = 47 dp**（`42 + 2×2.5`）⇒ **已达 52→47 的收敛**，
但**未达稿的 37 dp**（`uiautomator` 实测：`InputDecoration.constraints` 封顶无效，42 dp 来自
Material 密集态输入框/圆形按钮的固有尺寸）。

**残余登记（TODO · P-1）**：要再压 10 dp 必须**强制固定高**（`SizedBox`/缩按钮到 27 dp），
代价是**触控目标低于 44 dp 指南**或文字裁切 ⇒ 属「设计保真 vs 可用性」取舍，**需用户拍板**，本轮不擅自做。

## 3. 闸门（全绿）
```
dart analyze → No issues found!            ✅
逻辑测试     → 27/27                        ✅
构建         → pipoc / pipog 均「√ Built …(68.9MB)」✅
产物哈希     → 双 flavor 与 v1.1.74 均不同   ✅
装机         → 平板 + 手机均 v1.1.75（Success）✅
真机验页     → 平板非白比 0.9800（无整页空白）✅；手机 composer 47 dp 实测 ✅
```

## 4. 本轮同时确立的口径（写入证据 ROUND7）
- **chrome 差异**：手机稿**无系统状态栏、无 App 底部导航**，真机两者都有 ⇒ 两边布局**非线性压缩**
  （页头 2 行在机上低 56 dp、composer 在机上高 112 dp）⇒ **禁止整页 1:1 / 单一偏移映射**，
  只做**逐元素各自锚定 + 令牌比对**（同平板 S1 家族）。

## 5. 遗留（如实）
① P-1 残余 10 dp（需拍板）；② P-2「页头第 2 行 +56 dp」待定性（疑 = 状态栏 30 + 设计留白差）；
③ 手机侧 `engine / settings / mcp / landscape` 四视图尚未逐元素比对；④ 入参条（无 MCP 端点）；⑤ pipog 未装机复验。

## 6. 证据
`_scratch/ui-plan-phone-2026-10-09/{README,ROUND4,ROUND5,ROUND6,ROUND7}.md` + `p21_*.png`；台账 §手机线。

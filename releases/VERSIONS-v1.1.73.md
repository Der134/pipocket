# PiPocket 交付版本清单 — v1.1.73 (185)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 04:3x。
> 本批 = **逐套过第二轮 · 15 organic（有机亲自然）**：canvas / pane 取值偏暖（F-34）。

## 1. 版本与产物
| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.73 / 185** |
| pipoc | 72,218,414 B · sha256 `99B22B65351C86070204CC1BC9A4C5F603084EF81011C7158113C00AD8396B9E` |
| pipog | 72,206,538 B · sha256 `AD883F350BF34BFFC3168C1EB9C17994DB9675C298398679239FF2DAB01CFFBE` |
| 装机 | 平板 `02888C1205441540`：pipoc 装 v1.1.73（`1.1.73 / 185`）；pipog 同批入 `releases/`（未装机复验） |
| 验证主题 | **15 有机亲自然**（语义反查命中） |

## 2. 修复（F-34）：15 的 canvas / pane 色系
稿是**冷绿白**，spec 是**暖奶油**（两处独立采样都显示色相相反）：

| 元素 | 稿 | 改前 v1.1.72 | 改后 v1.1.73 |
|---|---|---|---|
| rail 底（4pane 1:1） | `#F0F5EF` | `#F2EEE4`（Δ11） | **`#F0F5EF`（Δ0）** |
| 会话栏 pane | `#F0F5EF` | `#F2EEE4` | **`#F0F5EF`（Δ0）** |
| 页头底 / canvas | `#F4F7F2` | `#FBF7F0`（Δ7） | **`#F5F7F2`（Δ1）** |

处置：`theme_specs.dart` 的 15 段 `canvas: 0xFFFAF7F0 → 0xFFF4F7F2`、`pane: 0xFFF2EEE4 → 0xFFF0F5EF`
（只改这两枚令牌）。判据：稿 engine canvas 两个空点均 `#F4F7F2`；稿 4pane rail/pane/会话卡 均 `#F0F5EF`。

## 3. 复验通过 / 排除的误读
- **FACT**：遥测格底色 **稿 `#E4E9C7` vs 机 `#E9EDC8`（Δ5）✓** —— 竖列扫描定位后确认**匹配**；
  先前「三格三色/Δ20」是**取样框落错 y** 造成的假缺陷（LESSONS L28）。
- **FACT**：`p3cmp` 报的「模型键 Δ108/184」「日志块 Δ227」「工作区框 Δ202」均为**未归一化/落点跑偏** ⇒ 假缺陷。
- **FACT**：危险色（F-19）/ 页头指标贴右（F-21）/ 自检空态（F-22）/ 工作区框（F-24）/ 搜索框（F-28）在本套一致。

## 4. 闸门
```
dart analyze → No issues found!            ✅
逻辑测试     → 27/27                        ✅
构建         → pipoc 57.8s / pipog 61.1s「√ Built …(68.9MB)」✅
产物哈希     → 双 flavor 与 v1.1.72 均不同   ✅
装机         → versionName=1.1.73 / versionCode=185 ✅
实机复验     → rail/pane Δ0、页头 Δ1        ✅（pipoc）
```

## 5. 15 遗留（如实）
① **工作区路径框**：稿 `#D8E0D0` vs 现 `paneAlt #E4ECE0`（Δ16）—— 需按套定值（新机制），**未改**；
② 聊天栏 pane 底已结案（非缺陷，见 v1.1.72）；
③ **markdown 代码块真机目视**：发送链路已打通，但**供应商 429 限流**（3 次）⇒ 仍未验证；
④ 入参条（需 MCP 端点）；pipog 未装机；手机侧延后。

## 6. 证据
`_scratch/ui-plan-15-2026-10-09/`（README + `fix15.py`）；抓图 `15-organic/{r2fix,r2fix2}/`；
台账 §15；代码块配方 `_scratch/ui-plan-14-2026-10-09/CODEBLOCK-VERIFY.md`。

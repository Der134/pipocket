# PiPocket 交付版本清单 — v1.1.44 (156)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:4x。本批 = **glass（03）遥测卡内文字按稿改为全部居中**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.44 / 156** |
| pipoc | 72,189,446 B · sha256 `0EFEFB8B57C6DDABF618F75FF9959943ED9966544D44CC6F73808038EC728F03` |
| 安装 | 平板已装 v1.1.44（当前风格 03 glass） |
| 被取代 | v1.1.43/155（产物已删） |

## 2. 缺陷与修复（FACT）

**用户指正**（附目标图）：「这些按钮的字体都是居中的」——glass 三块遥测卡内 **标签 / 值 / 副行全部居中**。
**真机改前**：左对齐（标签与图标同行左起、值左起、副行左起）。
**修复**：`_telemetryGlass()` 的卡内 `Column` 改 `CrossAxisAlignment.center`，三处文本加 `textAlign: TextAlign.center`，
值行改 `Row(mainAxisAlignment: MainAxisAlignment.center)`（图标 + 值整组居中）。

**复验**：真机顶部 = `APP 内存`（绿，居中）/ `420MB`（居中、粗体、前带图标）/ `8 工具`（居中灰）
｜ `MCP 生态`（红，居中）/ `0 次` / `3 智能体`；整页**非白像素比 0.187** ✅（无空白）。
截图 `glass_eng_v144.png` / `glass_top_v144.png`。

## 3. 本批遵守了 v1.1.43 事故后加固的构建纪律（FACT）

```
analyze → 必须 "No issues found" 才继续
build   → 输出必须匹配 "Built build"，否则 STOP（不复制）
copy 前 → 比对源产物 sha256 与上一版**不同**，相同则 STOP（防「名字新内容旧」的误标包）
```
本轮实测：`analyze: No issues found!` → `build: √ Built build...` → `src sha256=0EFEFB8B… 上一版=68CFE3DF… 是否不同=True` → 复制 ✅

## 4. 闸门

- `dart analyze`（workdir = `pipocket/app`）→ **No issues found!**
- 真机整页健康度 0.187。

## 5. 未完成（登记）

1. **AGENTS.md 追加「构建失败会留旧产物 → 复制前三校验」硬规则**：上一轮脚本因锚点文本已被改动而未落盘，本批仍未补写（下一步第一件事）。
2. 稿中副行 `14.2 帧/s` / `120 FPS` / `100% 成功` 为演示值，按 D20 继续用真值（`pi 版本` / `8 工具` / `3 智能体`）。
3. 第四套（04 neubrutalism）及后续逐套比对。
4. 手机侧同批验证。

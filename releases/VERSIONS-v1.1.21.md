# PiPocket 交付版本清单 — v1.1.21 (133)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。本版为 **v1.1.20 的定点修复**：聊天输入框未贴底。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.21 / 133** |
| pipoc | 72,180,578 B · sha256 `4D9980FF7061490EE84428379ED311975353C8874B9C06D67382FAC7575E1388` |
| pipog | 72,168,706 B · sha256 `2C549E05A460223C86CC7CA2A114B37BB11EB074A764E9DCDCA351E1E0A1B5A0` |
| 签名 / 安装 | `450abf95…10b556`；平板 `02888C1205441540` + 手机 `3B1647011PA00000` 均 Success |
| 中间版本 | v1.1.20/132 被本版取代（同一轮修复内），其产物已删除 |

## 2. 缺陷与根因（用户实测）

**现象**：聊天页输入框下方多出一条 ≈ 系统导航条高度的空白，**没有贴底**（与设计稿 `pipoc_tablet_wide_4pane.png`
「输入框 + 提示行贴底」不符）。

**根因**：底部让位被**算了两遍**——
- v1.1.18 为修「最下面按钮被系统导航条盖住」，在 `main.dart` 的 body 外层加了
  `Padding(bottom: MediaQuery.viewPaddingOf(context).bottom)`（全页面让位）；
- 聊天页输入区**自身还套着一层 `SafeArea`**（默认会再消费一次 `MediaQuery.padding.bottom`）
  ⇒ 输入框被向上推了 2× 导航条高度。

**修复**：聊天页输入区那一层改为 `SafeArea(top: false, bottom: false, ...)`，底部让位只保留全局的一处
（引擎页 / 设置页没有嵌套 `SafeArea`，不受影响）。

## 3. 验证

| 项 | 结论 |
|---|---|
| 闸门 | `dart analyze` **No issues found!**；逻辑测试 **27/27**；双 flavor 构建 + 覆盖 `releases/`（versionCode 133） |
| 真机对照 | `_scratch/pixel-2026-10-08/composer_gap_fixed.png`：**上=渲染图**（输入框+提示行贴底）／**下=v1.1.21 真机**——输入框与提示行之下**只剩系统导航条**，无多余空白 |
| 回归 | 引擎页/设置页底部内容仍在导航条上方可点（v1.1.18 的修复未被破坏） |
| 未覆盖（如实） | 220 张渲染图仍未逐张比对；OAuth 真实端点未验 |

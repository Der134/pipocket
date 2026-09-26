# A2 — PiPocket 设计规范（v1.0 已锁定）

> ⚠️ **已被 UI 重构 v2 取代（2026-09-26）**：现行设计以 `pipocket-ui-redesign/`
> （双风格规格书 + 交互结构详解 + HTML 原型 + 渲染图）为准；本文保留为历史基线，
> C 风格 Material You 与种子色机制已由「暖白 PiPoC / 深色 PiPoG」双 App 取代。

> 状态：**v1.0 锁定（2026-09-20）** —— 用户选定 **C 风格 Material You**，A/B 两套淘汰；
> 新增「主题颜色」选择器（6 项）。mockup：`design/mockups/style-c-material.html`（已同步引擎页）。

## 1. 布局结构（平板优先）

- 壳：`Scaffold` + 顶部 `AppBar`（页标题 + 连接状态点 + 风格切换[预览期]）+ 左侧 `NavigationRail`（连接/会话/聊天/设置，label 常显）。
- 竖屏或窄屏（<700dp）：NavigationRail 折叠为底部 `NavigationBar`；聊天页退化为单列。
- 聊天页：顶部工具行（模型 chip + 发送模式 chip + 压缩/导出）→ 消息流 `ListView`（自底对齐）→ 输入行。宽屏时消息最大宽度 520dp。
- 会话页：2 列卡片网格（>1000dp 可 3 列）；底部长按操作提示卡。

## 2. 间距 / 栅格 / 圆角

| Token | 值 | 用途 |
|-------|----|------|
| 边距 | 22dp 页边距 / 16dp 卡内边距 | 所有页面统一 |
| 卡间距 | 12–14dp | 列表、表单 |
| 圆角 | A=14 / B=6 / C=22 dp | 卡片；气泡 = 圆角(左下角 4dp 特例) |
| 字号 | 标题 18–21 / 正文 15 / 辅助 12–12.5 / 代码 12 | |
| 触控目标 | ≥44dp 高 | 输入框、按钮、rail 目标 |

## 3. 颜色系统（已锁定：Material You 动态种子色）

生成方式统一为 `ColorScheme.fromSeed(seedColor: 种子, brightness: 亮/暗)`，实现于 `app/lib/theme.dart`。

| 亮度模式（3 选 1） | 行为 |
|---|---|
| 浅色 / 深色 / 跟随系统 | `跟随系统` 时响应系统深色模式实时切换 |

| 种子色（4 选 1） | 值 | 说明 |
|---|---|---|
| 默认紫（默认） | `#6750A4` | 即 A2 批准的 C 原始观感；light surface=`#FEF7FF`、primaryContainer=`#EADDFF` |
| 森林绿 | `#228B22` | |
| 青色 | `#00FFFF` | |
| 深天蓝 | `#00BFFF` | |

语义色映射：scaffold=`surface`；卡=`surfaceContainerLow`；chips/输入底=`surfaceContainerHighest`；
accent=`primary`；用户气泡=`primaryContainer`；ok/warn/danger 固定——
light `#386A20/#7D5260/#B3261E`，dark `#A5D6A7/#EFB8C8/#F2B8B5`。
选择入口：设置页 → 外观 → 「选取颜色」底部弹层，6 项（亮度 3 + 颜色 3+默认）同列展示；
选择即生效并经 SharedPreferences 持久化（key：`theme.mode` / `theme.seed`）。

## 4. 组件规范

| 组件 | 规格 |
|------|------|
| 状态点 | 9dp 圆 + 同色 30% 光晕；绿=已连接，琥珀=流式中，红=断线/错误 |
| 工具调用卡 | 折叠行：图标+`工具名 参数` 单行省略 + 右侧耗时；展开：等宽输出块（scaffold 底色）；运行中图标 play、错误红边 |
| 思考卡 | 折叠行：思考图标 + "思考过程 · 耗时"；正文 12.5sp 行高 1.6，dim 色 |
| 用户气泡 | accentSoft 底，右上/左下/左上全圆角、右下 4dp；最大宽 520dp |
| 模型/档位 chip | 胶囊，选中 accentSoft 底+accent 字，未选中描边 |
| 上下文条 | 4dp 线性进度（warn 色）+ 12sp 摘要行"上下文 x% · $y · in/out · settled" |
| 输入行 | 圆角输入框（fill surfaceAlt）+ 主色圆形发送钮 |
| 会话卡 | 标题 15.5 w600 + 一行元信息 12 dim；点击进入，长按菜单 |
| 开关 | 各风格 `Switch` 默认形；设置分组标题 = accent 12.5sp 加字距 |

## 5. 动效

- 页面切换：150–250ms fade（rail 切页）。
- 流式：文本增量追加 + 尾部光标块闪烁（1s steps(2)）；工具卡输出覆盖式刷新不滚动跳动。
- 断线：AppBar 下方红条 slide in。

## 6. 文案与图标

- 界面中文；技术名词保留英文原文（steer/followUp/compaction、defaultTools 等）与 pi 文档一致。
- 关于页固定文案："基于 MIT 开源项目 pi 构建，非官方客户端"；不使用 pi 官方 logo；App 图标 = π 字母标（mockup 同款）。

## 7. 已决事项（原待定项）

1. ~~风格选定~~ → **C Material You 已锁定**（2026-09-20），A/B mockup 保留于 git 历史不再使用。
2. 暗色变体：经 `ColorScheme.fromSeed` 自动生成（跟随系统/深色模式），无需单独维护 token。
3. P1 页面已按 PRD §9 改为引擎页（无二维码/配对元素）。

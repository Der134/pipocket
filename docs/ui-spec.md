# A2 — PiPocket 设计规范（草案）

> 状态：**草案（风格未锁定）** —— 3 套 mockup 已出，用户选定 A/B/C 后本规范去掉另外两套配色并标记 v1.0 锁定。
> 结构、栅格、组件、交互三套共用（mockup 刻意保持布局一致）；差异只在配色/字体/圆角/密度 token。
> mockup：`design/mockups/style-a-paper.html` / `style-b-terminal.html` / `style-c-material.html`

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

## 3. 三套风格 token（对应 lib/theme.dart）

| Token | A 暖纸 Paper | B 终端 Terminal（临时默认） | C Material You |
|-------|-------------|--------------------------|----------------|
| scaffold | `#FAF7F2` | `#0D1117` | `#FEF7FF` |
| surface（卡） | `#FFFDF9` | `#161B22` | `#F3EDF7` |
| surfaceAlt | `#F1ECE3` | `#1C2330` | `#E8DEF8` |
| onSurface | `#2C2A26` | `#D7DDE6` | `#1D1B20` |
| onSurfaceDim | `#6F6A60` | `#8B949E` | `#49454F` |
| accent | `#C2571B` 赭石 | `#3FB950` 终端绿 | `#6750A4` 紫 |
| accentSoft（用户气泡） | `#F4E3D5` | `#1F3A28` | `#EADDFF` |
| ok / warn / danger | 绿`#3D7A4E` / 琥珀`#B08A2E` / 红`#B3402E` | 绿`#3FB950` / 琥珀`#E3B341` / 红`#F85149` | 绿`#386A20` / 玫红`#7D5260` / 红`#B3261E` |
| 字体 | 衬线感（Segoe UI/MiSans，标题可 Georgia） | 全局等宽（Consolas/Cascadia Mono 回退） | 系统无衬线（MiSans/Segoe UI） |
| 亮暗 | 亮 | 暗 | 亮（暗色变体批次3补） |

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

## 7. 待定项（锁定时确认）

1. **风格选定**：A / B / C → 未选前 Flutter 以 B 临时渲染，`lib/theme.dart` 三套并存、AppBar 内置切换器便于你在真机上对比。
2. C 风格暗色变体、A 风格衬线标题字体在安卓上的替代（Noto Serif SC）——选定后批次3首日落实。

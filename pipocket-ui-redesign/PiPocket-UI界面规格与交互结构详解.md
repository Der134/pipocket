# PiPocket UI 界面规格与交互结构详解

> **配套关系**：本文是《PiPocket-UI设计方案-双风格规格书》的工程详解篇，逐区域给出
> **规格尺寸 / 布局位置 / 交互逻辑 / 层级与二级结构**。
> 所有 class 名与 `version-a-chatgpt-codex.html` / `version-b-claude-code.html` 一一对应；
> A/B 两版共用全部几何结构与交互，仅色彩/字体 token 不同（差异处标注「A: / B:」）。
> 单位一律 dp（HTML 中即 px）；「手机横屏」= 宽 701–1100 且高 ≤500（如 792×360）。

---

## 1. 全局层级体系

### 1.1 浮层层级表（z-index / 堆叠顺序）

| 层级 | 名称 | 位置 | 说明 |
|---|---|---|---|
| L0 | 基础界面 | `.app` 四栏网格 | 全部常规内容 |
| L10 | 下拉菜单 | 顶栏 ⋮、chip picker | 遮罩点击关闭 |
| L20 | 命令补全浮层 | `.cmdstrip`（交互态） | 本稿为常驻示意；落地为聚焦 `/` 时浮出 |
| L30 | 侧滑抽屉 | 手机端会话列表 | ≤700dp 时会话列的另一种形态 |
| L40 | 底部导航 | `.bottomnav`（position:fixed） | 仅 ≤700dp；高度 66 含 8dp 手势区 |
| L50 | 设备状态栏 | `.statusbar`（fixed, pointer-events:none） | 渲染示意；实机为系统层，App 内对应 edge-to-edge inset |
| L60 | 全局对话框宿主 | extension_ui select/confirm/input/editor | **最高业务层**：挂 `MaterialApp.builder`，任意 Tab 可达；停止/崩溃时 `cancelAll()` 回 `cancelled:true` |
| L70 | Snackbar/Toast | 复制成功、导出路径提示 | 自动消失，不打断输入 |

> 规则：L60 对话框存在时，L40/L20 不可交互；引擎停止/崩溃必须清空 L60（现有 ISSUE-059 #4 行为保留）。

### 1.2 视觉信息层级（三级灰阶体系）

| 层级 | Token（A / B） | 用于 |
|---|---|---|
| 一级 | `--text`：A `#ECECEC` / B `#1F1E1D` | 标题、会话名、助手正文、参数值 |
| 二级 | `--text-2`：A `#9B9B9B` / B `#6B6862` | 说明、时间、统计、占位 |
| 三级 | `--text-3`：A `#6E6E6E` / B `#98948B` | 仅装饰（版本号、提示行），**不承载关键信息** |

### 1.3 全局组件树（二级结构总纲）

```text
AppShell (.app，grid 4 栏 × 1 行，height:100vh)
├─ StatusLayer (.statusbar)                       [L50，仅渲染示意]
├─ NavigationRail (.rail)                         [≥701dp]
│   ├─ Logo (.logo)
│   ├─ RailItem ×4 (.railitem)：引擎 / 会话 / 聊天(active) / 设置
│   └─ Version (.railver)
├─ SessionColumn (.sessions)                      [仅 ≥1101dp]
│   ├─ Header(.s-head)= 标题 + 新建按钮(.btn-new)
│   ├─ SearchBox (.s-search)
│   └─ SessionList (.s-list)
│       ├─ GroupHeader ×n (.s-group，按 cwd)
│       └─ SessionItem ×n (.s-item[.active])
├─ ChatColumn (.chat)
│   ├─ TopBar (.topbar)
│   │   ├─ 左：标题(.t-title)+路径(.t-cwd) / chips 行(.t-chips)
│   │   └─ 右：操作区(.t-actions)= 复制最后回复 + 更多⋮
│   ├─ MessageStream (.msgs > .msg-col)
│   │   ├─ UserBlock (.user-block)= 附件chip + 气泡 + 操作行
│   │   ├─ ThinkingTile (.think-row)
│   │   ├─ ToolCard ×n (.toolcard)= 头部[+ 展开体 + 脚注]
│   │   ├─ ErrorBubble (.errcard)
│   │   └─ AssistantMessage (.assistant)= 段落 + CodeBlock + 光标
│   ├─ UsageStatsBar (.statsbar > .stats-in)
│   └─ ComposerZone (.composer-zone > .cz-in)
│       ├─ CommandStrip (.cmdstrip)
│       └─ Composer (.composer)= 附件 + 输入 + 发送/停止
├─ EnginePanel (.engine)                          [仅 ≥1101dp]
│   ├─ Header = 标题 + 状态胶囊(.e-status)
│   ├─ Card 运行时 (.e-card > .e-row ×5)
│   ├─ Card 已加载 (.e-chips)
│   ├─ Card 工作区
│   └─ Buttons (.e-btns)= 自检 / 导出 HTML / 诊断包
└─ BottomNav (.bottomnav)                         [仅 ≤700dp，fixed]
    └─ BnItem ×4：引擎 / 会话 / 聊天(active) / 设置
```

---

## 2. 四档布局装配与尺寸预算

### 2.1 平板横屏 1280×854（≥1101dp）

```text
┌──────────────────────────────────────────────────────────────────┐ 24 状态栏
├────┬───────────┬────────────────────────────────┬────────────────┤
│ 76 │   272     │            636 (1fr)           │      296       │
│Rail│  会话列    │  ChatColumn                    │  EnginePanel   │
│    │           │  ├ TopBar        ≈58           │                │
│    │           │  ├ MessageStream flex ≈604     │                │
│    │           │  ├ UsageStatsBar ≈30           │                │
│    │           │  └ ComposerZone ≈138           │                │
└────┴───────────┴────────────────────────────────┴────────────────┘
```

- 栏宽合计：76 + 272 + 636 + 296 = 1280（聊天列 `minmax(0,1fr)` 吸收余量）。
- 消息内容列 `.msg-col` max-width 700 > 可用 636−48(padding)=588，**实际生效 588 居中**。
- 固定行高预算：状态栏 24 + 顶栏 58 + 统计条 ≈30 + 输入区带 ≈138（命令条 34 + 间距 8 + 输入 52 + 提示 22 + 上下 padding 22）→ 消息区 ≈604。

### 2.2 平板竖屏 854×1280（701–1100dp）

```text
┌──────────────────────────────────────┐ 24
├────┬─────────────────────────────────┤
│ 76 │          778 (1fr)              │  Rail + ChatColumn 双栏
│Rail│  顶栏 58 / 消息 flex ≈944        │  会话列、引擎面板隐藏
│    │  统计 30 / 输入 ≈138             │  （经 Rail 切页进入）
└────┴─────────────────────────────────┘
```

- 消息内容列可用 778−48=730，`max-width:700` **封顶生效**，左右自动居中。

### 2.3 手机竖屏 360×792（≤700dp）

```text
┌──────────────────────┐ 20 状态栏
│  TopBar        ≈54   │ 标题+chips 两行
│  MessageStream ≈500  │ flex（滚动）
│  UsageStatsBar ≈26   │
│  CommandStrip  ≈36   │ 横向滚动
│  Composer      ≈64   │ 含 padding
│  BottomNav     66    │ fixed，含 8 手势区
└──────────────────────┘
```

- 内容宽 360−28=332；气泡 max-width 88%。
- `.chat` 预留 `padding-bottom:66` 给 fixed 导航。

### 2.4 手机横屏 792×360（701–1100 且高 ≤500）

```text
┌──────────────────────────────────────────┐ 20 状态栏
├────┬─────────────────────────────────────┤
│ 56 │  TopBar ≈46（标题+chips 同行）        │  icon-only Rail
│Rail│  MessageStream ≈172（滚动）          │
│    │  统计 ≈24 / 命令条 ≈30 / 输入 ≈52    │
└────┴─────────────────────────────────────┘
```

- 内容宽 736−32=704，`max-width:640` 封顶。
- 识别条件 Flutter 等价：短边 <600dp 且宽高比 >1.8。
- 全部减薄 token：正文 13.5/1.6、代码 10.5、气泡 max 70%、按钮 32、输入 42。

---

## 3. 逐区域规格详解

> 每区按「位置 → 规格表 → 二级结构 → 交互逻辑 → 状态机」展开。

### 3.1 设备状态栏 `.statusbar`

| 项 | 值 |
|---|---|
| 位置 | fixed 顶部全宽，z50，`pointer-events:none`（不挡内容） |
| 尺寸 | 高 24（手机/横屏 20），左右 padding 18（手机 14） |
| 字体 | 11 / 10，`--text-2`，字距 0.4 |
| 结构 | 左：时间 `14:32`；右：信号SVG + WiFi SVG + 电池(20×10 CSS 绘制) |
| 交互 | 无（系统层示意；实机由 edge-to-edge inset 消费，Shell 统一处理） |

### 3.2 NavigationRail `.rail`（≥701dp）

| 项 | 值 |
|---|---|
| 位置 | grid 第 1 列，全高，左边贴屏 |
| 尺寸 | 宽 76（横屏手机 56）；padding 14 0 12（56 档：10 0 8） |
| Logo | 38×38 r12（B: 赤陶橙底白字；A: `--bg-bubble`），font 19/700，下距 14 |
| RailItem | 宽 58（56 档 44）×高 ≈52，r12，纵向 icon20 + label 10.5，间距 3 |
| 激活态 | A: `--bg-bubble` 整项底 + `--text`；B: `--bg-soft` 底 + icon `--accent-strong` |
| 悬停 | `--bg-hover` / B `--bg-soft`，150ms ease |
| 版本号 | 底部 `margin-top:auto`，9.5，`--text-3`（横屏档隐藏） |

**交互逻辑**：
1. 点击项 → 切换对应整页（引擎/会话/聊天/设置）；`聊天` 为默认激活。
2. 701–1100dp 档点击「会话/引擎」→ 该内容占满 1fr 列（单栏切换），再点「聊天」返回。
3. ≥1101dp 档「会话/引擎」内容已并列常驻，点击仍跳整页视图（看全量列表/设置）。
4. 外接键盘：`Ctrl+1..4` 快切（建议新增，落 Flutter Shortcuts）。

**状态机**：`active ∈ {引擎, 会话, 聊天, 设置}`，单选；页面路由唯一真源。

### 3.3 底部导航 `.bottomnav`（≤700dp）

| 项 | 值 |
|---|---|
| 位置 | fixed 底部全宽，z40 |
| 尺寸 | 高 66（含 padding-bottom 8 手势区），4 项 `flex:1` ≈各 90 宽 |
| 项结构 | 纵向 icon20 + label 10 + 激活圆点 4×4（间距 3） |
| 激活态 | A: label/icon `--text` + 白点；B: `--accent-strong` + 赤陶橙点 |

**交互逻辑**：单击切 Tab（与 Rail 同路由真源）；系统返回键 = `moveTaskToBack`（退后台不杀引擎，ISSUE-030 现状）；切换无动画（即时），页面内滚动位置各自保留。

### 3.4 会话列 `.sessions`（仅 ≥1101dp）

| 项 | 值 |
|---|---|
| 位置 | grid 第 2 列，全高独立滚动（`.s-list` flex:1 overflow-y） |
| 尺寸 | 宽 272；padding 14 12 |
| Header | 标题 13/600 字距1 + 新建按钮（padding 6 12，r999，font 12；A: `--bg-bubble` / B: 橙底白字） |
| 搜索框 | 高 34，r10，font 12.5，icon 13；A: `--bg` 底+描边 / B: 白底+描边+微影 |
| 组头 `.s-group` | mono 9.5，`--text-3`，margin 14 4 6，单行省略（cwd 全路径） |
| 会话项 | padding 8 10，r10，间距 2；名称 13/500 单行省略；meta 11 `--text-2`（时间 · N 条 · $x） |
| 激活项 | A: `--bg-bubble` 底；B: 白卡+微影+左缘 3px 赤陶橙条（上下缩进 10） |

**二级结构**：`GroupHeader(cwd) → Item(name, meta)`；组按 cwd 聚类（与「在该目录新开 pi」等价）。

**交互逻辑**：
1. 点击项 → `switch_session`（含目标 cwd 重建）；激活态迁移，聊天流重载。
2. 新建 → `new_session`，新项插入当前 cwd 组顶。
3. 搜索：聚焦弹软键盘 → 输入 → **250ms 防抖** → 按标题/cwd 内存过滤（零新增 IO，ISSUE-040）；清空即还原。
4. 长按项 → 底部菜单：继续 / 重命名（`set_session_name`）/ 克隆（RPC `clone`）/ 导出 HTML（`export_html`→写文件→Toast 路径）/ 删除（**二次确认对话框**，barrierDismissible:false）。
5. meta 费用与聊天页统计条同源，保证口径一致。

### 3.5 聊天顶栏 `.topbar`

| 项 | 值 |
|---|---|
| 位置 | 聊天列第 1 行，flex space-between，下描边 1px |
| 尺寸 | padding 10 20（手机 8 14 / 横屏 6 14）；高 ≈58（手机 54 / 横屏 46） |
| 标题 | 15/600（B 衬线 17/700；手机 14；横屏 13.5），单行省略；旁 cwd mono 10.5 `--text-3` max-width 230 |
| chips 行 | margin-top 7（横屏 0，与标题同行）；chip 高 25（23/21），r999，1px 描边，font 11.5（10.5/10），图标点 6×6 |
| chip1 | `● DeepSeek · deepseek-v4-flash`（绿点=模型在线） |
| chip2 | `思考 关`（thinking level） |
| 操作区 | iconbtn 32×32 r8 ×2：复制最后回复、更多⋮（图标 16） |

**交互逻辑**：
1. 模型 chip 点击 → 底部 picker：数据源 `get_available_models`；unknown 时回退 settings 显示并标注「（未生效）」；无配置显示「未配置模型」。
2. 思考 chip 点击 → 档位菜单（off/low/medium/high…），只显示 `thinkingLevelMap` 支持的档位；选中即 `set_thinking_level` 生效。
3. 复制按钮 → 取最后一条 assistant 内容入剪贴板 → Snackbar「已复制」（绕开 SelectableText 长按冲突，ISSUE-037）。
4. ⋮ 菜单：立即压缩（对话框可填自定义指令 + 诚实提示「小会话可能无收益」）/ 连通性自检 / 导出 HTML / 会话信息（cwd、消息数）。

### 3.6 消息流 `.msgs > .msg-col`

容器：`flex:1; overflow-y:auto`（横向由内容自约束），padding 18 24 6（手机 12 14 4 / 横屏 10 16 4），滚动条隐藏；`.msg-col` max-width 700（横屏 640）居中，纵向 gap 16（13/10）。滚动跟随：贴底判定 + `_selfScrolling` 标记，每帧 28% 平滑跟随（不回归）。

#### 3.6.1 用户块 `.user-block`（右对齐纵列）

| 部件 | 规格 |
|---|---|
| 附件 chip | margin-bottom 8；padding 5 10，r8，1px 描边，font 11.5，回形针 12；文案 `截图.png · 640 KB` |
| 气泡 `.user-bubble` | A: `--bg-bubble` 实底 r18；B: 白卡 r16 + 1px 暖描边 + 微影；padding 10 16（手机 9 13）；font 14.5/1.6；max-width 78%（88/70） |
| 操作行 | margin-top 6，右对齐 gap 14；「复制」「分叉」= icon12 + 文案 11，`--text-3`（触屏常显 60% 透明） |

**交互逻辑**：
1. 点按气泡 → `SelectableText` 系统选择（现状保留）。
2. 长按气泡 → 分叉流程：`get_fork_messages` → 选择起点 → `fork` → 切入新分支会话（原支保留）。
3. 复制 → 剪贴板 + Snackbar；分叉图标 → 等价长按菜单。

#### 3.6.2 思考折叠 `.think-row`

- 规格：行高 ≈30，font 13 `--text-2`；✦ 14（A `#8E8EA0` / B 赤陶橙）；B 版整条浅驼底 r10 padding 7 12；chevron 12。
- 结构：`✦ 思考过程 · N 秒（已折叠） ▾`。
- 交互：点击展开 thinking 分块（流式期间分块实时追加）；chevron 旋转 180°，250ms；再点折叠。thinking 不参与打字机（帧驱动仅作用于 text）。

#### 3.6.3 工具调用卡 `.toolcard`（核心组件）

| 部件 | 规格 |
|---|---|
| 头部 | padding 9 12，gap 9：终端 icon 15 `--text-2` → 名称 mono 12.5（flex:1 单行省略）→ 状态徽章 mono 10.5 r999 padding 2.5 9 |
| 展开体 | 上描边，A: `#0D0D0D` / B: `#262624`；padding 10 13；mono 11.5/1.75；`$` 前缀三级灰、命令一级灰、`ok` 成功绿 |
| 脚注 | 上下描边间 padding 7 13，font 11.5 `--text-3`：`展开完整输出（24 行）▾` |
| 圆角/底 | r12，A `#1E1E1E`+描边；B 白卡+暖描边+微影 |

**状态机**：`running`（amber 底徽章 + 计时 +1s 递增）→ `done`（绿 ✓ 耗时）｜`error`（转 ErrorBubble 归因）｜`aborted`（停止导致，灰「已中止」）。

**交互逻辑**：
1. 点击头部/脚注 → 展开完整输出（max-height 过渡 250ms）；展开中输出继续按 `toolCallId` 精确回填（ISSUE-044 行为）。
2. running 时长按 → 「停止」→ `abort`（含 abort_bash）→ 徽章转 `aborted`。
3. 卡片**不参与打字机**，事件到达即渲染（帧驱动豁免）。
4. 多工具并发按到达顺序纵排；同名工具不合并（保留 toolCallId 唯一性）。

#### 3.6.4 错误气泡 `.errcard`

- 规格：r12，1px `--err-border`，底 `--err-bg`，padding 10 13，gap 9；三角警示 15；标题 12.5/600 `--err-text`；解释 11.5（A `#C98B84` / B `#BC7A62`）；动作链接 11.5 下划线 offset2。
- 归因映射（phase-19 行为，永不静默）：

| 错误 | 标题 | 动作路由 |
|---|---|---|
| 401 | API Key 无效或已过期 | → 供应商设置 Tab（provider_card） |
| 402 | 余额不足 | → 对应供应商充值说明 |
| 429 | 供应商限流 | → 设置-网络（retry.maxRetries） |
| 网络 | 连接失败/超时 | → 设置-网络（httpProxy / httpIdleTimeoutMs） |

#### 3.6.5 助手消息 `.assistant`

- 规格：font 14.5/1.7（**B: 衬线 15/1.85**；手机 14；横屏 13.5/1.6）；段落 margin-bottom 10；行内代码 mono 12 r5 padding 1.5 6（A: `--bg-bubble` 底 / B: 浅驼底 `#8A4A2E` 字）。
- 代码块 `.codeblock`：r10，1px 描边；头 padding 6 13 mono 10.5（`Kotlin · 12 行`｜`复制`）；pre padding 12 14 mono 12/1.75 横向滚动；A 用 VSCode Dark+ 语法色、B 用暖调语法色（token 见规格书 3.1/4.1）。
- 流式光标 `.cursor`：7×14 方块，`blink 1.1s steps(2)`；A `--text` / B `--accent`。
- 交互：`复制` → 剪贴板；代码横向滚动手势独立于纵向跟随；渲染层扩展（LaTeX→Unicode、mermaid CustomPainter、mindmap 自绘树）沿用零 token 原则，mermaid 失败回退代码块；mindmap 适配态不可拖出边界、放大后可拖（ISSUE-059）。

### 3.7 用量统计条 `.statsbar`

| 项 | 值 |
|---|---|
| 位置 | 消息流与输入区之间，上描边 1px，全宽；内容行 max-width 700 居中 |
| 尺寸 | padding 7 20（手机 6 12 / 横屏 4 14），高 ≈30（26/24） |
| 结构 | `上下文 32%`（mono 11）→ 进度条 104×4（手机 72 / 横屏 64，r999，32% 填充：A `--ok` / B `--accent`）→ `· 本会话 $0.42 · 18 条` → 右侧 `上次自检 0.9s ✓`（mono 10.5，手机/横屏隐藏） |
| 交互 | 非交互展示；compact 后拿不到 `contextUsage` 时显示 `上下文 —`，**整条不消失**（ISSUE-060）；数值与会话列表 meta 同源 |

### 3.8 命令补全条 `.cmdstrip`

| 项 | 值 |
|---|---|
| 位置 | 输入区上方，间距 8；内容宽随聊天列 |
| 尺寸 | r12，1px 描边，padding 7 11（横屏 4 9），高 ≈34（30）；A: `#1B1B1B` 底 / B: 白卡+微影 |
| chip | mono 11（横屏 10），r6，padding 3 8（2 7）：命令名 600（A `--text` / B `--accent-strong`）+ 灰说明 |
| 溢出 | 手机/横屏 `overflow-x:auto` 横滚，滚动条隐藏 |

**交互逻辑**：
1. 触发：输入以 `/` 开头时浮出（本稿常驻为展示形态）；Esc/清空收起。
2. 数据源合并：本地命令（`/cd /pwd /ws /help`）+ pi 侧 `get_commands`（扩展/技能/模板命令）。
3. 键盘：↑↓ 选中 → 高亮态（描边加粗）；Enter/Tab 补全；继续输入即前缀过滤。
4. 回车执行：**本地命令永不发送模型、零费用**；命中 pi 命令 → 转发 prompt；未命中 → 不发送 + 相近命令提示（ISSUE-029）。行首空格转义为普通文本。

### 3.9 输入区 `.composer`

| 项 | 值 |
|---|---|
| 位置 | 聊天列底部常驻；外层 `.composer-zone` padding 8 20 14（手机 6 12 10 / 横屏 6 14 8） |
| 尺寸 | r26（手机 24 / 横屏 21），min-height 52（48/42），padding 8（横屏 5），gap 6；A: `--bg-input` 实底 / B: 白卡+描边+微影 |
| 附件钮 | 36×36（横屏 32）圆形，hover `--bg-hover`；icon 19 |
| 输入位 | flex:1，font 14.5，单行省略；placeholder `输入消息，或继续输入命令名…`；`/` 前缀高亮（B 橙色 mono） |
| 发送钮 | 36×36（横屏 32）圆形：A 白底黑箭头 / B 橙底白箭头；icon 17 |
| 提示行 | margin-top 7，font 10.5 居中：`Enter 发送 · Shift+Enter 换行 · 「/」本地命令零费用，永不发送给模型`（手机/横屏隐藏） |

**交互逻辑**：
1. 发送：Enter 或点发送 → prompt RPC；发送后输入清空，命令条收起。
2. 流式中发送 → **弹窗二选一**：`steer`（本轮换口）/ `followUp`（排队下一轮）；选择写入 `streamingBehavior` 记忆（ISSUE-012/013）。
3. 流式中发送钮变 **停止**（同位替换，A 描边红 / B `--err-text`）→ `abort`。
4. 附件：+ → SAF 选择 → 复制到私有 uploads → 闸口校验（文本 ≤64KB 内联 / 图片 ≤6MB base64；PDF/Office/压缩包 → 明确拒绝对话框）→ 生成附件 chip 于用户块。
5. 软键盘 action=send；外接键盘 Shift+Enter 换行、Enter 发送。

### 3.10 引擎面板 `.engine`（仅 ≥1101dp）

| 项 | 值 |
|---|---|
| 位置 | grid 第 4 列，全高独立滚动 |
| 尺寸 | 宽 296；padding 14；卡片间 gap 11 |
| 头部 | 标题 13/600（B 衬线 14/700）+ 状态胶囊（padding 4 10，r999，font 11.5；圆点 7 脉冲 2s） |
| 卡片 | r12，1px 描边，padding 11 12；A: `#212121` 底 / B: 白卡+微影；小标题 h5 11/600 字距 0.5 |
| 参数行 `.e-row` | padding 4.5 0，flex space-between baseline；键 12 `--text-2` / 值 mono 11 右对齐可换行 |
| 运行时五行 | pi 版本 0.87.1 ｜ Node 26.4.0·arm64 ｜ 资产 assetVersion 5 ｜ 保活 前台服务·白名单 ✓ ｜ 自愈 退避 1s/2s/4s ×3 |
| 已加载 chips | flex wrap gap 6；chip font 10.5 r6 padding 3 8：扩展 ×2 / 技能 archify / 模板 ×4 / 信任已开启 |
| 工作区卡 | mono 11 路径 + 注记 10/1.6「GUI 与 /cd 共用同一入口；切换不重启引擎」 |
| 按钮组 | 主按钮高 34 r10 font 12.5/600（A 白底黑字 / B 橙底白字）；ghost 高 32 r10 描边 font 12；纵向 gap 7 |

**交互逻辑**：
1. 状态胶囊点击 → 引擎页整屏（启停大按钮、崩溃自愈策略、日志入口）。
2. `连通性自检` → 确认弹窗 → 发送「只回复 OK」→ content 非空判定 → 按钮副文案更新耗时（真机 0.9s 口径）。
3. `导出 HTML` → `export_html` RPC → 写共享存储 → Snackbar 文件路径。
4. `诊断包` → 日志 + settings/auth/models 快照 → **三层脱敏** → 系统分享。
5. 工作区卡点击 → 自建目录浏览器（共享存储根起步，`MANAGE_EXTERNAL_STORAGE` 引导）→ `enter(path)` → 种 session 文件 + `switch_session`；**引擎 PID 不变、零模型调用**。
6. 资产过期 → 顶部黄条提示（assetVersion 升级场景，ISSUE-058）。

**状态机（胶囊）**：`运行中`（绿脉冲）/ `停止`（灰）/ `重启中·自愈`（amber，显示剩余重试次数）/ `资产过期`（amber 边）。

---

## 4. 核心交互流程时序

| # | 流程 | 时序 |
|---|---|---|
| F1 | 发送→流式渲染 | 输入 → Enter → prompt RPC → `message_update` 事件流 → 打字机逐帧 reveal → `_followScroll` 每帧 28% 跟随 → 完成 → 统计条刷新 |
| F2 | 流式中追加输入 | 输入可行 → 发送 → 弹窗 [同轮换口 steer / 排队 followUp] → 选择 → 执行 → 记忆 `streamingBehavior` |
| F3 | 停止 | 停止钮 → `abort`（含 abort_bash）→ running 工具卡转 `aborted` → 恢复输入态 |
| F4 | 长按分叉 | 长按用户气泡 → `get_fork_messages` → 选起点 → `fork` → 自动切入新分支 |
| F5 | 会话管理 | 长按列表项 → 重命名/克隆/导出/删除(二次确认) → RPC → 列表就地更新 |
| F6 | 会话搜索 | 聚焦 → 输入 → 250ms 防抖 → 标题/cwd 内存过滤 → 零新增 IO |
| F7 | 工作区切换 | 面板卡 → 目录浏览器 → `enter(path)` → 种 session → `switch_session` → PID 不变 |
| F8 | 连通性自检 | 按钮 → 确认 → 「只回复 OK」→ content 非空 → 耗时回执 |
| F9 | 引擎生命周期 | start() → 前台 Service + `engine_active` → 崩溃指数退避 1/2/4s ×3（`_userStopped` 守卫）→ 回前台 `get_state`+`touch status` 对账 |
| F10 | `/` 命令 | `/` 输入 → 补全条 → 本地命令本地执行（零费用）；pi 命令转发 prompt；未命中不发送 |
| F11 | 附件 | + → SAF → 私有 uploads → 64KB/6MB 闸口 → 文本内联/图片 base64 → chip → 随 prompt 发送 |
| F12 | 错误归因 | 错误帧 → 401/402/429/网络映射 → ErrorBubble → 动作路由对应设置页 |
| F13 | 立即压缩 | ⋮ → 对话框（可填自定义指令 + 诚实提示）→ 回执真数字/占位 → 统计条刷新；小会话可能 no-op |

---

## 5. HTML class ↔ Flutter 组件映射

| 区域 class | 建议组件名 | 备注 |
|---|---|---|
| `.rail` / `.bottomnav` | `PiRail` / `PiBottomNav` | 700dp 断点沿用（ISSUE-042） |
| `.sessions` 系列 | `SessionListPane` / `SessionListItem` | 手机端为 Tab 页+长按菜单 |
| `.topbar` | `ChatTopBar` | chips 内含 `ModelChip`（沿用语义化） |
| `.think-row` | `ThinkingTile` | 折叠态默认 |
| `.toolcard` | `ToolCallCard` | 状态机四态；实时回填逻辑不动 |
| `.errcard` | `ErrorBubble` | 归因+动作路由 |
| `.statsbar` | `UsageStatsBar` | `上下文 —` 占位规则 |
| `.cmdstrip` | `CommandSuggestStrip` | 浮出形态 + 键盘导航 |
| `.composer` | `ComposerField` | 发送/停止同位替换 |
| `.engine` | `EngineSidePanel` | 手机端为引擎 Tab 整页 |

---

**UI Designer** · 2026-09-26 · 本篇与双风格规格书、HTML 原型、8 张渲染图共同构成完整交付；数值如与 HTML 冲突，以 HTML 为准（本文即按其 CSS 抄录）。

---

# 附录 D：第二批渲染 · 扩展界面规格（7 屏）

> 对应文件：`screens-a-settings-engine.html`（screen=1/2/3）、`screens-b-overlays.html`（screen=1/2/3/4）
> 渲染图：`renders/A-settings-tablet.png`、`A-engine-tablet.png`、`A-settings-phone.png`、
> `B-providers-tablet.png`、`B-steer-dialog-phone.png`、`B-sessions-tablet-portrait.png`、`A-workspace-browser.png`

## D.1 设置页 · 二级导航结构（12 组 → 分组）

设置页采用**「Rail 一级 + 二级导航列 + 内容区」三栏**结构（平板横屏）／**「整页 + 底部导航」**（手机）。

| 二级导航分组 | 组内条目 | 项数 |
|---|---|---|
| 模型与推理 | 模型 / 内置工具 / Shell | 4 + 8 + 2 |
| 会话与上下文 | 会话 / 压缩与重试 / 消息队列 / 上下文与信任 | 2 + 5 + 2 + 3 |
| 扩展与生态 | 扩展与技能 / 供应商凭证 | 5 + 38 |
| 体验与系统 | 网络 / 图片 / 外观 / 关于 | 6 + 2 + 2 + 2 |

合计 **12 组 42 项**，与文档 `docs/PRD.md` 的 42 项映射一一对应。

**二级导航列规格**：宽 248（batyan 批一批为 272，本批收敛至 248 给内容区更多空间）；
`.navgroup` 组头 mono 9.5 `--text-3`；`.navitem` padding 8 10 r10 font 12.5，右侧 `.cnt` 项数 mono 10；
激活态：A `--bg-bubble` / B 白卡 + 微影 + 图标转 `--accent-strong`。

**行控件规格表**：

| 控件 | class | 尺寸 | 交互 |
|---|---|---|---|
| 开关 | `.sw` | 40×23，圆钮 18 | 点击切换；A 开启 `--ok` 绿，B 开启 `--accent` 橙 |
| 分段 | `.seg` | 高 27，段 padding 5 11 | 单选；选中段 `--bg-bubble`（B `--accent-soft` + 橙字） |
| 数值输入 | `.field` | min-width 96，右对齐 mono 11.5 | 点击弹数值对话框（`barrierDismissible:false`，phase-71 加固） |
| 滑块 | `.slider` | 132×4，滑块 14 | 拖动实时预览；松手写盘 |
| 只读值 | `.row-val` | mono 11.5 右对齐 | ⬜ 后缀 + 右 chevron 进入子页 |
| 危险按钮 | `.btn-sm.warn` | padding 5 11 | 二次确认后执行 |

**行状态**：
- 常态：`hover` → `--bg-hover`；
- **锁定态 `.row.locked`**：label/desc 降为三级灰，右侧标注「仅桌面 TUI 生效」（PRD #42）；
- **待复验态**：desc 后附 mono 标签 `🟡 待真机复验 (ISSUE-062)`；
- **不可用态**（npm/git 来源）：值显示「不可用 · 沙盒无 npm」而非灰掉，保证用户知情。

## D.2 引擎页完整版

**结构**：`过期提示条 → 状态 hero → 四指标 → 双列表（扩展生态 / 保活自愈）→ 引擎日志 → 工作区`

| 区域 | 规格 |
|---|---|
| 过期提示条 `.banner` | amber 底 10% + amber 描边，r10，padding 9 13，font 11.5；仅 `assetVersion` 落后时出现 |
| 状态 hero `.hero` | r14，padding 16；左侧 12px 脉冲圆点 + 标题 16/600 + 副行 11.5 三级灰；右侧按钮组 |
| 指标卡 `.metrics` | 4 列等宽，1px 间隙用 `--border-soft` 充填；值 mono 15，单位 10.5 三级灰 |
| 双列表 `.two` | 1fr/1fr 两列；`.li` 行高 9 14，名称 mono 11.5 flex:1 省略 |
| 热度条 `.heat` | 56×14 r3，绿色填充表示会话/使用频次；不可用项为纯 `#2A2A2A` |
| 日志 `.log` | `--code-bg` 底，mono 10.5/1.9，时间戳三级灰，`ok` 绿 / `warn` amber；max-height 132 可展开 |

**三按钮语义**：`连通性自检`（主，白底/橙底）→ 确认弹窗 → 「只回复 OK」→ 回执耗时；
`停止引擎`（ghost）→ `_userStopped` 守卫置位，删 `engine_active` 标记；
`强制重启`（danger 描边）→ 先 stop 再 start，跳过自愈退避。

**日志区交互**：默认展示最近 7 行；点击展开至 400px 高；长按行可复制；顶部右下「导出诊断包」入口跳转。

## D.3 供应商凭证页

| 部件 | 规格 |
|---|---|
| 已配置行 | Key 显示为 `••••••••` 蒙版（**永不回显原文**）；右侧「已配置」绿胶囊 + 「删除」ghost 按钮 |
| OAuth 类 | `kimi-coding` 等显示 amber「OAuth」胶囊 + 「未配置」，desc 明示「订阅 OAuth 专用，不接受开放平台 key」 |
| 目录行 | 名称 + 认证类型（`API Key 认证` / `特有参数 · 资源名`）+ 状态胶囊 + 「配置」按钮 |
| 添加按钮 | 主按钮（B 橙底）→ 抽屉式表单：供应商选择 → Key 输入 → 可选 Base URL 覆盖 → 特有 env 字段 |

**交互逻辑**：
1. 配置流程：选择供应商 → 粘贴 Key（兼容 `export K=…` 剪贴板格式自动剥离）→ 写入 `pihome/auth.json` → 列表就地更新。
2. 删除 → 二次确认（明示「删除后需重新录入 Key」）→ 删除 auth.json 对应条目。
3. Base URL 覆盖 → 写 `models.json` 的 `providers.<id>.baseUrl`，内置模型保留仅改路由。
4. 特有参数（Azure 资源名 / Bedrock 区域 / Cloudflare Account+Gateway）以高级折叠区承载，默认收起。

## D.4 steer / followUp 弹窗

| 项 | 值 |
|---|---|
| 触发 | 流式生成中点击发送 / 回车发送时 |
| 容器 | max-width 520（手机 308），r16，遮罩 `rgba(0,0,0,.62)`（深色主题）/ `rgba(15,14,13,.5)`（浅色） |
| 选项卡 | r12，padding 12 13，间距 9；选中态：B 橙描边 + `--accent-soft` 底 / A 亮描边 + 灰底 |
| 单选钮 | 17×17 圆环 1.5px；选中填充主色 + 中心 8px 白点 |
| 推荐标记 | `推荐` 绿胶囊（A 用于 steer 选项） |
| 按钮 | 取消（ghost 高 36）/ 确认发送（主按钮高 36） |

**交互逻辑**：
1. 弹窗**不可点击遮罩关闭**（关键决策）；Esc 等价取消。
2. 选择结果写入 `streamingBehavior` 记忆，下次流式发送不再询问（可在设置「消息队列」组重置）。
3. `steer` = 同轮换口（打断当前生成）；`followUp` = 排队至本轮结束后执行。
4. 取消 → 输入内容保留在输入框，不丢失。

## D.5 会话管理页（长按菜单 + 删除确认）

| 部件 | 规格 |
|---|---|
| 会话行 `.sRowB` | padding 11 12 r11；左侧 34×34 首字方块（当前项橙底橙字）；名称衬线 13.5/600；meta 11 二级灰 |
| 当前项标记 | 左缘 3px 赤陶橙条 + 白卡 + 微影 |
| 搜索命中 | `<mark>` 高亮（`--accent-soft` 底 + `--accent-strong` 字）；右侧「N 条命中」amber 胶囊 |
| 上下文菜单 `.ctxMenu` | 宽 186，r12，6 项 + 分隔线 + 危险项；右侧 22 定位；点击外部关闭 |
| 确认弹窗 | max-width 420；标题衬线 16/700；正文含文件名 mono 内联 + 「操作不可撤销」红字加粗 |

**菜单项与 RPC 对应**：继续 `switch_session` / 重命名 `set_session_name` / 克隆 `clone` / 分叉 `fork` / 导出 HTML `export_html` / 删除（删 JSONL + 索引，二次确认）。

**交互顺序**：长按 → 菜单弹出 → 选中「删除」→ 菜单关闭 → 确认弹窗（两浮层不同时激活，渲染图用于示意层级）。

## D.6 工作区目录浏览器

| 区域 | 规格 |
|---|---|
| 权限提示条 `.guardA` | amber 底 + 描边，r10；右侧「前往授权」主按钮（直达 `MANAGE_EXTERNAL_STORAGE` 系统页） |
| 面包屑 `.crumbA` | mono 11，分隔符 `›` 三级灰，当前目录加粗；右侧显示「N 个会话在此目录」 |
| 操作排 `.fs-wsbar` | 主按钮「在当前目录新开会话」+ ghost「设为默认工作区」 |
| 最近工作区 `.recentA` | mono 10.5 chips，当前项绿描边；点击直达 |
| 文件行 `.fsRow` | padding 9 12 r9；文件夹/文件图标 17；名称 flex:1 省略；meta mono 10.5 右对齐（`目录 · 12 项` / `412 B`） |
| 选中行 | `--bg-bubble` 底（A） |

**交互逻辑**：
1. 文件夹单击 = 进入下一级；选中态与进入态分离（单击选中显示操作排，双击/点击箭头进入）。
2. 「在当前目录新开会话」→ `enter(path)`（GUI 与 `/cd` 共用同一入口）→ 种 session 文件 → `switch_session` 采用 `header.cwd` 重建 runtime → **PID 不变、零模型调用**。
3. 无权限时：仅列可读目录，进入受保护路径弹权限引导。
4. 长路径防护：面包屑可横向滚动，点击任意层级可直接跳转。

---

## D.7 第二批渲染图清单

| 文件 | 屏幕 | 视口 | 风格 |
|---|---|---|---|
| `A-settings-tablet.png` | 设置页 · 模型组 | 1280×854 | A 深色 |
| `A-engine-tablet.png` | 引擎页完整版 | 1280×854 | A 深色 |
| `A-settings-phone.png` | 设置页手机版 | 360×792 | A 深色 |
| `A-workspace-browser.png` | 工作区目录浏览器 | 1280×854 | A 深色 |
| `B-providers-tablet.png` | 供应商凭证页 | 1280×854 | B 暖色 |
| `B-steer-dialog-phone.png` | steer/followUp 弹窗 | 360×792 | A 深色（弹窗叠加于聊天） |
| `B-sessions-tablet-portrait.png` | 会话管理 + 长按菜单 + 删除确认 | 854×1280 | B 暖色 |

**累计交付**：15 张渲染图（第一批 8 + 第二批 7），覆盖 8 类界面 × 2 风格 × 3 视口。

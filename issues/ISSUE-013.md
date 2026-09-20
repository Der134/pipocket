# ISSUE-013 设置页：PRD §5 映射表 42 项逐项落地

## 做什么

把 P4 设置页从「8 工具开关 + 压缩」扩到 PRD §5 的 42 项映射（无空白项）。
机制按 B1 架构修正：〔settings〕= 写 pihome/settings.json；〔RPC〕= 引擎运行时即时生效；
〔启动参数〕= 新增引擎启动参数机制（App 侧 engine_args.json，EngineService.start 时读取注入）；
〔桥接代理〕类（pi install/update）本阶段只做说明占位，下阶段用内嵌 node 实现。

分组与落地方式（键名以 https://pi.dev/docs/latest/settings 为准）：

1. **模型**：defaultProvider/defaultModel（引擎运行时下拉 get_available_models，否则手输）、
   defaultThinkingLevel（off~max 下拉）、enabledModels（轮换范围，逗号分隔模式）、
   hideThinkingBlock（开关）、thinkingBudgets（minimal/low/medium/high 四档预算数字）
2. **工具**：defaultTools 8 开关（已有，保留）+ 排除工具说明（defaultTools 已覆盖，--exclude-tools 不做）
3. **会话**：sessionDir（文本）；--name 会话名初始（启动参数，engine_args.json）
4. **压缩与重试**：compaction.enabled（已有）/reserveTokens/keepRecentTokens；
   retry.enabled/maxRetries/baseDelayMs
5. **消息队列**：steeringMode / followUpMode（all / one-at-a-time 下拉，RPC 即时 + 持久化）
6. **扩展与技能**：enableSkillCommands（开关）；packages/extensions/skills/prompts/themes
   五类资源路径（每行一条，写数组）；安装/更新（桥接代理）→ 占位说明
7. **上下文与信任**：--no-context-files（启动参数开关）；defaultProjectTrust（ask/always/never，
   仅全局）；--approve/--no-approve 已在引擎页工作目录卡片（交叉引用）
8. **网络**：httpProxy（仅全局）、enableInstallTelemetry、enableAnalytics、
   --offline 离线模式（启动参数）、PI_SKIP_VERSION_CHECK（启动环境变量）
9. **Shell**：shellPath（默认内置 libbash.so，可改）、shellCommandPrefix、npmCommand（空格分隔→数组）
10. **图片**：images.autoResize、images.blockImages
11. **外观**：App 主题（已有）；pi theme（dark/light/自定义，注明仅桌面 TUI 生效）
12. **关于**：版本信息、TUI 专属项灰字说明（PRD #42）、检查更新占位说明

PRD §6 不可图形化项（OAuth 登录、TUI 外观键位等）在对应分组内灰字标注，不留空白。

## 验收标准

- [x] dart analyze 零问题
- [x] 12 个分组全部出现在设置页，PRD §5 表 42 行每行有归属（控件或灰字说明）
- [x] settings.json 各键写入后回读一致（设置页跨 tab 往返状态保持）
- [x] engine_args.json 机制：PI_SKIP_VERSION_CHECK 开关写入/回读/恢复全通（真机验证）
- [x] 真机构建安装回归（设置页 12 分组逐屏截图确认渲染）
- [ ] 引擎运行中改 steeringMode / followUpMode 即时生效（RPC ok）——机制与 set_auto_compaction 同路径，随下个引擎在线回归一并验证

## 被什么阻塞

无（ISSUE-019/020/021 已 PASS，SettingsManager/EngineService 拆分完成）。
桥接代理类（pi install/list/update、llama.cpp）依赖内嵌 node exec 方案，单开后续 issue。

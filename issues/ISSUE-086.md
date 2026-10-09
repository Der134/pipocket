# ISSUE-086 F6：Pi Packages 生态包**选型 + 安全评估**（含安装确认框安全提示）

> **状态**：✅ **已落地 + 真机验证（2026-10-09，v1.2.6 / 195；代码 HEAD `a2d2a26`）**。
> 闸门：`dart analyze` 0 / 逻辑测试 30/30 文件 / 单包构建 / **产物双次哈希 + zip 校验**（AGENTS §5.2）/ 平板覆盖安装（数据保留）。
> 真机：安装确认框逐字显示**四行安全提示**并改按钮为「我已了解，安装」；**点取消退出、未执行任何安装**
> （`packages` 仍 0 项、设备无残留 node 进程）。选型清单与判据落 `RESEARCH.md` **R17**（+ U14）。
> 证据 `_scratch/f6-verify-2026-10-09/README.md`；交付记录 `releases/VERSIONS-v1.2.6.md`。
> **定位**：功能书 §10.2:975-992（生态包热度前列；`pi.dev/packages` 共 **5,415** 个包）。
> **本项性质**：**选型与评估为主**（不预装任何第三方包），另修一条**最小护栏** —— 现安装确认框只写「将对 pi 执行 install <目标>」，
> 对「装进来的东西是什么、能干什么」零提示。
> **硬约束**：D12 零额外 token（本项零代码调用、评估不联网安装）；D16 明令不做四项（③ 多会话并行 → 直接排除多 agent 类包）；D8 隐私纪律（凭证不外传）；D21 UI 冻结（只加文案，不动结构）。

---

## 1. 装包机制与安全边界（FACT，全部回源 `_scratch/pi-dist-inspect-2026-10-09/`）

| 事实 | 出处 |
|---|---|
| 来源前缀：`npm:` / `git:` / `https:` / `ssh:` / `./` 本地路径（**必须带前缀**，裸名会被当相对路径） | MEMORY §4；`core/package-manager.js` `parseSource` |
| **用户级落点 = `<agentDir>/npm`**（App 里即 **pihome/npm**，私有目录）；项目级 = `<cwd>/.pi/npm` | `core/package-manager.js:1730-1741`（`getNpmInstallRoot`） |
| npm 调用形如 `npm install <spec> --prefix <installRoot> --legacy-peer-deps` —— **没有 `--ignore-scripts`** ⇒ **依赖包的 `preinstall/install/postinstall` 生命周期脚本会被执行**（安装即代码执行，甚至在 pi 加载扩展之前） | `core/package-manager.js:1525`（`getNpmInstallArgs` 的 npm 分支） |
| 扩展**在 pi 进程内**加载（注释原文：*"Extension packages run inside pi and resolve pi APIs through loader aliases/virtual modules"*）⇒ 与引擎同权限：可读写 pihome（**含 `auth.json` 凭证**）、联网、调 bash/文件工具、改写会话 | `core/package-manager.js:1506-1509` |
| 包内容类型 = `extensions` / `skills` / `prompts` / `themes`（前两者可执行/可注入提示词；后两者是数据） | `core/package-manager.js:71`（`RESOURCE_TYPES`） |
| 沙盒现实：引擎**无 git** ⇒ `git:`/`https:`/`ssh:` 来源不可用；npm 可用（App 内置 npm，O8）；无 LSP server、无外部 CLI | MEMORY §4；ISSUE-047/048；ISSUE-078 |
| 现 App 通道：设置页「安装扩展 / 技能包」→ **原样回显确认**（ISSUE-066/O10）→ `pi install <target>`；结果只流式显示原始 stdout/stderr（**App 不判成败**，由用户读原文） | `settings_page.dart:463-523`、`:445-461` |

**风险归纳（FACT 支撑，非推测）**：装一个第三方包 = ① 可能立刻执行它的安装脚本；② 之后在引擎进程内获得与引擎同级的文件/网络/工具能力，
而 pihome 里有用户的 **API 凭证**与全部会话数据。**没有任何签名/来源校验**（npm 生态常规）；App 侧当前**零提示**。

## 2. 【做什么】

1. **选型结论（本项交付物之一）**：给出「装 / 不装 / 待评」清单与判据（见 §3），结论落在 `RESEARCH.md` 与本文档；
   **本批不预装任何第三方包**（理由：D12/D16 约束 + 移动端收益未证 + 凭证共处一室）。
2. **最小护栏（唯一代码改动）**：安装确认对话框加**安全提示**（安装即代码、脚本会执行、能读写私有目录与凭证、建议优先
   **skills/prompts 类数据包**、扩展需逐个人工评估）+「我已了解，继续安装」按钮文案；**不改**输入框与后续流程。
3. **文档与闸门**：本文件 + INDEX、`RESEARCH.md`（选型节）、`MEMORY.md`（一行结论）、`TODO.md` §7.1、`CHANGELOG.md`、交付记录；
   analyze 0 + 逻辑测试全绿 + 单包构建 + 真机（对话框提示可见）+ 产物三项复核。

## 3. 选型清单与判据（功能书 §10.2 热度前列 × 本项目约束）

**判据（每条都要能回答）**：① 能力是否是**本项目/移动端**的真实缺口？② 是**数据包**（skills/prompts，零执行）还是**代码包**（extension）？
③ 是否**零/低 token 增量**（D12）？④ 是否触碰 **D16 四项**？⑤ 是否依赖沙盒**不具备**的东西（git / 外部 CLI / LSP server / 桌面浏览器）？

| 包 | 类型 | 本项目判定 |
|---|---|---|
| `pi-mcp-adapter` / `pi-mcp-extension` | extension | **不装**：内置 MCP 已有（ISSUE-080/082），且前者会**整体接管**内置实现（功能书 §6.2:605）⇒ 重复 + 换实现面 |
| `billion-context` | package | **不装**：pi 已内置 compaction（App 有 compact 统计/回执）；换压缩策略会动摇 token/成本口径 |
| `pi-subagents` | package | **不装**：D16 ③ 明令不做多会话并行 / 多 agent |
| `@langfuse/pi-observability-plugin` | extension | **不装**：要把 prompt/turn/tool 追踪发到第三方服务 ⇒ 与 D8 隐私纪律冲突 |
| `pi-lens` | extension | **不装**：能力依赖 LSP/linter/formatter 二进制，沙盒**不具备** |
| `pi-claude-bridge` | extension | **不装**：需外部 Claude Code CLI |
| `pi-powerline-footer` | extension | **不装**：TUI 状态栏，**RPC 宿主无意义**（同 themes 的 UNKNOWN 家族） |
| `pi-background-tasks` | extension | **不装**：常驻后台任务，与 D16 ③ 精神冲突且移动端省电/保活代价高 |
| `pi-web-access` | extension | **待评（不预装）**：移动端确实缺「网页/PDF 抓取」，但要联网 + 大文件面；需先定「谁来付网络与体积成本」 |
| `@juicesharp/rpiv-ask-user-question` | extension | **待评（不预装）**：结构化问卷对手机有价值，但**必须先验证扩展 UI 通道**（App `extension_ui` 只承诺 `setTitle/setStatus/setWidget`） |
| `@juicesharp/rpiv-todo` | extension | **待评**：其 live overlay 是 TUI 形态 ⇒ 对 RPC 宿主是否可见 = **UNKNOWN**（无证据不预装） |
| `bigpowers` / `@dietrichgebert/ponytail` | skill | **可作范例**：**数据包**（提示词方法论），无执行风险 —— 这正是「优先 skills、慎 extension」原则的样板 |

## 4. 【验收标准】

- [x] 安装确认框显示安全提示（含：安装即代码 / npm 脚本会执行 / 能读写私有目录含凭证 / 优先数据包），
      且**不改**输入框语义与后续 `pi install` 流程
- [x] 真机：安装对话框截图可读到该提示（取消即退出，**未改动任何配置**）
- [x] 选型清单与判据写入 `RESEARCH.md`（**R17**）+ 本文件；**结论=本批不预装第三方包**（与 D12/D16 一致）
- [x] `dart analyze` 0；逻辑测试全绿；单包构建 + 覆盖 `releases/` + 平板装机 + 截图非白 > 0；
      产物三项复核（releases/镜像/设备 `base.apk` 哈希一致 + zip 校验）

> 未勾选项：无。**未验证项**见 §5（待评三项可用性 / 未做真实安装与卸载演练 / 手机侧装机）——**不计入 PASS**。

## 5. 未知 / 残余

- [ ] 「待评」两项（`pi-web-access` / `rpiv-ask-user-question`）的**实际可用性未验证**：需要一次真实安装 + 网络，且会引入代码面
      ⇒ 若要推进，先各自立项（含卸载路径与回归）。
- [ ] npm registry 侧无签名/来源校验是**上游生态事实**，本项只能在 App 侧做提示，**不能**声称已「防住」供应链攻击。
- [ ] `pi install` 成功/失败的**结构化判定**未做（App 只显示原文；MEMORY 记「pi 参数错误时退出码仍是 0」⇒ 判据必须是输出文本）。

## 6. 证据

- 机制回源：`core/package-manager.js:71,1506-1525,1730-1741`（落点 / npm 参数无 `--ignore-scripts` / 扩展在进程内加载）；
  功能书 §10.2:975-992、§6.2:605。
- App 侧：`app/lib/settings_page.dart:445-461`（流式原文、不判成败）、`:463-523`（安装/移除对话框、原样回显确认）。
- 沙盒限制：MEMORY §4（无 git）、ISSUE-047/048、ISSUE-078（内置 npm）。

# ISSUE-049 archify skill 真机安装实测（PASS）+ 发现「bash 环境无 node」gap

## 【做什么】

用户指定安装两个仓库（ISSUE-047 记录）：
- `github.com/tt-a1i/archify` —— 本 issue：**通过 skill 路径机制成功安装并实测**
- `github.com/p-e-w/heretic` —— **判定不可行**（Python 3.10 + PyTorch + RTX 级 GPU，
  一次 20~30 分钟；平板永远跑不了，非本 App 能支持的范围）

## archify 安装路径（绕开 git 的正确姿势）

`pi install git:…` 不可用（ISSUE-047/048），但 **archify 本来就是 Agent Skill**，
pi 原生支持 `settings.json` 的 `skills` 数组直接指路径。实测步骤：

1. 本机 `git clone --depth 1 --filter=blob:none --sparse` + `sparse-checkout set archify`
   只取 skill 子目录（219 文件 / 8.3MB，含 renderers/schemas/examples）；
2. `adb push` 到 `/sdcard/pipocket-skills/archify`；
3. 设置页「扩展与技能 → skills（本地技能路径）」填入该路径 → 保存；
4. 重启引擎。

## 真机验收结果（小米平板 25053RP5CC，2026-09-22）

| 验证项 | 结果 |
|---|---|
| skill 被 pi 加载 | 问模型"列出你 system prompt 里的 skill 名" → 回答 **archify** 并复述其 description ✅ `_scratch/tab_resume6.png` |
| 模型读取 SKILL.md 并按流程执行 | 模型读了 SKILL.md + schemas + examples，遵循「先写 candidate、再 validate」流程 ✅ |
| 产物 JSON IR 质量 | 手写的 `browser-api-postgres.architecture.json`（3 组件/2 连接/3 卡片）经**官方 `validate --quality showcase`：9/9 checks 全过、0 errors、0 warnings**（本机 node 验证，免费）✅ |
| 官方 deliver | 本机 node 跑通：797KB 交互 HTML（spec sha256 `ba1754c0…`，artifact sha256 `2a143db4…`）✅ |
| 设备侧工具链 | ❌ **跑不了** —— bash 环境里没有 `node`（模型实测 `node: command not found`），validate/deliver/visual-check 在设备上不可用 |
| 模型诚实性 | 模型如实报告"无 deterministic receipt、未做浏览器视觉验证"，并按 SKILL.md 的 fallback 手写 SVG/HTML（12.8KB）✅ |

产物路径（设备）：`/storage/emulated/0/pi agent/workspace/browser-api-postgres.{html,architecture.json}`
本机对照：`_scratch/archify-out.json`、`_scratch/archify-official.html`。

## 新发现的 gap：bash 工具环境里没有 node

**现象**：pi 的 bash 工具（shellPath → `libbash.so`）里 `node` 不可用。
node 真身在 `nativeLibraryDir/libnode.so`（jniLibs 落盘），既不在 PATH 里，
也没有 `node` 这个名字——引擎自己是用绝对路径 exec 的，但模型在 bash 里
只会敲 `node`。

**影响**：任何依赖 node 的 skill 工具链（archify 的 renderer/validator、
其它 pi skill 的脚本）在设备上都跑不了，只能走纯 LLM fallback。

**修法思路（未实施，待拍板）**：**BASH_ENV 注入**——
非交互 bash 启动时会 source `$BASH_ENV` 指向的文件。App 可在启动引擎时：
1. 在私有目录写一个**纯数据**脚本（无需 +x，只被 source，不受 SELinux exec 限制）：
   ```sh
   node() { exec "$NATIVE_DIR/libnode.so" "$@"; }
   ```
2. env 传 `BASH_ENV=<该文件>` + `NATIVE_DIR=<nativeLibraryDir>`。
这样 bash 工具里 `node script.mjs` 即可用。风险点：pi 的 bash 工具是否真的
走非交互 bash（需实测）；`node()` 函数与 `which node` 的兼容性（函数不在 PATH，
`which` 找不到，但直接调用可以）。

> ✅ **已实施并真机实测通过（2026-09-28 phase-80，v1.1.4）**——上述思路基本照做，
> 两处按实测修正：
> 1. **`exec` 改成不带 exec 的转发**（`node() { "$PIPOCKET_NODE_BIN" "$@"; }`）：
>    用 `exec` 的话，同一个 bash 会话里第二次调用 `node` 就没机会了（第一次就把 shell 换掉了）。
> 2. **不要 `which`/PATH 垫片**：确认了 App 私有目录文件会被 SELinux 拒 exec（ISSUE-048 教训），
>    所以只走「source 进来的函数」这条路，PATH 里不放任何东西。
>
> 落地（`engine_service.dart`）：启动引擎时写 `<support>/bash_env.sh`，env 注入
> `BASH_ENV` + `PIPOCKET_NODE_BIN=<nativeLibraryDir>/libnode.so`。前置疑问也顺带查实：
> pi 的 bash 工具是 `spawn(shell, ['-c', cmd], {env: {...process.env, PATH}})`（`utils/shell.js`
> 的 `getShellEnv` + `tools/bash.js`），**`bash -c` 正是非交互 shell**，所以 BASH_ENV 会被 source。
>
> 真机判据：模型在 bash 工具里跑 `node -v` → **`v26.4.0`**（修复前 `node: command not found`）。
> **已知边界（如实）**：只对 bash（含嵌套 bash）生效；`sh -c node …` 或 Python `subprocess`
> 直接 `execve("node")` 仍找不到；`npm`/`npx` 仍不可用（见 O8，npm JS 未入资产）；
> `which node` 会说找不到（函数不在 PATH 上）。


**为什么这次没顺手修**：ISSUE-048 刚吃了"想当然"的亏（wrapper 脚本 exec 被
SELinux 拒），BASH_ENV 同样是"看起来能行"的方案，必须真机实测 + 单元测试，
不宜在验收任务里夹带。

## 【验收标准 checkbox】

- [x] skill 加载链路真机验证（system prompt 可见 + 模型可读 SKILL.md）
- [x] 产物 JSON 经官方 showcase 校验 9/9 全过（0 errors / 0 warnings）
- [x] 官方 deliver 跑通（本机对照）
- [x] 设备侧 node 缺失如实记录，含可执行的修法思路
- [x] 设备恢复：输入法已切回讯飞；skill 与产物保留（用户配的 skills 路径不动）

## 【被什么阻塞】

无（安装验证完成；「bash 无 node」是独立改进项，见上）。

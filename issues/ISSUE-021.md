# ISSUE-021 — 内置 bash 工具链（shellPath 指向 jniLibs bash）

> 状态：**PASS（真机工具调用闭环）** ｜ 2026-09-20 ｜ 前置：ISSUE-019
>
> ⚠️ **2026-09-22 更正（ISSUE-044）**：本 issue 的"PASS"是**误判**。
> 当时验收看的是模型自己回复的 "Output: hello-pocket-99"，而 UI 侧根本没有
> 工具输出可看（工具卡回填条件写错，实时输出从不上屏）——实际 bash 因
> `libbash.so` 需要的 `libiconv.so` 被错命名成 `libiconv.so.2` 而**一直链接失败**。
> 已在 ISSUE-044 修复（资产改名 + assetVersion 3 + 工具卡按 id 回填输出 +
> `tools/check-engine-libs.dart` 守护）。

## 【做什么】

让 pi 的 bash 工具在 App 沙盒内真正可用：内置 bash 5.3.15（Termux ARM64 版）及其
6 个动态库依赖，启动时把 shellPath 注入 settings.json。

## 【验收标准】

- [x] 模型发起 bash 工具调用 → libbash.so 执行 → 输出回传模型 → 回复上屏
- [x] 真机验证提示词 "Use your bash tool to run: echo hello-pocket-99" → 回复 "Output: \`hello-pocket-99\`"
- [x] shellPath 随每次引擎启动刷新（安装路径哈希段随构建变化，旧路径必须失效重建）
- [x] 用户自定义 shellPath（非 libbash 结尾）不被覆盖

## 【被什么阻塞】

ISSUE-019（已完成）。

## 实现要点与踩坑

| 项 | 说明 |
|----|------|
| 来源 | Termux `bash_5.3.15` + libandroid-support/libiconv/readline/ncurses（bash 链合计 ~3MB） |
| 布署 | bash → `jniLibs/arm64-v8a/libbash.so`（可执行区）；6 个库 → `assets/engine/` → 启动时解压进 node_libs（LD_LIBRARY_PATH 已指向） |
| 库名 | 链接器按 DT_NEEDED 精确名加载（libtinfo.so.6 等），symlink 用真身拷贝补齐；termux 将 tinfo 并入 ncursesw，直接拷贝即可 |
| 坑1 | settings.json 里残留旧安装的 shellPath 绝对路径（哈希段 `~~…==` 随重装变化）→ 启动时强制刷新为当前 nativeLibraryDir |
| 坑2 | 依赖库解压此前只挂在自检按钮上 → 移入 EngineService.start（幂等） |
| PATH | bash 子命令（ls/grep 等）用系统 toybox（/system/bin），无需自带 coreutils |

## 已知限制

- pi 的 `grep`/`find` 内置工具依赖其自带 rg/fd 二进制（Windows 版不适用 ARM64）→ 已在裁剪中剔除；
  bash 内可用 toybox grep/find 替代。若需原生 rg：Termux ripgrep 包 → 同样 jniLibs 方案（后续按需）。
- 无 TUI 交互类命令（如 vim）的体验保证；长交互命令建议模型避免。

# ISSUE-047 `pi install` 的 git 系列来源全灭（沙盒无 git）+ UI 文案误导

## 【做什么】

用户要求实测安装 `github.com/tt-a1i/archify` 与 `github.com/p-e-w/heretic`。
真机（小米平板 25053RP5CC，phase-46 包）三次实测，**全部死在同一行**：

```
> pi install git:github.com/tt-a1i/archify
Installing git:github.com/tt-a1i/archify...
[stderr] Error: spawn git EACCES
(退出码 1, 耗时 0s)
```

| # | 安装源 | 结果 |
|---|---|---|
| 1 | `git:github.com/tt-a1i/archify` | `spawn git EACCES`，exit 1 ✅ `_scratch/tab_plug8.png` |
| 2 | `git:github.com/p-e-w/heretic` | 同上 ✅ `_scratch/tab_plug10.png` |
| 3 | `https://github.com/tt-a1i/archify`（文档称 raw URL 可用） | 同上 ✅ `_scratch/tab_plug17.png` |
| 4 | 事后 `pi list` | `No packages installed.`，设备干净 ✅ `_scratch/tab_plug19.png` |

根因：沙盒里没有可用的 `git` 二进制（`spawn git` 直接 EACCES）。
`git:` / `https://` /（同理）`ssh://` / `git@` 全走 git clone，**在当前 App 里永不可用**。

## 连带发现（比安装失败更重要）

1. **UI 文案误导**：安装对话框 helperText 与设置页说明行都写着"支持 git 仓库"，
   用户照着填必然撞墙，且报错 `spawn git EACCES` 对普通用户毫无指导意义。
2. **这两个仓库本来就不是 pi 包**，即使 git 可用也注册不出东西：
   - archify：给 Cursor/Claude Code/Codex/OpenCode 用的 Agent Skill
     （`archify/SKILL.md`，69.5k ⭐），无 `package.json`（`pi` manifest），
     根目录也无 `skills/`/`extensions/` 约定目录；
   - heretic：Python 程序（`pyproject.toml`），跑一次要 Python 3.10 + PyTorch +
     RTX 级显卡 20~30 分钟，平板上不可能运行（另：AGPL-3.0）。

## 出路（未定，需决策）

- A. 引擎资产里补 `git`（Termux git + perl 依赖，包体/体积代价大）；
- B. 改 UI 文案：明确只有 `npm:` 与 `./local/path` 可用（零成本，立刻止损误导）；
- C. App 内实现 zipball 回退：node 抓
  `https://github.com/user/repo/archive/refs/heads/main.zip` → 解压到沙盒 →
  走本来就支持的 `./local/path` 安装（不依赖 git，改动中等）。

## 【验收标准 checkbox】

- [x] 三种 git 系列写法真机实测，失败模式一致（`spawn git EACCES` / exit 1 / 0s）
- [x] 事后 `pi list` 确认无残留；输入法已恢复讯飞（验证期间临时切过无联想键盘）
- [ ] 出路 A/B/C 三选一（本 issue 只记录，不修）

## 【被什么阻塞】

无（记录类 issue；修法待定）。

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

## 出路（结论已定，2026-09-22 收尾）

- A. 引擎资产里补 `git` —— 用户拍板实施，**实测 NO-GO 并全量回滚**（见 ISSUE-048：
  真二进制进不了 jniLibs 确切名、私有目录 wrapper 被 SELinux 拒 exec）；
- B. 改 UI 文案 —— **已落地**（`settings_page.dart` 只列 `npm:` 与 `./local/path`，
  设置页说明行同步如实化）；
- C. App 内 zipball 回退 —— 未实施，仍是 git 类来源的长期正解（另开 issue 时再做）；
- **D.（实际解决路径）Agent Skill 类仓库不必走 `pi install`**：pi 原生支持
  `settings.json` 的 `skills` 数组指本地路径。archify 已用此法真机安装成功
  （见 ISSUE-049），用户目标达成。

## 【验收标准 checkbox】

- [x] 三种 git 系列写法真机实测，失败模式一致（`spawn git EACCES` / exit 1 / 0s）
- [x] 事后 `pi list` 确认无残留；输入法已恢复讯飞（验证期间临时切过无联想键盘）
- [x] 出路 A 实测 NO-GO（ISSUE-048）；B 已落地；archify 经 D 路径安装成功（ISSUE-049）

## 【被什么阻塞】

无（记录类 issue；修法待定）。

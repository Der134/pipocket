# ISSUE-066 装包后 `packages` 计数不刷新（A4）+ 装包目标不回显（O10）——phase-80 修复

> **状态**：✅ 已修复并真机验证（2026-09-28 平板 25053RP5CC **v1.1.4/116**；
> 2026-09-28 手机 OPPO PMA110 **v1.1.5/117** 360dp 复验 PASS）。
> **背景**：`app/lib/settings_page.dart` 有 3 处注释引用 ISSUE-066，仓库里一直没有这个文件——
> 本文按 `docs/progress.md` 的 phase-80 段补记，供追溯。
> **归属**：O10 的风险（粘贴/输入法联想灌进 target）早在 2026-09-23 真机实测中被记录
> （`acceptance.md` §6 O10），对话框文案的如实化由 phase-77（ISSUE-064 C1）先行修改；
> A4（计数不刷新）是 **phase-80 平板实施时真机复现并坐实根因**。两条都在 phase-80 收口。

## A4：装包后 `packages（npm/git 包）` 计数不刷新

### 现象与根因（phase-80 平板真机坐实）

- 复现：`pi install pipocket-pkg-probe`（本地包）→ CLI 回 `Installed`（退出码 0），
  但设置页 `packages` 行**仍写「0 项」**。
- 判别实验（关键）：**不离开页面**看是「0 项」 → 切一次 Tab（触发 phase-76 的 `activeTab → _reload`）再回来看
  → **立刻变「1 项」**，`pi list` 也列出该包。⇒ 根因是「**CLI 跑完不重读设置**」，**不是读错键**。
- 源码佐证：pi 的 `package-manager.js:636/645/662` 走 `settingsManager.setPackages(...)`，
  写的正是 App 读的 `settings.json.packages`。

### 修复（`:367-390`）

`_runCli()` 跑完追加一次 `await _reload();`（`:388`），让 install/remove 之后的计数行留在同一页面即可刷新。

## O10：装包对话框输入法污染防护（执行前原样回显 target）

- 风险：输入框是单行、只显示尾部，粘贴或输入法联想灌进来的内容用户未必看得见
  （2026-09-23 真机被搜狗把剪贴板补进了行首）。
- 修复：`_cliInstall()` 在真正执行 CLI 前新增「确认安装目标」`AlertDialog`，把**最终 target 原样回显**
  （`将对 pi 执行：\n\ninstall <target>`，`:427-446`），可取消；顺带把输入框 hint 改为 `./local/path`
  并注明 `npm:` 不可用（`:403-413`，ISSUE-064 C1）。

## 真机验收

### 平板（phase-80，v1.1.4，Xiaomi 25053RP5CC）

- A4：修后**同一页面内** `pi remove` → 行 0 项；`pi install` → 行 1 项；`pi list` 一致 ✅
- O10：确认框与回显文案正确，确认后正常走 `pi install` ✅

### 手机 360dp 复验（phase-81，v1.1.5/117，OPPO PMA110，零 token）

| 项 | 结果 | 证据（`_scratch/ph/`） |
|---|---|---|
| A4：装包后**不离开设置页**计数行刷新 | **PASS**：目标 `./probe/pipocket-pkg-probe`，`pi install` 确认后**第 1 次轮询（≤2s）**行即变 `1 项`，全程没有离开设置页 | 装前 `ph34_m7_install_input_dialog.*`；装后 `ph37_m6_after_install.png/.xml` |
| A4：`pi remove` 后回 0 项 | **PASS**：`pi remove ./probe/pipocket-pkg-probe` → 回执 `Removed`，行回 `0 项`；`pi list` → `No packages installed.` | `ph44_cli_remove.png/.xml`、`ph44_cli_list.png/.xml`、`ph45_m6_packages_back_to_zero.png/.xml` |
| O10：360dp 下确认框文案完整 + target 原样回显 + 可取消 | **PASS**：标题 `确认安装目标`；正文 `将对 pi 执行：\n\ninstall ./probe/pipocket-pkg-probe`，**与输入逐字符相等**（脚本比对 True）；按钮 `取消`/`确认安装` 完整可见；点取消后 packages 行仍 `0 项`、CLI 面板无执行痕迹 | `ph35_m7_confirm_dialog.png/.xml`、`ph36_m7_after_cancel.png` |

## 边界与未验证（如实）

1. **`pi remove <裸包名>` 报 `No matching package` 不是 App 缺陷**：pi 把包登记为**规范化路径**
   （`pi list` 原文 `../../../../../../storage/emulated/0/pi agent/workspace/probe/pipocket-pkg-probe`），
   裸名匹配不上 → 用同一条 target 串即可移除。**但**设置页「移除」输入框的 hint 是「已安装包名」
   （`settings_page.dart:458-462`），与 pi 实际键口径不一致 → 已记入 phase-81 残余待办。
2. **「helper 里不再出现 `npm:@foo/bar`」在手机侧未做逐字断言**（phase-81）：M7 只判了对话框文案完整、
   target 回显、可取消；输入框截图 `ph34_m7_install_input_dialog.png` 可见 hint/helper，但**没有做文本比对**
   → 记为未验证（该断言的代码依据是 `settings_page.dart:403-413`）。
3. 手机侧**未**验证 `pi install` 的 git/https/npm 系列来源（**已判死**：`spawn git EACCES` / `spawn npm ENOENT`，
   见 `docs/acceptance.md` §5），本轮也**未**新做 npm 相关实验。

## 验收闸门

- v1.1.4（phase-80）：`dart analyze` 零问题；`run-logic-tests.ps1` 18/18；`check-engine-libs.dart` 22 ELF。
- v1.1.5（phase-81 复验）：三项闸门同口径通过（`_scratch/ph/ph60_dart_analyze.txt` / `ph62_logic_tests.txt` /
  `ph63_engine_libs.txt`）。

## 关联

- `docs/progress.md` phase-80 段、phase-81 段（M6/M7）
- `docs/acceptance.md` §5「`pi install` 的四种来源」「packages 计数不刷新」、§6 O9/O10
- ISSUE-064 C1（对话框文案如实化）；ISSUE-047/048（git 系列判死）、O8（npm 未接）

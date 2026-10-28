# PiPocket 交付版本清单 — v1.4.2 (251)

> 生成：2026-10-20。**状态：双端已装 release** —— 平板 2026-10-20 15:00:55、手机 2026-10-21 02:10:31（均覆盖安装、数据保留）。
> 前置交付 v1.4.1 / 250；本版为 **SAF 上架合规 + 中止保留半截回复** 的功能版。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.4.2 / 251** |
| release APK | `pipocket-v1.4.2-arm64-release.apk` · **77,846,722 B** |
| release APK sha256 | `50086eaa9a79cccac7ba845676965646d397d1ef65829889d051276a617aa306` |
| release AAB（商店用） | `pipocket-v1.4.2-arm64-release.aab` · **123,818,556 B** |
| release AAB sha256 | `f8b63a580f24c162caa17623d940aef7c8fc58f1e0090e5bdce22a99efa4901a` |
| zip 完整性 | APK / AAB 均 `zipfile.testzip()` = None |
| debug 产物 | `F:\workspace\pipocket-rel-build\pipocket-v1.4.2-arm64-debug.apk` · **122,306,570 B** |
| debug sha256 | `8f640108b93bd84882c533e6a2b1a2562ee50c73e85f357da5f77ad91baa4d97` |
| 核心 ABI | `lib/arm64-v8a/{libflutter,libnode,libbash,libapp}.so` |
| 引擎 | **assetVersion 12 / pi 1.3.0 / Node 26.4.0** |
| 闸门 | `dart analyze` **0**；逻辑测试 **54/54** |
| 装机 | 平板 **release 1.4.2/251**（`firstInstallTime` 未变 ⇒ 数据保留）；手机 **release 1.4.2/251**（2026-10-21 02:10:31，`firstInstallTime` 未变，回拉 `base.apk` 同哈希） |

## 2. 本批变更（相对 v1.4.1 / 250）

1. **SAF 上架合规（存储）**：工作区根改为 App 专属外部目录
   `/storage/emulated/0/Android/data/com.pipocket.pipoc/files`（免存储权限）；
   系统目录经「更换工作区… → 导入系统目录」走 `ACTION_OPEN_DOCUMENT_TREE` + `DocumentsContract`
   递归拷贝到 `files/imported/<name>`（**一次性、单向、不双向同步**，上限 5000 文件）。
   旧 `/sdcard` 工作区启动时校验：可用则沿用，不可用则回退 App 目录并留提示（`workspace.legacy`）。
2. **导出统一走系统「另存为」**：诊断包、会话 HTML、引擎 HTML 全部改为
   `ACTION_CREATE_DOCUMENT`（`saveFileViaSaf`），不再直接写入 App 目录。
   本轮补上最后一条遗漏路径：引擎页「引擎日志」卡 → `_exportDiagnostics` 与诊断包按钮统一。
3. **中止后「半截内容 + 提示」并存（重启后也不丢）**：实时 `message_end` 改为保留终稿里的半截 content
   （失败且 content 为空时用被移除消息的正文兜底）并追加中止提示；`ChatReducer.absorbMessage` 新增
   `notifyFailure` 参数，历史回放（`get_entries`）按 `errorMessage` / `stopReason in {error, aborted}`
   重建同一条提示。修复前：实时只留提示、重启后只剩半截回复。
4. **A26 工具卡无障碍语义（回源 + 真机）**：`PiToolCallCard` 语义标签
   `工具 <tool>，<运行中/已中止/执行失败/执行成功>[, 耗时]`；平板历史回放真机 dump 命中
   `工具 bash，执行失败\nCommand aborted`（`_scratch/saf-2026-10-20/46-toolcard.xml`；`51-toolcard.*` 为同批复取样）。
5. **测试**：`a8_saf_import_test` 增 4 条导出路径断言；`chat_reducer_test` 增历史回放中止用例（4 断言）。

## 3. 验证

### 3.1 本地闸门与产物
- `pipocket/app`：`dart analyze` = `No issues found!`（2026-10-20）。
- `pipocket/tools/run-logic-tests.ps1` = **54/54 全部通过**（末行控制台乱码仅编码问题，文件均 PASS）。
- APK `AndroidManifest.xml`（UTF-16LE）含 `1.4.2`；`libapp.so` 含 `v1.4.2`；
  `assets/.../engine_manifest.json` = `{"assetVersion": 12, "piVersion": "1.3.0"}`。
- 无源码/资产晚于 release APK（构建前镜像 `robocopy /MIR` 同步；`lib/` 与工作树一致）。

### 3.2 平板（`02888C1205441540`）
- 先装 debug（14:33:25，含两处修复）做真机复验；再装 release（15:00:55）：
  `versionName=1.4.2 / versionCode=251`，`firstInstallTime=2026-09-26 12:41:19` **未变** ⇒ 数据保留；
  release 无 `DEBUGGABLE`（符合商店包）。
- **三处哈希一致**：`releases/` ↔ 构建镜像 ↔ 设备 `pm path` 回拉 `base.apk`
  = `50086eaa…a306`。
- 引擎：`引擎运行中` / pi 1.3.0 / assetVersion 12 / Node 26.4.0；工作区 =
  `/storage/emulated/0/Android/data/com.pipocket.pipoc/files`，`workspace.legacy` 提示已通过
  App 内「更换工作区 → 在当前目录新开会话」清除（同一路径，引擎 PID 不变）。
- **中止复验（debug + release 各一次，零新增模型调用）**：重启后打开 14:14 的会话，
  半截文本（结尾 `Or write a tighter`）+ `已中止 / 已按你的要求中止…/ 原始错误：Request was aborted`
  同时存在（`shots/58-bottom.png`、`shots/71-release-mid.png`）。
- **导出「另存为」（debug）**：
  ① 诊断包：系统选择器出现 ⇒ 保存 ⇒ 文件 26,476 B，落在所选目录；`sk-` / `Bearer` 命中 **0**；
  ② 聊天 HTML：系统选择器出现 ⇒ 保存 ⇒ 345,010 B；均由系统返回 `已保存到你选择的位置`。
- **release 复验（2026-10-21，FACT）**：引擎页「导出诊断包」⇒ 系统「另存为」（默认 Downloads）⇒ 保存成功，
  文件 **27,936 B**，`sk-` / `Bearer` 命中 **0**；测试文件已从设备删除（复读 `none`）。
- **A26**：历史工具卡语义节点 `工具 bash，执行失败\nCommand aborted`（`51-toolcard.xml`）。
- **主题是否影响聊天引擎（本批前序任务）**：结论 = 不影响；切换主题不改引擎进程/会话/RPC，
  真机只在 UI 层重绘（证据 `_scratch/theme-engine-2026-10-20/`）。

### 3.2b 手机（`3B1647011PA00000`，2026-10-21 补装）
- `install -r` 覆盖装 **1.4.2 / 251**（`lastUpdateTime=2026-10-21 02:10:31`，`firstInstallTime=2026-09-26 14:27:43` 未变 ⇒ 数据保留）；
  设备回拉 `base.apk` sha256 = `50086eaa…a306`，与 `releases/` 一致。
- 启动后 **引擎运行中**（pi 1.3.0 / assetVersion 12 / Node 26.4.0 / 本次花费 `$0.00`），无崩溃；
  工作区 = `/storage/emulated/0/Android/data/com.pipocket.pipoc/files`。截图 `shots/110–114-phone-*.png`。
- **遗留（设计内）**：引擎页显示「旧工作区已不可用：`/storage/emulated/0/pi agent/workspace`…」黄条；
  未替用户清除（是否导入旧目录/重选工作区由用户决定）。
- **未做**：手机端中止重启复验、工具运行期语义树（避免新增模型调用）。

### 3.3 测试残留清理
- 删除 `/sdcard/saf-probe-import`、`/sdcard/saf-probe-impor2t`、`/sdcard/Download/saf-probe-2026-10-20`、
  Termux `saf-probe-2026-10-20/`、`/sdcard/u.xml`、`/sdcard/ui.xml`、
  `Download/dlonly.jsonl`、`Download/defonly.jsonl`（10-10 探针夹具）。
- 删除 pihome 下 4 个测试会话目录（`…imported-saf-import-test--`、`…imported-saf-probe-2026-10-20--`、
  `…-Download--`、`…data-data-…--`）；重启后会话列表复读 = 测试会话消失。
- 工作区已回 App 目录；引擎页无「旧工作区」黄条。

## 4. 已知限制 / 未做（如实登记）

- **SAF 是「一次性拷贝」，不是双向同步**：导入后原目录变化不会回传；需要重新导入。
- **DocumentsUI 限制（HyperOS 3.0 / Android 16 实测）**：内部存储根与其下文件夹在选择目录时
  显示「无法使用此文件夹 / 为保护您的隐私，请选择其他文件夹」；Termux 等 provider 可选。
  ⇒ 用户无法通过系统选择器直接授权 `/sdcard/Download` 作为工作区（App 侧无绕过）。
- **导入上限 5000 文件**（UI 已明示）；超大会话/目录未做性能压测。
- **商店上架未完成**（非代码）：Play Console 的 FGS `specialUse` 声明 + 演示视频、Data safety、
  内容分级、商店图文与隐私政策 URL 均未提交。
- **AAB 构建警告**：Flutter 报 `Release app bundle failed to strip debug symbols from native libraries`；
  AAB 已生成且 zip 校验通过。**本地复核（2026-10-20）**：AAB 与 APK 内 6 个 arm64 `.so` **字节数逐一相同**，
  `libapp/libflutter/libbash` 等均无 `.debug_info` / `.symtab`（`libnode.so` 仅字符串命中，同一文件在 APK 中也一样）
  ⇒ 未见符号膨胀；但构建日志的 strip 失败原因仍未定位 ⇒ **上传前建议在 CI 补一次复核（UNKNOWN）**。
- **计费**：中止测试共发出 4 次真实提示（3 次未及时中止 + 1 次成功中止），界面均显示 `$0.00`；
  供应商实际计费 = **UNKNOWN**（未接入价目表）。
- ~~**手机未更新**~~ ⇒ **已更新（2026-10-21 02:10:31）**：手机覆盖装 v1.4.2/251，数据保留；启动后引擎运行中
  （pi 1.3.0 / asset 12），工作区已迁到 App 专属目录。首启出现「旧工作区已不可用：`/storage/emulated/0/pi agent/workspace`」
  黄条（设计内迁移提示，未替用户清除）。手机端「工具运行期」语义与中止复验未做（避免新增模型调用）。

# PiPocket 交付版本清单 — v1.2.30 (219)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **A8 换实现**：**SAF 选目录 → 递归拷贝进 App 专属工作区**（用户 2026-10-10 拍板「A8 尝试其他实现办法」）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §23（+ `px1`–`pxf`、`pxb_*` 截图）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.30 / 219** |
| 产物 | `pipocket-v1.2.30-arm64-release.apk` · **72,329,138 B** |
| sha256 | `6A39C8293C34C2CBE3F51047A9CB9BB361B74E94522D7377FEF9A0540F4135EC` |
| 装机 | 平板 `02888C1205441540` ✅ + 手机 `3B1647011PA00000` ✅（均覆盖安装，数据保留） |

产物复核：与 v1.2.29 哈希不同 ✓；`releases/` 双读一致 ✓；`zipfile.testzip()` = None ✓；与构建镜像一致 ✓。

## 2. 问题与结论（为什么必须是「导入」而不是「直接授权」）

**FACT（既有代码依据）**：工作区必须是**真实文件系统路径** —— 引擎是 App 的**子进程**、做裸 FS I/O，
SAF 给的内容 URI + 一次性授权**对 `open()`/`spawn` 无效**（`lib/dir_picker.dart:3-11`）。
⇒ 「SAF 单目录授权」在工作区场景**不能**按字面实现；可行替代只有两条：
① 用 App 专属目录（已有：`appExternalDir()`，**本来就不需要权限**）；
② **把 SAF 选中的目录拷贝成真实路径**（本版实现）。

## 3. 实现（Kotlin + Dart，零新依赖）

| 侧 | 内容 |
|---|---|
| Kotlin `MainActivity.kt` | 新增 `pickDirectoryAndImport` → `ACTION_OPEN_DOCUMENT_TREE` + `takePersistableUriPermission`；`onActivityResult(REQ_PICK_TREE)` 在**后台线程**用 `DocumentsContract` 递归遍历（`buildChildDocumentsUriUsingTree` / `COLUMN_MIME_TYPE` 区分目录）拷到 `<appExternal>/imported/<源目录名>/`，返回目标绝对路径；**不引入 androidx.documentfile**（项目风格：自写通道、不加依赖）；同名重复导入 = 整目录替换；文件数上限 `IMPORT_MAX_FILES = 5000`；单个文件失败跳过不中断 |
| Dart `workspace_manager.dart` | `importDirectoryViaSaf()`：走既有 `pipocket/picker` 通道调 `pickDirectoryAndImport`；取消/失败 ⇒ `null`（调用方按取消处理） |
| Dart `dir_picker.dart` | **未授权横幅**里新增入口「免授权：导入系统目录」+ 说明行（**一次性拷贝 / 不同步 / 同名整目录替换 / 上限 5000**）；二次确认弹窗；成功后 `Navigator.pop(path)` 走与「选中目录」同一出口 |

## 4. 真机端到端验证（FACT，平板，**全程未授「所有文件访问」**）

用 `appops set --uid com.pipocket.pipoc MANAGE_EXTERNAL_STORAGE deny` 构造真未授权态（`Uid mode: deny`）：

| 步 | 结果 |
|---|---|
| 未授权态打开工作区浏览器 | 出现横幅「尚未开启『所有文件访问』」+ **新入口「免授权：导入系统目录」** ✓ |
| 入口 → 二次确认 | 弹窗列出语义（一次性拷贝/不同步/整目录替换/上限）✓ |
| SAF 选择器 | 拉起 `com.google.android.documentsui/PickActivity` ✓；根目录被系统限制（「无法使用此文件夹」，Android 11+ 正常行为） |
| 选目录 | `Download` → **`saf-import-test`** → 「使用此文件夹」→ 二次确认「要允许 PiPocket 访问…」→ **允许** ✓ |
| 拷贝结果 | `imported/saf-import-test/{a.txt, b.txt, sub/c.txt}` **完整**、内容逐字正确（`alpha-1`/`beta-2`/`gamma-3`）、目录大小一致（19 blocks）✓ |
| App 接手 | 回前台后**工作区已切到导入路径**并自动种会话（界面显示 `工作区 · …/files/imported/saf-import-test`）✓ |
| 负例 | `force-stop` 选择器 ⇒ 回 App 未建目录、未切工作区（取消语义）✓ |

## 5. 现场恢复（FACT）

`appops --uid allow` 复原权限 ✓；用 **`/cd /storage/emulated/0/pi agent/default`**（本地命令、**不出网、零计费**）切回原工作区
（界面显示「正在进入工作区：…pi agent/default」）✓；删除测试导入目录与夹具、删除测试空会话（剩 **5 条用户会话**）✓；
引擎运行中 ✓；`accel=1` ✓。

## 6. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 43/43 全部通过（+a8_saf_import_test 23 条）        ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (69.0MB)  ✅
产物 / 装机       → 双读 + zip + 镜像一致；平板 + 手机均 1.2.30        ✅
```

## 7. 语义与残余（如实）

- **语义（UI 已明示）**：一次性拷贝、**不与源目录同步**；同名重复导入 = **整目录替换**；文件数上限 **5000**。
- **残余 / 未验证**：① 大目录（>5000 文件）只截断、**无进度条**（用户只看到等待）；② 未做「源目录变更后再同步」的能力（有意为之）；
  ③ 导入目标不在「最近」列表里（`_recent` 只记手动浏览过的路径）——属小体验问题，已登记；④ 手机侧只做了版本安装，未复跑导入 E2E（平板已证）。

# PiPocket 进度表

> 每 issue / 阶段一 commit（`phase-XX: 描述`），完成后在本表记录 PASS/FAIL 与 commit hash。

| # | 里程碑 | 状态 | 结果 | commit |
|---|--------|------|------|--------|
| 1 | 批次1：实话实说 + RPC 实测记录 + A1 PRD + A3 issue 列表 + git init | ✅ 完成 | PASS | 见下方 |
| 2 | 批次2：3 套风格 mockup → 用户选定 → A2 规范 + Flutter 静态页 | 🔄 进行中：ISSUE-006 补测 PASS，3 套 mockup 待选定 | - | - |
| 3 | 批次3：ISSUE-001~014 逐个开发 | 🔄 进行中：ISSUE-013 ✅ / ISSUE-012 部分（余项待 key 回归） | 部分 PASS | - |
| 4 | 批次4：ISSUE-015~016 链路走查 + 交付 | ✅ 完成（ISSUE-016 全部交付物） | PASS | `13057ae` |

## commit 记录

- （批次1）phase-01: A1 PRD + A3 issue 列表 + RPC 实测记录
- （批次2）phase-02: ISSUE-006 RPC 补测（12 项 PASS）+ 3 套风格 mockup + Flutter 3.47.5 就
- （批次2）phase-03: A2 草案 + Flutter 静态页
- （批次2.5）phase-04: B1 拍板变更 + 闸门A/B PASS
- （批次2.5）phase-05: 闸门C PASS（App 沙盒 exec node 成功）
- （批次2.5）phase-06: 移除二维码/配对遗留，P1 改引擎页
- （批次2.5）phase-07: A2 v1.0 锁定 C + 主题颜色选择器
- （批次2.5）phase-08: ISSUE-018 PASS——资产入APK(130MB)+解压+沙盒pi+通信实测(flash/off)
- （批次2.5）phase-09: ISSUE-019/020 PASS——引擎服务化+聊天页E2E（默认flash+off）+主题切换时序修复
- （批次2.5）phase-10: 模型/思考双chip拆分 + ISSUE-021 bash工具链PASS（工具调用闭环）+ 会话列表真数据
- （批次2.5）phase-10.2: 删除误生成文件
- （批次2.5）phase-11: EngineService 去 God Object（SessionManager/SettingsManager）+ 前台 Service 保活
  + 编译错误清零（dart analyze 无问题）→ 真机回归 PASS（引擎运行中 + isForeground=true）
- （批次4）phase-12: 签名 release APK v1.0.0（54.8MB，keystore + Gradle 签名配置）+ ISSUE-016 文档交付
- （批次4）phase-13: 全部供应商凭证录入（30+ 家 + baseUrl/参数）→ 真机验证 PASS
- （批次4）phase-14: README 终稿（根 + app）→ **ISSUE-016 全部交付物完成**
- （批次3）phase-15: ISSUE-013 设置页 42 项落地（12 分组）+ engine_args.json 启动参数机制 → 真机验证 PASS
- （批次3）phase-16: ISSUE-012 会话操作全量（克隆/长按分叉/聊天页菜单/流式 steer-followUp 询问）→ 真机部分 PASS（fork/compact/steer 待用户 key 回归）
- （批次3）phase-17: release APK 重打追平 phase-16 + 清理沙盒残留文档（install2.md / install.md 还原）
  + ISSUE-022/023 规格 → 真机覆盖安装 PASS（数据保留）

## 交付物同步状态（phase-17）

- `releases/pipocket-v1.0.0-arm64-release.apk`：**18:11 重打，已含 phase-13/15/16 全部改动**
  （此前为 14:38 的 phase-12 版本，落后 3 个 phase）。
  签名 SHA-256 `450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`（未变），
  zipalign 校验通过。旧版留存为 `*.phase12.bak`（已 gitignore，非交付物）。
- 真机 Xiaomi Pad 7S Pro（`02888C1205441540`）覆盖安装新包，versionName 1.0.0，
  `lastUpdateTime=18:11:59`，同签名覆盖 → App 数据保留（供应商凭证仍为"未配置"，即 key 确实未录入）。

## 环境基线（批次1实测）

- pi 0.85.1 ✅（Node v24.21.0 ✅）
- Android SDK：platforms android-35、build-tools 34/35 ✅（%LOCALAPPDATA%\Android\Sdk）
- JDK 22.0.2 ✅
- adb：小米平板 25053RP5CC 已连接且已授权 ✅
- Flutter：**未安装** → 批次2开工前安装（下载 stable SDK 解压 + 配置 android-sdk 路径）
- git：不在 PATH → 使用 pi 自带 `C:\Users\12648\.pi\agent\win-git-bash\bin\git.exe`（2.55.0）
- 模拟器：本机无 → 用户已允许，直接用真机测试

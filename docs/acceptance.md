# PiPocket 验收记录（PRD §8）

> 逐条 PASS/FAIL。真机：Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / SDK 36，serial 02888C1205441540）。
> 更新日期：2026-09-20

## 1. 主线闸门（B1 纯本机架构，ISSUE-017~021）

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| ISSUE-017 A | ARM64 node 26.4.0 在真机跑通 | ✅ PASS | 闸门实测（phase-04） |
| ISSUE-017 B | pi 0.85.1 RPC 模式真机跑通 | ✅ PASS | 同上 |
| ISSUE-017 C | App 沙盒内 exec node 成功 | ✅ PASS | phase-05 |
| ISSUE-017 D | 长时间稳定性 | ⬜ 待测 | 批次4 补充 |
| ISSUE-018 | 引擎资产入 APK（393→59MB 裁剪）+ 首启落盘 + 通信实测 | ✅ PASS | phase-08，APK 130MB，flash/off 通信成功 |
| ISSUE-019 | 引擎服务化 + 聊天页 E2E（流式渲染/统计条/停止） | ✅ PASS | phase-09 |
| ISSUE-020 | key 录入页 → 写私有目录 auth.json + 供应商状态 | ✅ PASS | phase-09/10 |
| ISSUE-021 | 内置 bash 工具链（libbash.so + shellPath 刷新）工具调用闭环 | ✅ PASS | phase-10 |

## 2. 页面验收（PRD §2）

| 页面 | 验收项 | 结果 | 备注 |
|------|--------|------|------|
| P1 引擎页 | 引擎状态卡 / key 一次性录入（不回显）/ 工作目录选择 | ✅ PASS | 远程桥接已移除（B1 拍板） |
| P2 会话列表 | 真数据列表 / 继续 / 新建 | ✅ PASS | phase-10 |
| P2 会话列表 | 删除 / 重命名 / 导出 HTML / 分叉 | ⬜ 批次3待做 | ISSUE-012 余项 |
| P3 聊天页 | 流式渲染 / 发送 / 停止 / 模型与思考双 chip 切换 / 用量费用条 | ✅ PASS | phase-09/10 |
| P3 聊天页 | 工具调用折叠卡（bash 实测闭环） | ✅ PASS | phase-10 |
| P3 聊天页 | steer/followUp 询问、附件、长按分叉、立即压缩 | ⬜ 批次3待做 | ISSUE-010/011 余项 |
| P4 设置页 | 8 工具开关 + 自动压缩（真实 settings.json 读写） | ✅ PASS | phase-11 修复渲染假数据 bug |
| P4 设置页 | PRD §5 全部 42 项映射 | ⬜ 批次3待做 | ISSUE-013 |
| P5 关于页 | 版权说明 / 版本 | ⬜ 批次3待做 | - |

## 3. 工程质量

| 项 | 结果 | 证据 |
|----|------|------|
| `dart analyze` 零错误零警告 | ✅ PASS | phase-11（5 error / 2 warning 全部修复） |
| EngineService 去 God Object | ✅ PASS | phase-11 拆出 SessionManager / SettingsManager |
| 前台 Service 保活（切后台不中断引擎） | ✅ PASS（真机回归） | phase-11 真机实测：引擎启动后 `isForeground=true`（specialUse，持续静默通知 channel=pipocket_engine_channel），pi 子进程正常拉起 |
| debug APK 构建（含 phase-11 改动） | ✅ PASS | 09-20 14:00，147.7MB，已装真机并验证 |
| 签名 release APK | ✅ PASS | phase-12：`releases/pipocket-v1.0.0-arm64-release.apk` 54.8MB，自签名 CN=PiPocket，apksigner 验签 + zipalign + 真机回归全通过 |
| README 终稿 | ✅ PASS | phase-13 收尾：根 README（能力/架构/上手/供应商/构建）+ app/README（结构与约定） |
| docs/install.md | ✅ PASS | 安装、首次启动、权限、卸载与数据、debug↔release 不可互装提醒 |

## 4. 构建与安装记录

| 时间 | 动作 | 结果 |
|------|------|------|
| 09-20 03:46 | debug APK（phase-10 后） | ✅ 147.7MB，已装真机 |
| 09-20 14:00 | debug APK（phase-11 后） | ✅ 147.7MB，安装 Success；启动无崩溃；引擎运行中（node 26.4.0 · pi 0.85.1）；前台 Service `isForeground=true` |
| 09-20 14:38 | release APK v1.0.0（phase-12，签名） | ✅ 54.8MB，apksigner 验签通过（SHA-256 `450abf95…10b556`），zipalign 通过 |
| 09-20 15:05 | release 真机回归（卸载 debug 换装 release） | ✅ 安装 Success；启动无崩溃；资产安装+自检完成；引擎运行中（pi 子进程 pid 10333）；前台 Service `isForeground=true`（channel=pipocket_engine_channel） |

## 5. 已知限制（实话实说）

- 会话删除/重命名/导出/分叉、压缩入口、附件输入尚未做（批次3范围）。
- 设置页仅落地 42 项中的工具开关与压缩，其余按 ISSUE-013 排期。
- 远程桥接（ISSUE-001~005）已降级为可选迭代，不在本次交付。
- OAuth 订阅登录无法 App 内完成（PRD §6），仅展示凭证状态。

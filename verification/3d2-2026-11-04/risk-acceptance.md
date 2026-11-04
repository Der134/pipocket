# 3D.2 设备证据与风险接受

FACT：接受人：使用者。接受日期：2026-11-04（Asia/Singapore）。依据：本会话用户明确要求，对确实无法完成的设备验证记录未验证、残余风险、缓解、接受人与日期，标 ACCEPTED_RISK。该记录不是实际测试通过，也不证明被测行为正确。

| 场景 | 结果 | 未测原因及已有证据 | 残余风险 | 缓解 | 接受人 | 日期 |
|---|---|---|---|---|---|---|
| API 36 框架备份排除 | PASS（限定范围） | 新建 pipocket_3d2_phone_20261104；sys.boot_completed=1。Backup Manager enabled；LocalTransport 对该包返回 Backup is not allowed。backup.log | 仅覆盖该系统和 transport 的备份拒绝行为 | 保留 allowBackup=false 和备份规则 | 不适用 | 2026-11-04 |
| 完整恢复及设备迁移 | ACCEPTED_RISK，未验证 | bmgr restore 1 返回 0 packages、restoreFinished=-1000。清数据后 canary 均不存在，但没有成功恢复数据集，不能证明完整迁移排除 | OEM/D2D 行为可能不同，敏感数据有被迁移的残余风险 | 发布前后只按备份禁用交付；后续在可成功恢复的环境执行 canary；不得宣传已验证迁移隔离 | 使用者 | 2026-11-04 |
| SAF 实际 provider 的恶意名、符号链接、重复名、慢流、读取失败、超限 | ACCEPTED_RISK，完整选择器未验证 | 独立 androidTest provider 编译和安装成功；实际 DocumentsUI 打开，但 provider 选取未成功完成。日志不能作为产品失败或通过。此前 ImportSource 设备夹具和纯 Kotlin 结果仅作有限支持 | 特殊 provider 与系统选择器可能产生夹具未覆盖的行为；实际 UI 错误链路尚缺证据 | 使用已实现的边界校验、原子 staging、资源配额；导入前保留源文件，失败时使用恢复入口；补实际 provider 联调后再撤销本项接受 | 使用者 | 2026-11-04 |
| 真实磁盘满 | ACCEPTED_RISK，未验证 | 未填满共享平板或模拟器磁盘；超限夹具不等于 ENOSPC | ENOSPC 时清理/错误 UI 的设备行为未证明 | 512MB/条目配额、保留旧副本、失败恢复；后续使用专用受限文件系统测试 | 使用者 | 2026-11-04 |
| 手机 TalkBack 完整操作及朗读语义 | ACCEPTED_RISK，部分验证 | 新 API 36 phone AVD TalkBack 已绑定，通知权限经用户授权为 granted；1.5 字体截图已归档。工具仅返回有限 Flutter 节点，未证明恢复/重置/停止的完整语义和操作链 | 部分关键入口可能无法被正确朗读、定位或激活 | 保留可见文案、组件语义测试与确认框 widget 测试；正式提供无障碍保证前需人工完整走查 | 使用者 | 2026-11-04 |
| FGS 系统级拒绝后的补偿清理 | ACCEPTED_RISK，系统拒绝分支未重造 | 注入拒绝用例通过；修复后平板后台不 spawn，回前台恢复 FGS 的真机结果见 ../3c2-fgs-fix。未再次制造真实系统拒绝进入补偿清理 | 其他 OEM 对 FGS、回调与后台进程的限制可能不同 | 后台延期到前台恢复；自动恢复 FGS 失败清理新 pi 并显示手动恢复；保留生命周期回归 | 使用者 | 2026-11-04 |

FACT：最终 P1 结论不使用 UNKNOWN；未完成部分依用户的明确条件授权接受风险。此矩阵是包含风险接受的证据收口，不是全部场景实测 PASS。

## 测试物与交付范围

FACT：本轮只新增/修改 androidTest provider、测试 manifest 与测试夹具，未改 runtime 或资产核心。平板合成 probe-3d2-dot 目录已删除；独立 com.pipocket.pipoc.debug.test 包已卸载，provider 未留在设备。手机 AVD 的合成 canary 已通过 pm clear 清除。本轮未调用模型，未操作正式包用户数据，未改 docs/_scratch/TODO/CHANGELOG，未提交。

FACT：AAB=N/A，交付目标仍为 APK 侧载。

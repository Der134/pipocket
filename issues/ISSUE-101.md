# ISSUE-101 — 停止清理预算应从 lane 实际执行时起算，marker/FGS 使用独立预算

> 立项：2026-11-20（R9）。
> 状态：本地修复及 reviewer 独立验收通过；独立 debug 候选已构建并安装。R9 设备行为 UNKNOWN：Flutter 未取得目标 isolate，探针零覆盖；正式 release 未构建。慢/挂起 marker 与 restart/forceReset 同等排队计时仍未直接覆盖。

## 做什么

- `stop()` / `restart()` / `forceReset()` 的 3 秒清理 deadline 改在 lane 实际执行时创建，排队时间不计入清理预算。
- 停止时 marker 删除使用独立固定 1 秒预算，FGS 停止使用独立固定 3 秒预算；保留超时、UNKNOWN 进程归属及真实失败语义。
- 保留 R10 preparations 在 lane 内 cleanup deadline 剩余预算内等待的行为。

## 验收标准

- [x] lane 排队超过旧 3 秒预算后，实际 stop 清理仍有完整预算并成功 stopped。
- [x] FGS 停止超过旧 1 秒上限但不超过固定 3 秒时成功；既有永不返回控制仍真实失败并保持 UNKNOWN。
- [ ] **UNKNOWN**：现有 `RetryMarker` 只有即时失败开关，没有可延迟/永不返回的 removal gate，也没有与可控前序清理耗时组合的夹具；未直接覆盖前序消耗后的 marker 独立 1 秒及永不返回 marker。判定需要上述可控门控或独立 reviewer 用例。
- [x] R10 300ms preparation 成功与超预算失败语义不回归。
- [x] 聚焦 runtime 35/35、`dart analyze` 零问题、逻辑测试 58/58；日志位于 `D:\PiAndroidTemp\workspaces\leader-stabilization-20261120-r9-01\`。
- [x] reviewer 使用 PowerShell 7 独立重跑完整 runtime 137/137，R10 未回归；证据 `r9-review-runtime-pwsh7.log`。
- [ ] **UNKNOWN**：restart/forceReset 没有与 stop 同等的 lane 排队超过 3 秒直接计时用例；当前仅代码审查与完整回归覆盖，需要对应受控排队场景才能判定直接计时 PASS。

## 阻塞

- 无。

# v1.4.4 / 253 正式 release 发布闸门

**FACT**：日期 2026-11-04（Asia/Singapore）；结论 **PASS，沿用 3D.2 已接受的残余风险**。AAB=N/A，仅 APK 侧载。没有调用模型，没有覆盖真实平板正式包用户数据。

## 冻结与构建

- **FACT**：功能冻结提交 `defc5833a05aca41d87a93c0cf06318e4df797c1`，包含此前审查修复、测试和工具。
- **FACT**：最终 APK 构建提交 `721544d558d359c8b3ec0d7746c75da0fbb8619c`。冻结后仅提交 release 构建/闸门配置；`git diff defc583 HEAD -- app/lib app/test` 无功能变化。
- **FACT**：从冻结提交 `git archive` 导出 app 到系统临时目录，再同步到既有构建镜像；保留镜像私有签名配置。只将后续 release Gradle 配置修正同步到镜像。
- **FACT**：Flutter 启动器因已迁移的 Android Studio `.home` 路径失效，构建前退出（build.log）；改用用户允许的等价 `gradlew.bat :app:assembleRelease -Ptarget-platform=android-arm64 --no-daemon`。镜像 local.properties 明确设置 release / 1.4.4 / 253。
- **FACT**：最初 Gradle 候选含额外 ABI，未交付。其在 AVD 未正常启动；清除该候选后，通过 release ABI 过滤和打包排除规则修正，最终包重新首次安装冒烟。最终 `build-final-arm64.log` 为 BUILD SUCCESSFUL。

## 正式产物

| 项 | FACT |
|---|---|
| 文件 | ../../releases/pipocket-v1.4.4-reviewed-arm64-release.apk |
| 大小 | 78,463,858 B |
| SHA256 | ca0176ef4d3b2f433b6ae5d317615184b3e20428d434d26d04719dd469d74bf7 |
| 包/版本 | com.pipocket.pipoc / 1.4.4 / 253 |
| 调试/ABI | debuggable=false；仅 arm64-v8a |
| minSdk/targetSdk | 24 / 36 |
| 证书 SHA256 | 450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556，与既有 release 证书一致，非 Android Debug |
| 校验 | final-delivery.log：正式证书、非调试、精确 ARM64、ZIP、16KB、权限/备份/FGS、设备回拉 SHA256 全部 PASS |
| 收尾复核 | final-three-way-hashes.log：交付、镜像、设备重新拉回的 base.apk 三处 SHA256 一致；final-zip.log：testzip=None；临时回拉副本已删除 |
| 负向检查 | negative-cert.log：错误证书身份被拒绝，没有复制产物 |

## 干净设备冒烟

**FACT**：本轮新建 API 36 Google APIs phone AVD `pipocket_release_gate_20261104`。最终 ARM64 包安装前已移除被拒的多 ABI 候选，正式包数据为空；实际 pi 通过 AVD 的 ARM64 native translation 执行，这不代表真实 ARM64 OEM 全覆盖。

| 场景 | 结果 | 证据 |
|---|---|---|
| 首次启动 | PASS | final-first-launch.png |
| 首次组合资产安装 | PASS | assets-ready.png、asset-marker.log：assetVersion 12 / pi 1.3.0 / npm 11.19.0 |
| 引擎进程 | PASS | smoke-timeline.log：libnode.so / cli.js --mode rpc，无 prompt 操作 |
| FGS | PASS | fgs-running.log：isForeground=true / foregroundId=1001 / specialUse |
| 活动通知 | PASS | notification-visible.log：活动 NotificationRecord，pkg=com.pipocket.pipoc，id=1001。首次采样早于实际展示，因此补采样，不将服务内通知对象当成活动通知 |
| 停止清理 | PASS | final-cleanup.log：无 pi 子进程、服务或活动通知，engine_active 不存在 |
| 会话/聊天/设置 | PASS | sessions.png、chat.png、settings.png；通过应用内导航 |
| 1.5 倍字体导航 | PASS | large-font.png：标签可见，无溢出条纹；随后 font_scale 恢复 1.0 |
| 正式平板不变 | PASS（安装路径核对） | tablet-unchanged-path.log；本轮没有对平板执行正式包 install |

**FACT**：此次是无模型调用的发布冒烟，不覆盖模型响应、全部功能或迁移升级路径。功能回归沿用冻结前 runtime 134/134、logic 58/58、analyze 无问题。

## 风险与提交边界

**FACT**：已接受风险见 [发布风险记录](../../releases/REVIEW-RISKS-v1.4.4.md)，接受人「使用者」、日期 2026-11-04。完整恢复/迁移、实际 SAF provider/磁盘满、TalkBack 完整语义、系统级 FGS 拒绝补偿/OEM 后台行为不计作实测 PASS。

**FACT**：代码与本目录证据分开提交；APK 按仓库忽略规则保留为本地交付物，不加入源码提交。docs/_scratch 未写入；根 CHANGELOG/TODO 按本轮用户授权单独更新提交。

## 本轮复盘

**FACT**：首轮构建和 ABI 候选失败均在交付前被拦截；成功构建、包内检查与设备回拉三处哈希复核已有规则覆盖，本轮没有需要新增到 AGENTS.md 的规则。保留失败日志，避免将构建命令参数当成最终包 ABI 的证据。

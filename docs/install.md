# PiPocket 安装指南

> 版本：v1.0.0（B1 纯本机架构，单 APK，无需电脑、无需 Termux）
> 更新日期：2026-09-20

## 1. 交付物

| 项 | 说明 |
|----|------|
| 安装包 | `releases/pipocket-v1.0.0-arm64-release.apk`（已签名，54.8MB）；开发期可用 `app-debug.apk`（147.7MB） |
| 包名 | `com.pipocket.pipocket` |
| 签名 | 自签名证书 CN=PiPocket（SHA-256 `450abf95…10b556`）；keystore 在 `releases/pipocket-release.keystore`（已 gitignore，**务必自行备份**，丢失将无法覆盖升级） |
| 体积 | 内嵌 node 26.4.0 ARM64 引擎 + pi 0.87.1 + bash 工具链 |
| 系统要求 | Android 8.0（API 26）及以上，arm64-v8a |
| 目标设备 | Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / SDK 36）实测通过 |

> ⚠️ debug 与 release 签名不同，**不能互相覆盖安装**。从 debug 换 release 需先卸载
> （会清空 App 私有数据：API Key、会话记录），重装后重新录入 key。

## 2. 安装方式

### 2.1 adb 安装（推荐，开发/验收用）

```powershell
# 多台设备同时连接时必须指定 serial（目标机：Xiaomi 02888C1205441540）
adb -s 02888C1205441540 install -r app-debug.apk
```

### 2.2 手动安装

把 APK 拷贝到平板，文件管理器点击安装。首次安装需允许「安装未知来源应用」。

## 3. 首次启动

1. **引擎落盘**：首次启动会把内嵌的 node 引擎与 pi 资产解压到 App 私有目录，耗时数秒，仅一次。
2. **录入 API Key**：进入引擎页（P1），在 key 录入区粘贴供应商 API Key（如 DeepSeek）。
   - Key 写入 App 私有目录 `auth.json`，**绝不明文回显**；
   - 凭证状态只显示「已配置/未配置」。
3. **验证引擎**：引擎状态卡显示 node/pi 版本与「运行中」即就绪。

## 4. 权限说明

| 权限 | 用途 |
|------|------|
| 网络 | 调用供应商 LLM API |
| 前台服务（specialUse） | 保持内嵌引擎在后台存活，切 App 不中断会话 |
| 存储（可选） | 选择共享存储作为工作目录时需要；用 App 私有目录则不需要 |

App **不申请**相机、通讯录、定位等与功能无关的权限。

## 5. 卸载与数据

- 卸载 App 会同时删除私有目录下的引擎、会话记录与 `auth.json`（含 API Key）。
- 如需保留会话，请先在会话列表使用「导出 HTML」。

## 6. 常见问题

| 现象 | 处理 |
|------|------|
| 引擎状态卡在「启动中」 | 杀掉 App 重进（触发重新落盘）；仍不行则清除应用数据 |
| 提问报供应商错误 | 检查 key 是否录入、额度是否充足、网络是否可访问供应商 API |
| 切后台会话中断 | 确认系统未限制 PiPocket 后台活动（小米：设置→应用→省电策略→无限制） |

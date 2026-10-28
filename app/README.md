# pipocket（Flutter 应用）

PiPocket 的安卓客户端源码。整体说明见仓库根目录 [`../README.md`](../README.md)。

## 目录

```text
lib/
├── main.dart            入口、主题、底部导航
├── engine_service.dart  引擎进程生命周期（启动/停止/崩溃检测）+ JSONL 桥接
├── engine_setup.dart    资产落盘、native lib 目录、pihome 路径
├── session_manager.dart 会话列表/切换/新建（从 EngineService 拆分）
├── settings_manager.dart settings.json / auth.json / models.json 读写 + RPC set_*
├── providers.dart       pi 供应商目录（38 家，含各家参数字段）
├── chat_page.dart       流式聊天页
├── theme.dart           主题状态（ThemeConfig：22 套 theme.id + 亮度；旧 theme.style 迁移）
├── ui/                  界面层（chat / engine_page / sessions_page / nav / panes / primitives / tokens）
│   ├── theme_specs.dart 22 套主题规格（纯 Dart，可被 test/logic 直接断言；改主题只改这里）
│   ├── theme_picker.dart 主题选择器（22 套分组网格 + 官方双亮度）
│   ├── theme_effects.dart 渐变/纹理背景、磨砂面板
│   └── theme_signature.dart 组件签名层（18 形态 × 22 主题）
└── widgets.dart         共用组件与 PaletteScope

android/
├── app/build.gradle.kts release 签名配置（读 key.properties）
└── app/src/main/kotlin/ MainActivity（引擎 + 前台 Service MethodChannel）
```

> **本清单是代表性摘录，不是全量**：`lib/` 实有 **64 个 .dart**。完整职责以源码与工作区根
> [MEMORY.md](../../MEMORY.md) §3「架构约定（改代码前必读）」为准。

## 开发命令

```bash
# 静态分析（不依赖 flutter CLI 的 git 检查）
<F:\flutter-sdk>\bin\cache\dart-sdk\bin\dart.exe analyze

# 运行（多设备时必须指定 serial）
flutter run -d <serial>
```

```powershell
# release 构建：**单包、不带 --flavor**（D22，2026-10-09 合并；原 pipoc/pipog 双 flavor 已删除），
# 且必须先钉 JDK 22 —— PATH 上的 Oracle JDK 27 会打断 Gradle 的 jlink/JdkImageTransform。
$env:JAVA_HOME="C:\Program Files\Java\jdk-22"
flutter build apk --release --target-platform=android-arm64
# 商店包：flutter build appbundle --release --target-platform=android-arm64
# 产物：build/app/outputs/flutter-apk/app-release.apk（约 74.2MiB / 77.8MB）
```

> 已更正（2026-10-28）：原文写「v2 起 `--flavor` 必填（两个独立 App）」并给出 `--flavor pipoc` / `--flavor pipog`
> 两条命令。**该形态已作废**：`build.gradle.kts:63-65` 记「原 pipoc/pipog 双 flavor 已删除，包名固定
> `com.pipocket.pipoc`，构建不再需要 `--flavor`」；照抄原文会构建失败。双风格现在 = 22 套可切换主题。

## 几个约定

- **引擎进程**由 `EngineService` 独占管理，页面只读 `status` / `lastError` 等 ValueNotifier，
  不要绕过去自己 `Process.start`。
- **配置写入**统一走 `SettingsManager`（settings.json 白名单合并、auth.json 凭证、models.json
  baseUrl 覆盖），避免多处直接读写文件。
- 新增供应商只改 `lib/providers.dart`（依据 https://pi.dev/docs/latest/providers）。

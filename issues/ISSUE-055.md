# ISSUE-055 设备端 Jetpack Compose 探针（phase-54）：构建 + 运行全链路 PASS

> 起因：ISSUE-054 完成后用户拍板做 Compose 探针——验证平板上能否编译并运行 Compose UI。
> 结果：**PASS** —— AGP 9.1.0 内置 Kotlin 2.2.10 + Compose 编译器插件 2.2.10 + Compose UI 1.11.4
> 构建成功（`BUILD SUCCESSFUL in 1m 1s`），APK 10,762,822 B，装机运行渲染
> `Compose on device!`（`_scratch/tab_compose_probe.png`）。

## 【做什么】

探针工程（与 `template-gradle` 同结构，最小改动）：
- 根 `build.gradle.kts` 增加 `org.jetbrains.kotlin.plugin.compose` version **2.2.10**（apply false）
- `app/build.gradle.kts`：应用同一插件 + `buildFeatures { compose = true }`；依赖
  `androidx.compose.ui:ui:1.11.4`、`androidx.compose.material3:material3:1.4.0`、
  `androidx.activity:activity-compose:1.11.0`
- `MainActivity` 用 `ComponentActivity` + `setContent { MaterialTheme { ... } }`
- Manifest 主题用系统 `@android:style/Theme.Material.Light.NoActionBar`（不需要 appcompat）
- `gradle.properties` 与 template-gradle 相同（aapt2 override / jvmargs / in-process kotlinc）

## 【验收标准 checkbox】

- [x] Compose 工程构建：`BUILD SUCCESSFUL in 1m 1s`，APK 10,762,822 B，`last_exit=0`
- [x] 装机运行：界面 `Compose on device!` / `AGP 9 + Kotlin 2.2 + Compose 1.11`
      （`_scratch/tab_compose_probe.png`）
- [x] 产品化：`template-compose/`（版本锁定）+ skill/README/AGENTS 更新并部署；
      模板工程真机构建 `BUILD SUCCESSFUL in 19s`（APK 10,762,810 B）
- [x] 桥路径：pi 用 `template-compose` 建 `ComposeDemo`（计数器界面）→ `BUILD SUCCESSFUL in 18s`
      → `OK install` → 装机运行；交互验证：点「点我 +1」3 次计数到 3
      （`_scratch/tab_compose_bridge_e2e.png`、`_scratch/tab_compose_counter3.png`）
- [x] 文档同步（本 issue + INDEX + acceptance + progress + 项目记忆）

## 【被什么阻塞】

无。探针、产品化、桥路径全部验收通过。

## 产品化（phase-55）

- `template-compose/`：AGP 9.1.0 + 内置 Kotlin + compose 插件 2.2.10 + UI 1.11.4 +
  material3 1.4.0 + activity-compose 1.11.0；系统主题（无需 appcompat）；带计数器示例
- skill：路线表加 Compose 行；Gradle 段加 `template-compose` 与"版本别动"硬性约定
- README/AGENTS 同步；部署到 `/sdcard/AndroidDev/template-compose`
- 模板真机构建 `BUILD SUCCESSFUL in 19s`（依赖已缓存）

## 关键配方（三条，版本必须对齐）

1. **Compose 编译器插件版本 = AGP 内置 Kotlin 版本**：`org.jetbrains.kotlin.plugin.compose` 用
   **2.2.10**（AGP 9.1 内置 Kotlin 就是 2.2.10，从 Gradle 缓存的 kotlin-compiler-embeddable
   版本核实）。版本错配会直接编译失败。
2. **compileSdk 36 只能用 Compose UI ≤ 1.11.x**：Compose 1.12.0+ 要求 compileSdk 37
   （官方文档明示），伪 SDK 只有 platform 36 → 选 **1.11.4**（1.11 线最新稳定）。
3. **不要加 `org.jetbrains.kotlin.android` 插件**（AGP 9 内置 Kotlin，加了报错）；
   `buildFeatures { compose = true }` + compose 插件即可。

## 事实依据（2026-09-24 小米平板 25053RP5CC 实测）

- 构建：首次含依赖下载 `1m 1s`（35 tasks）；APK 10.8MB（Compose 运行时占大头）
- 运行：`adb install` Success → 启动 → 截图渲染正常
- 版本核实途径：设备 Gradle 缓存 `org.jetbrains.kotlin/kotlin-compiler-embeddable/2.2.10`；
  依赖版本从 Google Maven `maven-metadata.xml` 核对（ui 1.11.4 / material3 1.4.0 /
  activity-compose 1.11.0 均为当时最新稳定且满足 compileSdk 36）
- 内存：jvmargs 1536m 足够（未 OOM）；kotlinc in-process

# ISSUE-017 — 架构变更闸门：单 APK 内嵌 Node 引擎跑 pi（B1 纯本机）

> 状态：**A/B/C 全部 PASS（D 留待批次3）** ｜ 2026-09-20 ｜ commit 见 progress.md
> 背景：用户拍板变更——放弃"遥控电脑"为唯一形态，改为 **B1 纯本机 + 一切整合进单个 APK + 不依赖 Termux**。
> 已接受代价：API key 落在平板本地 App 私有目录。

## 【做什么】

验证在没有 Termux 的情况下，pi 能否作为"内嵌引擎"跑在 PiPocket APK 里。三个闸门：

- 闸门 A：ARM64 原生 Node 二进制能否在小米平板（25053RP5CC，HyperOS/Android 16）上运行
- 闸门 B：pi（dist/bundle + node_modules）能否在该 Node 上启动并完成 RPC get_state 往返
- 闸门 C：能否从 **App 沙盒内** exec node（Android 10+ W^X 限制：数据目录禁止 exec，
  必须把 node 以 `libnode.so` 名义放 jniLibs → 安装后落在 nativeLibraryDir 才可执行）
- 闸门 D（批次3 处理）：bash 工具链（Android 无 bash，需内置 busybox/bash 并设 shellPath）

## 【验收标准】

- [x] 闸门 A：node -v 输出版本号
- [x] 闸门 B：pi --version 输出 0.85.1 + RPC get_state 返回 success:true
- [ ] 闸门 C：App 内 Process.run(nativeLibraryDir/libnode.so) 成功（动态库经 assets 解压 + LD_LIBRARY_PATH）
- [ ] 闸门 D：bash/shell 工具在 App 环境可用（批次3）

## 【被什么阻塞】

无。

## 实测过程与结果（全部真机：Xiaomi Pad 7S Pro / 25053RP5CC / HyperOS 3.0.302.0）

### 闸门 A —— PASS

- 引擎来源：Termux 官方源 `nodejs_26.4.0-1_aarch64.deb`（静态打包，仅 bin/node 一个可执行）+ 7 个依赖 deb
  （libc++、openssl、c-ares、libicu、libsqlite、zlib、libffi）解出 14 个 .so。
- 坑1：deb 里的 so 是**符号链接**，Windows bsdtar/GNU tar 建链接失败 → 以真身文件拷贝补齐命名（libcrypto.so.3、libicu*.so.78、libsqlite3.so.0 等）。
- 坑2：node 编译时 OPENSSLDIR 指向 termux 路径 → 运行时加 `OPENSSL_CONF=/dev/null`。
- 结果：`LD_LIBRARY_PATH=/data/local/tmp/pitest ./node -v` → **v26.4.0**（满足 pi 要求 ≥22.19.0）。

### 闸门 B —— PASS

- pi 运行集 = `dist/`（bundle 8MB + 其余）+ `node_modules`（393MB，12,618 文件）+ package.json，
  打成单 tar（423MB）USB 推送 4.3s，平板解压 435MB。
- ⚠️ 发现：dist/bundle **不是完全自包含**，运行时需要外部包 `@earendil-works/chord`、`undici`、
  `typebox`、`supports-color` 等（扫描到 4 个 AWS/图像可选懒加载包），所以 node_modules 必须随包。
- `HOME`、`PI_CODING_AGENT_DIR` 重定向到测试目录（无 Termux、无 root，纯 shell 上下文）。
- 结果：`pi --version` → **0.85.1**；
  RPC 冒烟 `{"id":"g1","type":"get_state"}` → `{"success":true,...}`（model=unknown，
  因设备上无 auth.json/模型缓存，属预期；App 内置 key 录入页写入后即正常）。

### 闸门 C —— PASS ✅

- APK 内布署：node 二进制改名 `libnode.so` 放 `jniLibs/arm64-v8a/`（50MB）；14 个依赖 so 放 `assets/engine/`。
- **坑3**：新 AGP 默认 `useLegacyPackaging=false`（native libs 不解压落盘，nativeLibraryDir 为空，
  exec 不可达）→ 在 `android/app/build.gradle.kts` 强制 `packaging.jniLibs.useLegacyPackaging = true`。
- 运行链路（App 内 Dart 实现，见 `app/lib/engine_test.dart` + `MainActivity.kt` MethodChannel）：
  1. MethodChannel 取 `ApplicationInfo.nativeLibraryDir`；
  2. assets 里 14 个 so 解压到 App 私有目录 `node_libs/`（dlopen 自有数据文件在 Android 10+ 仍允许）；
  3. `Process.run(nativeLibraryDir/libnode.so, ['-e', …], LD_LIBRARY_PATH=<node_libs>, OPENSSL_CONF=/dev/null)`。
- 真机结果（通过 App 内"内嵌引擎自检"按钮触发，adb uiautomator 自动化点击）：

```text
nativeLibraryDir = /data/app/~~…/com.pipocket.pipocket-…/lib/arm64
libnode.so 49MB
解压 14 个 so（合计 ~48MB）
exit=0
stdout: node-in-sandbox OK v26.4.0 arm64
```

- 结论：**Android 10+ 的 W^X 限制只拦数据目录 execve；jniLibs 方案 exec node + LD_LIBRARY_PATH
  指向私有目录加载依赖，完整可行**。

### 体积预算（APK 打包预估）

| 项 | 大小 |
|---|---|
| node 二进制（libnode.so） | 50MB |
| 依赖 so ×14 | 48MB |
| pi dist（bundle+rest） | 18MB |
| pi node_modules | 393MB（**批次3 必须裁剪**：文档/示例/可选懒加载包/AWS 全家桶待评估） |
| Flutter App 本体 | ~25MB |
| 合计（未裁剪） | ~535MB → APK 压缩后估 300–380MB |

## 结论（对批次3 的影响）

1. B1 单 APK 形态**技术可行**，引擎链路已验证到 RPC 层。
2. 新增 issue：ISSUE-018 引擎资产打包与裁剪（node_modules 裁剪目标 ≤250MB）、
   ISSUE-019 App 内嵌引擎服务化（启动/停止/保活/日志）、ISSUE-020 key 录入与 auth.json 写入、
   ISSUE-021 bash/busybox 工具链内置。
3. 原遥控电脑桥接（ISSUE-001~005）**降级为可选迭代**，不再阻塞主线。

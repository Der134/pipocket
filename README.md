# PiPocket（单 App，22 套主题：21 PiPoC / 22 PiPoG）

> **FACT｜本分支是 Linux 用户空间实验。** `codex/linux-experiment` 使用独立包名 `com.pipocket.linuxlab`；运行时为 Ubuntu Base 24.04.5 / Node 24.22.1 / PRoot，原主线不变。实验目前未取得可用性证据，见 [实验记录](docs/linux-experiment.md)。以下正式版本能力与装机记录是继承的历史基线，不作为本实验验收结论。

安卓平板与手机上的图形界面 [pi coding agent](https://github.com/earendil-works/pi-coding-agent)
客户端。**纯本机运行（单 APK）**——pi 与 Node 引擎内嵌在 App 里，不需要电脑、不需要 Termux、
不依赖任何远程服务。

> **单 App 双风格（2026-10-09 合并，`DECISIONS.md` D22）**：包名 `com.pipocket.pipoc`、应用标签 **PiPocket**；
> 22 套主题**运行时可切换**（**21 PiPoC 暖白为默认** / 22 PiPoG 深色），不再有 pipoc / pipog 两个安装包。
>
> **历史（v2 UI 重构 2026-09-26 ~ 2026-10-09）**：曾按 `pipocket-ui-redesign/` 重构为两套独立 App
> （PiPoC `--flavor pipoc` / PiPoG `--flavor pipog`，可同时安装、数据各自独立）——**该形态已作废**。

> 非官方客户端：基于 MIT 开源项目 pi 构建，与 pi 官方无关，不使用官方 logo。
> API Key 只存在本 App 私有目录，永不外传、界面永不回显。

## 1. 它现在能做什么

| 能力 | 状态 |
|------|------|
| 内嵌引擎：ARM64 Node 26.4.0 + pi **1.3.0**（RPC 模式，资产 assetVersion **12**），沙盒内拉起 | ✅ 真机实测 |

> 已更正（2026-10-20）：原「pi 1.1.0（assetVersion 10），v1.3.0 / 240」→ 现「**pi 1.3.0（assetVersion 12），v1.4.1 / 250 候选**」（v1.4.0 = assetVersion 11 / pi 1.3.0；v1.3.0 / 240 与 0.87.1 / assetVersion 6 均为历史时点口径）。（依据：`app/assets/engine/engine_manifest.json:1`；`app/pubspec.yaml:19` = `version: 1.4.1+250`；`releases/VERSIONS-v1.4.1.md` §1）
> 已更正（2026-10-11）：原「pi 0.87.1（资产 assetVersion 6）」→「**pi 1.1.0（assetVersion 10）**」（v1.3.0 / 240）。（依据：`app/assets/engine/engine_manifest.json:1`；`app/pubspec.yaml:19` = `version: 1.3.0+240`；根仓 CHANGELOG.md:15-29；`releases/VERSIONS-v1.3.0.md:16-28`）
| 引擎资产落盘、内置 bash 工具链（libbash.so），工具调用闭环 | ✅ 真机实测 |
| 聊天页：流式渲染、思考/文本分块、统计条、发送/停止 | ✅ 真机实测 |
| 模型与思考档位双 chip 切换 | ✅ 真机实测 |
| 会话列表：真数据列表 / 继续 / 新建 | ✅ 真机实测 |
| 供应商凭证：38 家 API Key 录入 + Base URL / 供应商参数高级设置 | ✅ 真机实测 |
| 前台 Service 保活（切后台引擎不中断） | ✅ 真机实测 |
| 设置页：8 个内置工具开关、自动压缩、自动重试（读写真实 settings.json） | ✅ 真机实测 |
| 扩展/技能包安装：`./local/path` 与 `npm:`（内置 npm 11.19.0） | ✅ 真机实测（`npm:` 需先装好引擎资产；ISSUE-078。`git:`/`https:`/`ssh:` 仍不可用，ISSUE-047/048） |
| 会话删除 / 重命名 / 导出 HTML / 分叉、压缩入口、附件输入 | ✅ 真机实测（phase-16；fork/compact 回归 phase-64、删除与导出 HTML 复验 phase-75/76） |
| 设置页 PRD §5 全 42 项映射 | ✅ 真机实测（phase-15，12 分组） |
| 远程桥接（原 ISSUE-001~005，操控电脑上的 pi） | ⬜ 可选迭代 |

详见 [`docs/acceptance.md`](docs/acceptance.md) 的逐条 PASS/FAIL 与实测证据。

## 2. 三步上手

```text
1. 安装 `releases/pipocket-v1.4.4-arm64-release.apk`（**77,876,582 B ≈ 74.3MiB**，arm64-v8a，Android 7.0+）
2. 引擎页：点「安装引擎资产」→「启动引擎」；设置 → 供应商凭证里录一家 API Key
3. 聊天页：新建会话 → 提问 → 看工具调用跑起来
```

> 当前交付 **v1.4.4 / 253 单包**（同签名 `450abf95…10b556`，可覆盖升级、数据保留）；
> **平板已装 release**：@ 2026-10-29 00:09:58（`firstInstallTime` 未变）；**手机仍 v1.4.3 / 252**。
> 「关于·重新探测版本」= **pi 1.3.0 / assetVersion 12**；APK `60c6f7c4…7eca2c`（AAB 本轮未打）。
> 本版 = **会话批量多选**（长按进入；删除 / 导出 ZIP / 克隆 / 加前缀重命名；多选含「全选」与单会话「更多」；前缀保留尾空格）。
> 已更正（2026-10-28）：原「当前交付 **v1.4.3 / 252、双端已装**」→ 现「**v1.4.4 / 253、平板已装、手机仍 1.4.3/252**」。
> （依据：`adb shell dumpsys package` = 1.4.4/253、`lastUpdateTime=2026-10-29 00:09:58`；`releases/VERSIONS-v1.4.4.md`）
> 验收明细见 [`docs/acceptance.md`](docs/acceptance.md)、[`docs/progress.md`](docs/progress.md)
> 与 `releases/VERSIONS-v1.4.4.md`。
>
> 已更正（2026-10-20）：原「当前交付 **v1.3.0 / 240**｜`pipocket-v1.3.0-arm64-release.apk`（75,213,914 B）｜`VERSIONS-v1.3.0.md`」→「**v1.4.1 / 250**｜`pipocket-v1.4.1-arm64-release.apk`（77,854,290 B）｜`VERSIONS-v1.4.1.md`」→ v1.4.2 / 251 → v1.4.3 / 252 → 现 v1.4.4 / 253。（依据：`releases/VERSIONS-v1.4.4.md` §1；根仓 CHANGELOG.md 2026-10-28 条）
> 已更正（2026-10-11）：原「当前交付 **v1.2.0 (189)**｜安装 `releases/pipocket-v1.2.0-arm64-release.apk`（72,216,786 B）｜验收 `releases/VERSIONS-v1.2.0.md`」
> → 现「**v1.3.0 / 240**｜`pipocket-v1.3.0-arm64-release.apk`（75,213,914 B）」（v1.2.0 为历史时点）。（依据：`releases/VERSIONS-v1.3.0.md:10-13`；根仓 `CHANGELOG.md:15-32`）
> ⚠️ `assetVersion` 由 11 升到 12（v1.4.1）：**覆盖安装新 APK 后首次启动会提示「引擎资产已过期」**，
> 需在引擎页点「重装引擎资产」，下次启动才生效（既有防线的预期行为）。

⚠️ 保存凭证后 **pi 在启动时才读 auth.json / models.json**，所以录入 Key 或改 Base URL 后
需要**重启引擎**才生效。

安装细节、签名指纹、常见问题见 [`docs/install.md`](docs/install.md)。

## 3. 架构（B1 纯本机）

```mermaid
flowchart LR
    subgraph APK["PiPocket 单 App（22 套主题运行时可切换）"]
        UI["Flutter UI"]
        BR["内嵌桥接（node，绑 127.0.0.1）"]
        NODE["libnode.so（ARM64 26.4.0）"]
        PI["pi --mode rpc（node 子进程）"]
        KEY["凭证：auth.json + models.json（私有目录）"]
        NODE --> BR --> PI
        UI <-- WS/REST 127.0.0.1 --> BR
        KEY -.写入.-> PI
    end
    PI -->|API Key| LLM["供应商 API"]
```

- `PI_CODING_AGENT_DIR` 指向 App 私有目录，配置/会话/凭证全在沙盒里；
- 8 个内置工具中的 bash 由 App 内置 shell（ISSUE-021）提供；
- 远程桥接（二维码/配对）已移除，降级为可选迭代；架构决策见 [`docs/PRD.md` §9](docs/PRD.md)。

## 4. 支持的供应商

按 [pi 官方文档](https://pi.dev/docs/latest/providers) 收录全部 **API Key 类**供应商（共 38 家）：
DeepSeek、Anthropic、OpenAI、Google Gemini、Azure OpenAI、xAI、OpenRouter、Mistral、Groq、
Cerebras、NVIDIA NIM、Hugging Face、Fireworks、Together、Baseten、Vercel AI Gateway、
Cloudflare（AI Gateway / Workers AI）、Amazon Bedrock、ZAI、Qwen Token Plan、Xiaomi MiMo、
Kimi、MiniMax、OpenCode、Radius、Ant Ling 等。Cloudflare 的 Account/Gateway ID、Azure 的
资源名、Bedrock 的区域等参数在「高级设置」里填；自定义端点填 Base URL（写入 `models.json`
的 `providers.<id>.baseUrl`，仅改路由、内置模型保留）。

**App 内不支持**（需浏览器交互登录或本机服务）：ChatGPT Codex 订阅、Claude Pro/Max 订阅、
GitHub Copilot、xAI/X 订阅、OpenRouter OAuth、Google Vertex（ADC）、llama.cpp 本地路由。

## 5. 仓库结构

```text
pipocket/
├── app/                Flutter 应用（Android，UI + 引擎服务 + 内嵌资产）
│   └── android/        Gradle 工程（release 签名配置在此）
├── docs/               PRD / ui-spec / 安装 / 验收 / 进度 / RPC 实测
├── issues/             本地 issue 列表与依赖（非 GitHub）
└── releases/           签名 release APK（keystore 与 APK 均 gitignore）
```

| 文档 | 说明 |
|------|------|
| [docs/PRD.md](docs/PRD.md) | 产品需求：页面、数据结构、交互、pi 功能→界面映射表（42 项全量） |
| [docs/install.md](docs/install.md) | 安装、首次启动、权限、卸载与数据 |
| [docs/acceptance.md](docs/acceptance.md) | 逐条验收 PASS/FAIL 与真机证据 |
| [docs/ui-spec.md](docs/ui-spec.md) | A2 设计规范 v1.0（**已被 v2 双风格重构取代，保留为历史参考**） |
| [docs/rpc-probe.md](docs/rpc-probe.md) | RPC 实测报文与文档差异 |
| [docs/progress.md](docs/progress.md) | 里程碑与 commit 记录 |
| [issues/INDEX.md](issues/INDEX.md) | issue 列表与依赖图 |

## 6. 构建

```powershell
# Windows / PowerShell（注意：必须前台运行，后台任务会让 Gradle 文件锁失败）
# ⚠️ 必须先钉 JDK 22：PATH 上的 Oracle JDK 27 会打断 Gradle 的 jlink/JdkImageTransform，
#    构建会失败（横幅只给一段 AGP 提示，容易误判）。phase-81 真机交付轮踩过。
$env:JAVA_HOME="C:\Program Files\Java\jdk-22"
$env:GRADLE_OPTS="-Dorg.gradle.workers.max=1 -Dorg.gradle.vfs.watch=false"
cd app

# 合并后（2026-10-09 起）：单包构建，**不再带 --flavor**
flutter build apk --release --target-platform=android-arm64

# 产物：build/app/outputs/flutter-apk/app-release.apk（约 68.9MiB / 72.2MB：子集字体 ~16MB + 内置 npm 资产 3.39MB）
# 镜像构建若报 pub.dev 不可达：先 `flutter pub get --offline`，之后加 `--no-pub`
```

debug 构建把 `--release` 换成 `--debug`。签名配置读 `app/android/key.properties`
（gitignore），keystore 在 `releases/pipocket-release.keystore`（gitignore，**请自行备份**）。

⚠️ **更新引擎资产（`pi.tgz` / 内嵌 so）时必须同步 bump `app/assets/engine/engine_manifest.json`
的 `assetVersion`**（ISSUE-032）。否则升级 APK 后 `assetsStatus()` 认为版本没变，
老用户会继续跑旧 pi 且毫无提示。

⚠️ **加/换动态库时文件名必须等于 ELF 里的 `DT_NEEDED` 名字**，不要照抄 Debian 的
版本号命名（ISSUE-044：`libiconv.so` 被存成 `libiconv.so.2`，导致内置 bash 全废）。
提交前跑一次守护脚本：

```powershell
dart run tools/check-engine-libs.dart   # 校验文件名/SONAME/DT_NEEDED 自洽
```

## 7. 声明

- 基于 MIT 开源项目 pi（`@earendil-works/pi-coding-agent`）构建，**非官方客户端**，不使用 pi 官方 logo。
- 界面固定中文，不收集任何遥测；凭证与会话数据全部留在本机。

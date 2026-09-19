# PiPocket

安卓端图形界面 Pi Agent 客户端（Flutter）＋ 电脑端 Node 桥接。操控电脑上已安装的
[pi coding agent](https://github.com/badlogic/pi-mono)（`@earendil-works/pi-coding-agent`，MIT）。

> 非官方客户端：基于 MIT 开源项目 pi 构建，与 pi 官方无关，不使用官方 logo。
> 手机端不持有任何 API Key；Key 只存在于电脑端 `~/.pi/agent/auth.json`。

```mermaid
flowchart LR
    APP["PiPocket App (Android)"] <-- REST 管理 + WS 转发 --> BR["bridge (Node, 局域网)"]
    BR <-- JSONL stdin/stdout --> PI["pi --mode rpc"]
```

## 三步使用（B1 纯本机形态，终稿在批次4补全；当前批次2为静态预览）

```text
1. 平板：安装 PiPocket APK（引擎已内嵌，无需电脑/Termux）
2. 引擎页：一次性录入 API Key（存本机私有目录），选工作目录
3. 对话：新建/继续会话 → 提问 → 查看工具调用
```

> 历史说明：早期设计为"App ↔ 电脑桥接"（含扫码配对），2026-09-20 拍板改为纯本机单 APK 后，
> 二维码/配对 token 已移除；远程操控电脑降级为后续可选迭代。见 docs/PRD.md §9。

## 目录树（规划）

```text
pipocket/
├── app/          Flutter 应用（批次2搭建）
├── bridge/       Node 桥接（批次3搭建）
├── design/       mockup 与设计稿
├── docs/         PRD / ui-spec / 验收 / 安装 / 进度 / RPC 实测记录
├── issues/       本地 issue（非 GitHub）
└── releases/     签名 APK（批次4）
```

| 文档 | 说明 |
|------|------|
| [docs/PRD.md](docs/PRD.md) | A1 产品需求：页面、数据结构、交互、pi 功能→界面映射表（42 项全量） |
| [docs/rpc-probe.md](docs/rpc-probe.md) | 第 0 步 RPC 实测报文与文档差异 |
| [issues/INDEX.md](issues/INDEX.md) | A3 issue 列表与依赖 |
| [docs/progress.md](docs/progress.md) | 进度与 commit 记录 |

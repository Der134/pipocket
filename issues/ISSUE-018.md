# ISSUE-018 — 引擎资产打包与裁剪 + App 内解压 + 通信实测

> 状态：**PASS** ｜ 2026-09-20 ｜ 前置：ISSUE-017 闸门 A/B/C 全过

## 【做什么】

把 pi 运行集裁剪后打进 APK 资产，App 首次启动解压到私有目录；真机完成
deepseek-v4-flash + thinking off 的完整问答通信实测。

## 【验收标准】

- [x] node_modules 393MB → 59MB（裁剪比例 85%），pi.tgz 仅 11.5MB
- [x] APK 130MB（含 node 引擎、依赖库、pi 运行集、Flutter 应用）
- [x] App 内「安装引擎资产」按钮解压成功（uiautomator 自动化点击验证）
- [x] 沙盒内 `pi --version` = 0.85.1（App 私有目录运行，无 Termux/无电脑）
- [x] 通信实测：set_model deepseek-v4-flash → set_thinking_level off → prompt → 回答"2"，cost $0.00021

## 【被什么阻塞】

ISSUE-017（已完成）。

## 裁剪清单（原则：构建期/非本平台/未用供应商一律剔除）

| 剔除 | 理由 |
|------|------|
| `@esbuild/*` ×25 + esbuild（约 280MB） | 纯构建期二进制，运行时永不加载 |
| `@aws-sdk/*` + `@smithy/*` | Bedrock 供应商，懒加载未触发（用户用 DeepSeek） |
| `@mariozechner/clipboard-*` 全平台 | 剪贴板原生模块，Android 本就不支持（官方 termux.md 明示） |
| `@types/*`、`@rollup/*`、photon-node | 类型声明/打包器/图像处理（图片附件 MVP 后补测） |
| 全部包内 `*.md` `*.map` `docs/` `test*` | 非运行时文件 |

**保留**：@google/genai、openai、@anthropic-ai/sdk、undici、typebox、jiti、highlight.js、
pi-ai/pi-agent-core/pi-tui 等 96 个顶层包（7,863 文件，59MB）。

## 通信实测记录（真机 shell 上下文，4 轮迭代）

1. ~~printf 管道转义失败~~ → 输入/输出改落设备文件
2. stdin 提前 EOF 截断流式 → `(cat …; sleep 60)` 保持管道
3. set_model 被 prompt 抢跑（用了 pro，cost $0.00199）→ head/tail 分段 + sleep 3 时序
4. **PASS 轮**：`"2"`、model=deepseek-v4-flash、in=1495 out=1（无 reasoning token = off 生效）、
   cost=$0.00021（flash 定价 ✓）
5. 设备侧需要的配置文件：`pihome/models-store.json`（模型目录缓存，已进 APK 资产）、
   `pihome/auth.json`（key，ISSUE-020 录入页提供）

## 沙盒内链路（App uiautomator 自动化点击验证）

```text
[安装引擎资产] → files/pi-apk/{dist,node_modules} + files/pihome/models-store.json
[运行] → exit=0 stdout: node-in-sandbox OK v26.4.0 arm64
       → pi --version exit=0 stdout=0.85.1
```

## 遗留到后续 issue

- ISSUE-019：pi 服务化（常驻 RPC 会话、事件流转发、崩溃重启）——资产与执行链路已通，剩工程化
- ISSUE-020：key 录入页写 auth.json（本轮测试用 adb 推送，发布路径走录入页）
- 图片附件（photon 被裁）需要时恢复该包（+2.3MB）

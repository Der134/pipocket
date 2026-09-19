# ISSUE-020 — key 录入页 + auth.json 写入

> 状态：**PASS** ｜ 2026-09-20 ｜ 前置：ISSUE-019

## 【做什么】

引擎页提供 API Key 一次性录入（obscure 输入框 + 保存），写入 App 私有目录
`files/pihome/auth.json`（格式与 pi 官方一致：`{"deepseek":{"type":"api_key","key":…}}`），
状态行只展示"已配置的供应商名"，绝不回显 key。

## 【验收标准】

- [x] 保存后凭证状态显示"deepseek ✅ 已配置"（真机验证）
- [x] 写入路径与引擎 PI_CODING_AGENT_DIR 一致，pi 启动即取用
- [x] key 不出现在任何日志/截图/文档（本 issue 的 adb 验证用文件推送模拟，与 UI 写入同路径同格式）
- [x] E2E：录入 key → 启动引擎 → 聊天页真实问答成功（与 ISSUE-019 联测）

## 【被什么阻塞】

ISSUE-019（已完成）。

## 说明

- MVP 固定 deepseek 供应商；多供应商管理（模型映射表 #36/#37）在设置页接线时扩展。
- 发布后用户换 key = 引擎页重新粘贴保存即可（覆盖写）。

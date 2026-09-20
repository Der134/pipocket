# ISSUE-023 内嵌 Node 执行 pi CLI（桥接代理类功能）

## 做什么

PRD §5 里标记为〔桥接代理〕的一组设置项当前只有灰字占位，无实际功能。
B1 架构下没有外部电脑代理，等价实现是**在 App 内嵌的 Node 里直接跑 pi CLI**，
把 stdout/stderr 流回 UI（不需要 RPC，走一次性 exec）。

要落地的操作：

1. **扩展 / 技能 / 包管理**：`pi install <pkg>`、`pi remove <pkg>`、`pi list`
   （设置页「扩展与技能」分组里现在是占位说明的三个按钮）。
2. **检查更新**：`pi --version` / 更新检查（设置页「关于」分组的占位项）。
3. **llama.cpp 本地模型**：`pi config` 或对应 CLI 子命令（设置页 llama 分组）。

技术要点：

- 复用 `EngineService` 已建立的沙盒内 node 执行通道（ISSUE-018/021 已验证可行），
  但**不能复用 EngineService 的 JSONL/RPC 通道**（那是长驻 --mode rpc 进程）；
  需要新增一条「一次性 CLI 执行」路径：`Process.start(node, [piEntry, ...args])`
  → 收集 stdout/stderr → 退出码 → 回 UI。
- 长耗时操作（install）需要进度反馈，考虑流式读取 stdout 逐行回 UI。
- 失败时把 stderr 原文展示出来（不要吞掉），这类命令的报错信息就是诊断依据。

## 验收标准

- [ ] 新增 CLI 执行通道（一次性进程 + 输出流式回传 + 退出码）
- [ ] 设置页「扩展与技能」：安装 / 移除 / 列表三个操作真实可用（真机跑通一次 install 与 list）
- [ ] 设置页「关于」：能显示真实 pi 版本号（不再是硬编码或占位）
- [ ] 失败场景：故意装一个不存在的包 → UI 展示 pi 的原始 stderr，不白屏不卡死
- [ ] dart analyze 零问题；真机验证

## 被什么阻塞

无（ISSUE-018/021 已 PASS，沙盒内 node 执行通道已验证）。
建议在 ISSUE-022 之后做——ISSUE-022 会顺带把 key 注入与首启引导修好，
本 issue 的真机验证更顺。

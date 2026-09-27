/**
 * phase-78 平板端补验夹具：ISSUE-056 清单里**从无验证记录**的几项。
 *
 * 与 uidemo.ts 的区别：uidemo 只覆盖 select/confirm/input + setStatus/setWidget 的
 * 「写入」；本夹具补 ① notify 三色 ② setTitle（Android 无终端标题 → 应落引擎页卡）
 * ③ set_editor_text（应落到聊天输入框）④ setStatus/setWidget 的**清除**语义
 * ⑤ confirm 的「取消」路径（应回 false，agent 不挂）。
 *
 * 每一步都 try/catch 并把结果拼进 notify，这样即使某个 ctx.ui 方法在 0.87.1 上
 * 名字不对，也能从通知里看到 `xxx=ERR:...`，而不是整个 handler 静默炸掉。
 *
 * 用法：设置 → 扩展与技能 → 扩展（启动）→ 添加扩展文件 → 选本文件 → 重启引擎，
 * 然后在聊天里敲 `/uidemo2`（扩展命令，零模型调用）。
 */
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
	pi.registerCommand("uidemo2", {
		description: "phase-78 补验：notify 三色 / setStatus / setWidget / setTitle / set_editor_text / cancel",
		handler: async (_args, ctx) => {
			const mark: string[] = [];
			// phase-78：先等 4 秒再动 UI——给"发送后切到别的 Tab"留出确定性的窗口，
			// 否则弹窗在几百毫秒内就出现，跨 Tab 可达性只能靠抢时间，不可重复。
			await new Promise((r) => setTimeout(r, 4000));
			const step = async (name: string, fn: () => any) => {
				try {
					await fn();
					mark.push(`${name}=ok`);
				} catch (e: any) {
					mark.push(`${name}=ERR:${e?.message ?? e}`);
				}
			};

			// ① notify 三色（info / warn / error）
			ctx.ui.notify("uidemo2: 这是 info", "info");
			ctx.ui.notify("uidemo2: 这是 warn", "warn");
			ctx.ui.notify("uidemo2: 这是 error", "error");

			// ② 写入类：setStatus / setWidget / setTitle / set_editor_text
			await step("setStatus", () => ctx.ui.setStatus("uidemo2", "K1-状态-已写入"));
			await step("setWidget", () => ctx.ui.setWidget("uidemo2", ["W1-line-1", "W1-line-2"]));
			await step("setTitle", () => (ctx.ui as any).setTitle("TITLE-MARKER-7788"));
			await step("setEditorText", () => (ctx.ui as any).setEditorText("EDITOR-MARKER-8899"));
			ctx.ui.notify(`uidemo2 步骤: ${mark.join(" | ")}`, "info");

			// ③ confirm 的「取消」路径：点取消应回 false
			const ok = await ctx.ui.confirm("uidemo2 confirm", "请点「取消」以验证 cancelled 路径");
			ctx.ui.notify(`uidemo2 confirm 返回 ${ok}`, "info");

			// ④ 清除语义：statusText / widgetLines 传 undefined → 桥应删键
			await step("clearStatus", () => ctx.ui.setStatus("uidemo2", undefined as any));
			await step("clearWidget", () => ctx.ui.setWidget("uidemo2", undefined as any));
			ctx.ui.notify("uidemo2: 已请求清除 status/widget，结束", "info");
		},
	});
}

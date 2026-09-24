/**
 * ISSUE-056 验收夹具：PiPocket extension_ui 桥端到端测试。
 *
 * 用法：放到工作区 `.pi/extensions/uidemo.ts`（项目信任开关需打开）。
 * 触发：聊天里让模型执行 `echo uidemo` 的 bash 命令 —— tool_call 钩子会依次弹
 * select → confirm → input 三个对话框，验证 App 应答后 agent 不挂。
 * （/uidemo 命令注册同时保留，等 local_commands 转发（issue E 段）落地后可直接敲。）
 */
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
	pi.registerCommand("uidemo", {
		description: "PiPocket extension_ui 桥验收（select/confirm/input/notify）",
		handler: async (_args, ctx) => {
			await runDialogs(ctx);
		},
	});

	pi.on("tool_call", async (event, ctx) => {
		if (event.toolName !== "bash") return undefined;
		const command = event.input.command as string;
		if (!/\becho\s+uidemo\b/.test(command)) return undefined;
		if (!ctx.hasUI) return { block: true, reason: "no UI in this mode" };

		ctx.ui.notify("uidemo: tool_call 钩子已触发", "info");
		await runDialogs(ctx);
		return { block: true, reason: "uidemo 对话框链路已走完（这是预期结果，不是错误）" };
	});
}

async function runDialogs(ctx: any): Promise<void> {
	const pick = await ctx.ui.select("uidemo select", ["选项A", "选项B"]);
	const ok = await ctx.ui.confirm("uidemo confirm", "confirm 弹窗正常吗？");
	const text = await ctx.ui.input("uidemo input", "随便输点什么");
	ctx.ui.setStatus("uidemo", `select=${pick ?? "cancelled"}`);
	ctx.ui.setWidget("uidemo", ["--- uidemo widget ---", `select=${pick}`, `confirm=${ok}`, `input=${text ?? "(cancelled)"}`]);
	ctx.ui.notify(`uidemo 完成：select=${pick ?? "cancelled"} confirm=${ok} input=${text ?? "(cancelled)"}`, "info");
}

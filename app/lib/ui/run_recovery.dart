import 'package:flutter/material.dart';
import '../engine_service.dart';
import '../engine_log.dart';

Future<bool> confirmStopAndSwitch(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('停止引擎并切换'),
      content: const Text('当前任务尚未确认结束。将停止旧引擎，在新进程中切换；未完成的生成会中断。'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('停止引擎并切换')),
      ],
    )) == true;

Future<void> showRunRecovery(BuildContext context, EngineService service) async {
  final token = service.sessionToken;
  final stop = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
    title: const Text('未确认停止'),
    content: Text(service.recoveryReason ?? '尚未确认引擎已结束。等待期间不能发送消息或切换会话。'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('继续等待')),
      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('停止引擎')),
    ],
  ));
  if (stop != true || !context.mounted || token != service.sessionToken) return;
  try { await service.stop(); }
  catch (error) {
    if (service.sessionToken.stopIntent == token.stopIntent + 1) {
      service.recordRecoveryFailure('引擎停止未完成：$error');
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(redactForUi(error))));
    }
  }
}

class RunRecoveryBanner extends StatelessWidget {
  const RunRecoveryBanner({super.key, required this.service});
  final EngineService service;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: service.runBarrierVersion,
    builder: (context, _, _) => service.runUnknown
        ? TextButton.icon(
            key: const ValueKey('run-recovery'),
            onPressed: () => showRunRecovery(context, service),
            icon: const Icon(Icons.warning_amber_rounded),
            label: const Text('未确认停止 · 查看恢复选项'),
          )
        : const SizedBox.shrink(),
  );
}

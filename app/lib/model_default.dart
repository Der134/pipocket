/// 默认模型的持久化口径（纯逻辑，无 Flutter 依赖，可 `dart run` 单测）。
///
/// 背景（2026-10-11 真机，v1.2.48）：UI 里选的模型**不跨引擎/App 重启保留** ——
/// 根因是 pi 的 RPC `set_model` 调 `session.setModel(model)` **没带 `{persist:true}`**
/// （`dist/modes/rpc/rpc-mode.js:371`），所以默认模型从不落盘；
/// 而 pi 真正读取的默认值是 `<agentDir>/settings.json` 的 **`defaultProvider` + `defaultModel`**
/// （`dist/core/settings-manager.js:99,506-523`）。
///
/// 因此 App 侧的固化路径 = 用户显式选择模型后，把这两个顶层键合并写回 `settings.json`
/// （走 `SettingsManager.writeSettings`，符合 AGENTS §5.1「配置写入必须走 SettingsManager」）。
library;

/// 写回 `settings.json` 的补丁（两个顶层键，浅层合并由 SettingsManager 负责）。
Map<String, dynamic> defaultModelPatch(String provider, String modelId) => {
      'defaultProvider': provider,
      'defaultModel': modelId,
    };

/// 从 settings.json 读出「默认模型」显示标签：`provider/modelId`（缺项自动省略；都缺 ⇒ 空串）。
String defaultModelLabel(Map<String, dynamic> settings) {
  final provider = '${settings['defaultProvider'] ?? ''}'.trim();
  final model = '${settings['defaultModel'] ?? ''}'.trim();
  if (model.isEmpty) return '';
  return provider.isEmpty ? model : '$provider/$model';
}

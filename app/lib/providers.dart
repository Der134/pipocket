/// pi 支持的模型供应商目录（依据 https://pi.dev/docs/latest/providers 与 /models）。
///
/// 仅收录「API Key 可录入」的供应商；OAuth 订阅类（Codex / Claude Pro /
/// GitHub Copilot / xAI 订阅 / OpenRouter OAuth / Vertex ADC / llama.cpp）
/// 需要交互式登录或本机路由，App 内不支持，见 [oauthOnlyNote]。
///
/// 凭证写 pihome/auth.json：`{ "<id>": { "type": "api_key", "key": "...", "env": {...} } }`
/// baseUrl 覆盖写 pihome/models.json：`{ "providers": { "<id>": { "baseUrl": "..." } } }`
/// （同名覆盖内置供应商时内置模型全部保留，仅改路由 —— pi 文档明示语义）。
library;

/// 供应商额外参数字段（写入 auth.json 该供应商条目的 env 对象）。
class EnvField {
  final String key; // 环境变量名，如 CLOUDFLARE_ACCOUNT_ID
  final String label; // 界面显示名
  final String hint;
  const EnvField(this.key, this.label, this.hint);
}

class ProviderSpec {
  /// auth.json / models.json 的供应商键名（也是 pi 内部 provider id）
  final String id;
  final String name; // 显示名
  final String keyHint; // key 输入框提示
  final List<EnvField> extraEnv; // 供应商特有参数（无则为空）
  final String? note; // 特殊说明（如 Bedrock 用 AWS 凭证）
  const ProviderSpec(this.id, this.name, this.keyHint,
      {this.extraEnv = const [], this.note});
}

const List<ProviderSpec> kProviders = [
  ProviderSpec('deepseek', 'DeepSeek', 'sk-…'),
  ProviderSpec('anthropic', 'Anthropic (Claude)', 'sk-ant-…'),
  ProviderSpec('openai', 'OpenAI', 'sk-…'),
  ProviderSpec('google', 'Google Gemini', 'AIza…'),
  ProviderSpec('azure-openai-responses', 'Azure OpenAI (Responses)', 'Azure key…',
      extraEnv: [
        EnvField('AZURE_OPENAI_RESOURCE_NAME', '资源名', '如 my-resource（与 Base URL 二选一）'),
      ],
      note: '端点也可用下方 Base URL（AZURE_OPENAI_BASE_URL 等价），自动归一化 /openai/v1'),
  ProviderSpec('xai', 'xAI (Grok)', 'xai-…'),
  ProviderSpec('openrouter', 'OpenRouter', 'sk-or-…'),
  ProviderSpec('mistral', 'Mistral', '…'),
  ProviderSpec('groq', 'Groq', 'gsk_…'),
  ProviderSpec('cerebras', 'Cerebras', 'csk-…'),
  ProviderSpec('nvidia', 'NVIDIA NIM', 'nvapi-…'),
  ProviderSpec('huggingface', 'Hugging Face', 'hf_…'),
  ProviderSpec('fireworks', 'Fireworks', 'fw_…'),
  ProviderSpec('together', 'Together AI', '…'),
  ProviderSpec('baseten', 'Baseten', '…'),
  ProviderSpec('vercel-ai-gateway', 'Vercel AI Gateway', '…'),
  ProviderSpec('cloudflare-ai-gateway', 'Cloudflare AI Gateway', 'Cloudflare API key…',
      extraEnv: [
        EnvField('CLOUDFLARE_ACCOUNT_ID', 'Account ID', 'Cloudflare 账户 ID'),
        EnvField('CLOUDFLARE_GATEWAY_ID', 'Gateway ID', 'AI Gateway 实例 ID'),
      ]),
  ProviderSpec('cloudflare-workers-ai', 'Cloudflare Workers AI', 'Cloudflare API key…',
      extraEnv: [
        EnvField('CLOUDFLARE_ACCOUNT_ID', 'Account ID', 'Cloudflare 账户 ID'),
      ]),
  ProviderSpec('amazon-bedrock', 'Amazon Bedrock', 'AWS Bearer Token / Access Key…',
      extraEnv: [
        EnvField('AWS_REGION', '区域', '如 us-east-1'),
      ],
      note: '也可用 AWS Profile/AK-SK（填入 key 框）；代理端点用下方 Base URL'),
  ProviderSpec('zai', 'ZAI Coding Plan（国际）', '…'),
  ProviderSpec('zai-coding-cn', 'ZAI Coding Plan（中国）', '…'),
  ProviderSpec('opencode', 'OpenCode Zen', '…'),
  ProviderSpec('opencode-go', 'OpenCode Go', '…'),
  ProviderSpec('radius', 'Radius', '…'),
  ProviderSpec('kimi-coding', 'Kimi For Coding', 'sk-…'),
  ProviderSpec('minimax', 'MiniMax', '…'),
  ProviderSpec('minimax-cn', 'MiniMax（中国）', '…'),
  ProviderSpec('qwen-token-plan', 'Qwen Token Plan', 'sk-sp-…'),
  ProviderSpec('qwen-token-plan-individual', 'Qwen Token Plan（个人版）', 'sk-sp-…'),
  ProviderSpec('qwen-token-plan-cn', 'Qwen Token Plan（中国）', 'sk-sp-…'),
  ProviderSpec('xiaomi', 'Xiaomi MiMo', '…'),
  ProviderSpec('xiaomi-token-plan-cn', 'Xiaomi MiMo Token（华北）', '…'),
  ProviderSpec('xiaomi-token-plan-ams', 'Xiaomi MiMo Token（阿姆斯特丹）', '…'),
  ProviderSpec('xiaomi-token-plan-sgp', 'Xiaomi MiMo Token（新加坡）', '…'),
  ProviderSpec('ant-ling', 'Ant Ling', '…'),
];

/// OAuth / 特殊登录类供应商：App 内无法完成（需要浏览器交互或本机服务），
/// 仅在此说明，不出现在录入列表。
const String oauthOnlyNote =
    '以下供应商需要交互式登录，App 内不支持：ChatGPT Codex 订阅、Claude Pro/Max 订阅、'
    'GitHub Copilot、xAI/X 订阅、OpenRouter OAuth、Google Vertex（ADC）、llama.cpp（本地路由）。';

ProviderSpec providerById(String id) =>
    kProviders.firstWhere((e) => e.id == id, orElse: () => kProviders.first);

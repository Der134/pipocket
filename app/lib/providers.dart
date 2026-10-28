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
  ProviderSpec('meta', 'Meta (Muse Spark)', 'Meta API Key…',
      note: '0.86.1+ 支持；订阅交互式登录（/login meta）仅桌面端，App 用 API Key'),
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
  // ISSUE-024：Kimi / Moonshot 的三个产品线是「独立产品、Key 不通用」，
  // 但名字极像，用户极易把开放平台的 key 录到 kimi-coding 上（端点是 Kimi Code
  // 订阅专用，只认 OAuth Bearer），表现为稳定 401。这里把区分写进 keyHint。
  ProviderSpec('kimi-coding', 'Kimi For Coding（订阅专用）', '订阅 OAuth 令牌，非开放平台 key',
      note: '⚠️ 此端点为 Kimi Code 会员订阅专用（自 pi 1.3.0 起为 https://api.kimi.com/coding/v1，'
          'Chat Completions 协议），只接受会员订阅的 OAuth 令牌，**不接受**开放平台 API key。'
          '如果你在 models.json 里覆盖过 baseUrl，**必须补上 /v1**；'
          '如果你在 platform.kimi.com 控制台创建过 key，请改用下面的「Kimi 开放平台（Moonshot）」两家。'),
  ProviderSpec('moonshotai-cn', 'Kimi 开放平台（Moonshot 中国站）', 'sk-…',
      note: '端点 https://api.moonshot.cn/v1，按量付费。'
          '对应 platform.kimi.com 控制台创建的 key（中国站账户、余额、key 与 .ai 国际站相互隔离）。'),
  ProviderSpec('moonshotai', 'Kimi 开放平台（Moonshot 国际站）', 'sk-…',
      note: '端点 https://api.moonshot.ai/v1，按量付费。'
          '对应 platform.kimi.ai 控制台创建的 key。'),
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

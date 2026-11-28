/// Proxy that holds the model API keys. No keys live in the app or the repo.
const String kDefaultProxyUrl = 'https://nitrocode-proxy.atoons-fb9ec9.workers.dev';

const List<String> kModels = [
  'auto',
  'nvidia/nemotron-3-ultra-550b-a55b:free',
  'google/gemma-4-26b-a4b-it:free',
  'google/gemma-4-31b-it:free',
  'openrouter/free',
];

const String kSystemPrompt =
    'You are NitroCode AI, a helpful assistant for programmers. Reply in the '
    'language the user writes in (Arabic by default). Put code in fenced '
    'markdown blocks with the language name.';

const String kCodePrompt =
    'You are NitroCode AI in code mode. Give complete, working code in fenced '
    'blocks with the language name, then a short explanation in the user\'s language.';

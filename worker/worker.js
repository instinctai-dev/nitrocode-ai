// NitroCode proxy: holds the OpenRouter keys as Worker secrets (KEY1..KEY3).
// The app sends {model, messages}; this tries keys and free models until one answers.
const MODELS = [
  'nvidia/nemotron-3-ultra-550b-a55b:free',
  'google/gemma-4-26b-a4b-it:free',
  'google/gemma-4-31b-it:free',
  'openrouter/free',
];
const VISION = [
  'google/gemma-4-26b-a4b-it:free',
  'nvidia/nemotron-3.5-super-vl:free',
  'google/gemma-4-31b-it:free',
  'openrouter/free',
];
const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-headers': 'content-type, x-app-token',
  'access-control-allow-methods': 'POST, OPTIONS',
};
const json = (o, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json', ...CORS } });

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return new Response(null, { headers: CORS });
    const url = new URL(req.url);
    if (url.pathname !== '/chat' || req.method !== 'POST') return json({ ok: true, name: 'nitrocode-proxy' });
    if (!env.APP_TOKEN || req.headers.get('x-app-token') !== env.APP_TOKEN) return json({ error: 'unauthorized' }, 401);
    let body;
    try { body = await req.json(); } catch { return json({ error: 'bad json' }, 400); }
    const messages = [...(body.system ? [{ role: 'system', content: String(body.system).slice(0, 4000) }] : []), ...(body.messages || []).slice(-30)];
    if (!messages.length) return json({ error: 'no messages' }, 400);
    const keys = [env.KEY1, env.KEY2, env.KEY3].filter(Boolean);
    const start = Math.floor(Math.random() * keys.length);
    const hasImage = messages.some((m) => Array.isArray(m.content));
    const pool = hasImage ? VISION : MODELS;
    const wanted = !hasImage && body.model && body.model !== 'auto' ? [body.model, ...pool] : pool;
    for (const model of [...new Set(wanted)]) {
      for (let i = 0; i < keys.length; i++) {
        const key = keys[(start + i) % keys.length];
        try {
          const r = await fetch('https://openrouter.ai/api/v1/chat/completions', {
            method: 'POST',
            headers: { authorization: 'Bearer ' + key, 'content-type': 'application/json',
              'x-title': 'NitroCode AI' },
            body: JSON.stringify({ model, messages, max_tokens: 2000 }),
          });
          if (!r.ok) { if (r.status === 429 || r.status === 402) continue; else break; }
          const j = await r.json();
          const t = j.choices && j.choices[0] && j.choices[0].message && j.choices[0].message.content;
          if (t && t.trim()) return json({ model, choices: [{ message: { role: 'assistant', content: t } }] });
          break;
        } catch (e) { /* next */ }
      }
    }
    return json({ error: 'all models busy' }, 503);
  },
};

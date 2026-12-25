// Kadukuvara web proxy (Cloudflare Worker).
//
// Holds the Groq and Supadata keys so they never ship inside the website.
//
// Secrets (set with `npx wrangler secret put NAME`, never in code):
//   GROQ_API_KEY, SUPADATA_API_KEY, APP_PASSCODE
// Vars (in wrangler.toml):
//   ALLOWED_ORIGINS  comma-separated list of site origins allowed to call this
//   ALLOW_LOCALHOST  "true" lets `flutter run -d chrome` (http://localhost:PORT) call it
//
// Routes (POST, JSON):
//   /image  { "images": ["data:image/jpeg;base64,...", ...] }  -> recipe JSON
//   /url    { "url": "https://..." }                           -> recipe JSON

const GROQ_MODEL = 'qwen/qwen3.8-27b';
const MAX_IMAGES = 3; // Groq's limit for this model
const MAX_BODY_BYTES = 12 * 1024 * 1024;
const MAX_CONTENT_CHARS = 30000; // keeps very long transcripts from blowing up the prompt

const RECIPE_PROMPT = `Extract the recipe. Return ONLY valid JSON, no markdown:
{
  "title": "Recipe name",
  "ingredients": [{"qty": "2 cups", "name": "flour"}],
  "steps": ["Step one", "Step two"]
}
Rules: combine all content into one recipe, use "to taste" if qty missing, ignore unrelated text like timing/servings/descriptions.`;

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin') || '';
    const cors = corsHeaders(origin, env);

    try {
      if (request.method === 'OPTIONS') {
        return new Response(null, { status: 204, headers: cors });
      }
      if (request.method !== 'POST') throw new HttpError(405, 'Method not allowed');

      const missing = ['GROQ_API_KEY', 'SUPADATA_API_KEY', 'APP_PASSCODE'].filter(
        (name) => !env[name],
      );
      if (missing.length > 0) {
        // TEMPORARY while debugging: names only, never values. Remove once it works.
        throw new HttpError(500, `Server is not configured (missing or empty: ${missing.join(', ')})`);
      }
      if (!originAllowed(origin, env)) throw new HttpError(403, 'Forbidden');
      if (request.headers.get('X-App-Passcode') !== env.APP_PASSCODE) {
        throw new HttpError(401, 'Wrong passcode');
      }

      const length = Number(request.headers.get('Content-Length') || 0);
      if (length > MAX_BODY_BYTES) throw new HttpError(413, 'Request too large');

      let body;
      try {
        body = await request.json();
      } catch {
        throw new HttpError(400, 'Body must be JSON');
      }

      const path = new URL(request.url).pathname;
      let recipe;
      if (path === '/image') {
        recipe = await recipeFromImages(body?.images, env);
      } else if (path === '/url') {
        recipe = await recipeFromUrl(body?.url, env);
      } else {
        throw new HttpError(404, 'Not found');
      }
      return json(recipe, 200, cors);
    } catch (err) {
      const status = err instanceof HttpError ? err.status : 500;
      const message = err instanceof HttpError ? err.message : 'Something went wrong';
      return json({ error: message }, status, cors);
    }
  },
};

// ── Access control ─────────────────────────────────────────────────

function originAllowed(origin, env) {
  if (!origin) return false;
  const allowed = (env.ALLOWED_ORIGINS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  if (allowed.includes(origin)) return true;
  if (env.ALLOW_LOCALHOST === 'true' && /^http:\/\/localhost:\d+$/.test(origin)) return true;
  return false;
}

function corsHeaders(origin, env) {
  const headers = {
    Vary: 'Origin',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, X-App-Passcode',
    'Access-Control-Max-Age': '86400',
  };
  if (originAllowed(origin, env)) headers['Access-Control-Allow-Origin'] = origin;
  return headers;
}

function json(data, status, cors) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json', ...cors },
  });
}

// ── Image recipes ──────────────────────────────────────────────────

async function recipeFromImages(images, env) {
  if (!Array.isArray(images) || images.length === 0) {
    throw new HttpError(400, 'No images provided');
  }
  if (images.length > MAX_IMAGES) {
    throw new HttpError(400, `At most ${MAX_IMAGES} images per recipe`);
  }
  const parts = images.map((url) => {
    if (typeof url !== 'string' || !url.startsWith('data:image/')) {
      throw new HttpError(400, 'Images must be data:image/... URLs');
    }
    return { type: 'image_url', image_url: { url } };
  });
  parts.push({ type: 'text', text: RECIPE_PROMPT });
  return callGroq(parts, env);
}

// ── URL recipes (same fallback order as the mobile app) ────────────

async function recipeFromUrl(url, env) {
  if (typeof url !== 'string' || !/^https?:\/\//i.test(url.trim())) {
    throw new HttpError(400, 'Provide a valid http(s) URL');
  }
  url = url.trim();
  const enc = encodeURIComponent(url);

  let text = '';

  let data = await supadataGet(`/v1/youtube/transcript?url=${enc}&text=true`, env);
  text = asText(data?.content);

  if (!text) {
    const id = encodeURIComponent(extractVideoId(url));
    data = await supadataGet(`/v1/youtube/video?id=${id}`, env);
    text = asText(data?.description);
  }
  if (!text) {
    data = await supadataGet(`/v1/metadata?url=${enc}`, env);
    text = asText(data?.description);
  }
  if (!text) {
    data = await supadataGet(`/v1/web/scrape?url=${enc}`, env);
    text = asText(data?.content) || asText(data?.text);
  }
  if (!text) {
    throw new HttpError(
      422,
      'No recipe content found. Try a video with captions or a description containing the recipe.',
    );
  }

  text = text.slice(0, MAX_CONTENT_CHARS);
  return callGroq(
    [
      {
        type: 'text',
        text: `Here is content from a cooking video. ${RECIPE_PROMPT}\n\nCONTENT:\n${text}`,
      },
    ],
    env,
  );
}

async function supadataGet(path, env) {
  try {
    const res = await fetch(`https://api.supadata.ai${path}`, {
      headers: { 'x-api-key': env.SUPADATA_API_KEY },
    });
    if (!res.ok) return null;
    return await res.json();
  } catch {
    return null;
  }
}

function asText(value) {
  return typeof value === 'string' ? value.trim() : '';
}

function extractVideoId(url) {
  try {
    const u = new URL(url);
    if (u.hostname.includes('youtu.be')) {
      return u.pathname.split('/').filter(Boolean)[0] ?? url;
    }
    return u.searchParams.get('v') ?? url;
  } catch {
    return url;
  }
}

// ── Groq ───────────────────────────────────────────────────────────

async function callGroq(parts, env) {
  const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${env.GROQ_API_KEY}`,
    },
    body: JSON.stringify({
      model: GROQ_MODEL,
      messages: [{ role: 'user', content: parts }],
      // Qwen can "think" before answering, so leave room for that plus the JSON.
      max_tokens: 4000,
      temperature: 0.1,
    }),
  });

  if (!res.ok) {
    throw new HttpError(502, `AI service error (${res.status})`);
  }
  const data = await res.json();
  const text = data?.choices?.[0]?.message?.content ?? '';
  return parseRecipe(text);
}

function parseRecipe(text) {
  const cleaned = String(text).replace(/<think>[\s\S]*?<\/think>/g, '');
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start === -1 || end <= start) {
    throw new HttpError(502, 'The AI reply did not contain a recipe. Try again.');
  }

  let raw;
  try {
    raw = JSON.parse(cleaned.slice(start, end + 1));
  } catch {
    throw new HttpError(502, 'The AI reply was not valid JSON. Try again.');
  }

  if (typeof raw.title !== 'string' || !Array.isArray(raw.ingredients) || !Array.isArray(raw.steps)) {
    throw new HttpError(502, 'The AI reply was missing recipe fields. Try again.');
  }

  // Coerce to plain strings so the app's `as String` casts never fail.
  return {
    title: raw.title,
    ingredients: raw.ingredients.map((i) => ({
      qty: String(i?.qty ?? ''),
      name: String(i?.name ?? ''),
    })),
    steps: raw.steps.map((s) => String(s)),
  };
}

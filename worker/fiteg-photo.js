/**
 * FitEG photo → dish candidates.
 *
 * The app posts a photo; this Worker asks Gemini for the dishes it can see and
 * returns them as JSON. The API key lives here as a Worker secret, never in the
 * APK. Calories are NOT computed here: the app matches these names against its
 * own food table and takes the macros from that row.
 *
 * POST /analyze   { "image": "<base64>", "mimeType": "image/jpeg" }
 * POST /image     { "prompt": "..." }  -> { "image": "<base64 png>", "mimeType": "image/png" }
 * POST /translate { "names": ["Cheese, cheddar", ...] }   up to 100 names
 * 200 { "items": [ { "en": "Cheese, cheddar", "ar": "جبنة شيدر" } ] }
 * 200 { "dishes": [ { "name_ar": "كشري", "name_en": "koshari", "confidence": 0.8, "portion_g": 350 } ] }
 * 4xx/5xx { "error": "code", "message": "..." }
 */

const MODEL = 'gemini-3.5-flash-lite';
const IMAGE_MODEL = 'gemini-2.5-flash-image';
const MAX_BYTES = 4 * 1024 * 1024;

const PROMPT = `You identify food from a photo for a nutrition app used in Egypt.
Return ONLY JSON: {"dishes":[{"name_ar":"...","name_en":"...","confidence":0.0,"portion_g":0}]}
Rules:
- Up to 3 dishes, most likely first. Use the Egyptian Arabic name when the dish is Egyptian (كشري، فول، طعمية، محشي، ملوخية، فتة، رقاق، مسقعة، بشاميل، حواوشي، فطير، بامية، صيادية، كوارع، ممبار، سمبوسة، كنافة، بسبوسة، أم علي).
- name_en is a plain English name of the same dish.
- confidence is 0..1 for that dish being in the photo.
- portion_g is the visible portion in grams, your best estimate for one serving.
- If there is no food in the photo, return {"dishes":[]}.
- No prose, no markdown, no code fences.`;

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'content-type',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...CORS },
  });
}

const TRANSLATE_PROMPT = `You translate US food-database names into the Arabic a shopper in Egypt would use.
Input: a JSON array of English food names (USDA style: "Cheese, cheddar", "Chicken, broilers or fryers, breast, meat only, raw").
Return ONLY JSON: {"items":[{"en":"<the input string, unchanged>","ar":"<Arabic name>"}]}
Rules:
- One item per input string, same order, same count. Never merge or drop.
- Keep the food itself, not a literal word-by-word rendering: "Cheese, cheddar" -> "جبنة شيدر"; "Chicken breast, raw" -> "صدور فراخ نيئة".
- Drop database noise (broilers or fryers, meat only, separable lean only, with salt, frozen, unprepared) unless it changes what the food is.
- Use Egyptian Arabic food words: فراخ، لحمة، رز، فول، عدس، جبنة، لبن، زبادي، عيش، مكرونة، بطاطس، طماطم، بصل، زيت، سكر.
- Brand names stay as they are, written in Arabic letters: "Coca-Cola" -> "كوكاكولا".
- If a name has no sensible Arabic, keep the English word inside the Arabic sentence rather than inventing a food.
- No prose, no markdown, no code fences.`;

async function translate(names, env) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`;
  const upstream = await fetch(url, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
    body: JSON.stringify({
      contents: [{ parts: [{ text: `${TRANSLATE_PROMPT}\n\nInput: ${JSON.stringify(names)}` }] }],
      generationConfig: { temperature: 0.1, responseMimeType: 'application/json' },
    }),
  });
  if (upstream.status === 429) return { status: 429, body: { error: 'quota', message: 'daily free quota is used up' } };
  if (!upstream.ok) {
    const text = await upstream.text();
    return { status: 502, body: { error: 'upstream_error', message: text.slice(0, 400) } };
  }
  const data = await upstream.json();
  const text = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') ?? '';
  let parsed;
  try {
    parsed = JSON.parse(text.replace(/^```json\s*|\s*```$/g, ''));
  } catch {
    return { status: 502, body: { error: 'unreadable', message: 'model did not return JSON' } };
  }
  const items = Array.isArray(parsed?.items)
    ? parsed.items
        .filter((i) => typeof i?.en === 'string' && typeof i?.ar === 'string')
        .map((i) => ({ en: i.en.slice(0, 200), ar: i.ar.slice(0, 200) }))
    : [];
  return { status: 200, body: { items } };
}

async function imagine(prompt, env) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${IMAGE_MODEL}:generateContent`;
  let upstream;
  try {
    upstream = await fetch(url, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: { responseModalities: ['IMAGE'] },
      }),
    });
  } catch (e) {
    return { status: 502, body: { error: 'upstream_unreachable', message: String(e) } };
  }
  const text = await upstream.text();
  if (upstream.status === 429) return { status: 429, body: { error: 'quota', message: 'daily free quota is used up', upstream: text.slice(0, 500) } };
  if (!upstream.ok) return { status: 502, body: { error: 'upstream_error', status: upstream.status, message: text.slice(0, 600) } };
  let data;
  try {
    data = JSON.parse(text);
  } catch {
    return { status: 502, body: { error: 'upstream_not_json', message: text.slice(0, 300) } };
  }
  const parts = (data?.candidates?.[0]?.content?.parts) ?? [];
  let b64 = '';
  let mime = 'image/png';
  for (const p of parts) {
    const blob = p?.inlineData ?? p?.inline_data;
    if (blob?.data) { b64 = blob.data; mime = blob.mimeType || blob.mime_type || mime; break; }
  }
  if (!b64) return { status: 502, body: { error: 'no_image', message: text.slice(0, 400) } };
  return { status: 200, body: { image: b64, mimeType: mime } };
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') return new Response(null, { headers: CORS });
    if (request.method !== 'POST') return json({ error: 'method', message: 'POST only' }, 405);
    if (!env.GEMINI_API_KEY) return json({ error: 'not_configured', message: 'GEMINI_API_KEY secret is missing' }, 503);

    let payload;
    try {
      payload = await request.json();
    } catch {
      return json({ error: 'bad_request', message: 'body must be JSON' }, 400);
    }
    if (new URL(request.url).pathname.endsWith('/imagine') || new URL(request.url).pathname.endsWith('/image')) {
      const prompt = typeof payload?.prompt === 'string' ? payload.prompt.trim() : '';
      if (!prompt) return json({ error: 'bad_request', message: 'prompt is required' }, 400);
      try {
        const out = await imagine(prompt, env);
        return json(out.body, out.status);
      } catch (e) {
        return json({ error: 'imagine_failed', message: String(e && e.stack ? e.stack : e).slice(0, 600) }, 500);
      }
    }

    if (new URL(request.url).pathname.endsWith('/translate')) {
      const names = Array.isArray(payload?.names) ? payload.names.filter((n) => typeof n === 'string' && n.trim()) : [];
      if (!names.length) return json({ error: 'bad_request', message: 'names[] is required' }, 400);
      if (names.length > 100) return json({ error: 'too_many', message: 'up to 100 names per call' }, 413);
      const out = await translate(names, env);
      return json(out.body, out.status);
    }

    const image = payload?.image;
    const mimeType = payload?.mimeType || 'image/jpeg';
    if (typeof image !== 'string' || image.length < 32) {
      return json({ error: 'bad_request', message: 'image (base64) is required' }, 400);
    }
    if (image.length * 0.75 > MAX_BYTES) {
      return json({ error: 'too_large', message: 'photo is larger than 4 MB' }, 413);
    }

    const url = `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`;
    let upstream;
    try {
      upstream = await fetch(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
        body: JSON.stringify({
          contents: [{ parts: [{ text: PROMPT }, { inline_data: { mime_type: mimeType, data: image } }] }],
          generationConfig: { temperature: 0.2, responseMimeType: 'application/json' },
        }),
      });
    } catch (e) {
      return json({ error: 'upstream_unreachable', message: String(e) }, 502);
    }

    if (upstream.status === 429) return json({ error: 'quota', message: 'daily free quota is used up' }, 429);
    if (!upstream.ok) {
      const text = await upstream.text();
      return json({ error: 'upstream_error', message: text.slice(0, 400) }, 502);
    }

    const data = await upstream.json();
    const text = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') ?? '';
    let parsed;
    try {
      parsed = JSON.parse(text.replace(/^```json\s*|\s*```$/g, ''));
    } catch {
      return json({ error: 'unreadable', message: 'model did not return JSON' }, 502);
    }
    const dishes = Array.isArray(parsed?.dishes) ? parsed.dishes.slice(0, 3).map((d) => ({
      name_ar: String(d?.name_ar ?? '').slice(0, 80),
      name_en: String(d?.name_en ?? '').slice(0, 80),
      confidence: Math.max(0, Math.min(1, Number(d?.confidence) || 0)),
      portion_g: Math.max(0, Math.min(2000, Number(d?.portion_g) || 0)),
    })) : [];
    return json({ dishes });
  },
};

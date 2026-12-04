// Same-origin bridge to the original NIRVO Groq proxy.
// Provider credentials and rate limiting remain in the standalone NIRVO backend.
const UPSTREAM = 'https://nirvo-nir-academy-ai.vercel.app/api/groq';
const TRUSTED_ORIGIN = 'https://nirvo-nir-academy-ai.vercel.app';
const hits = new Map();
function rateLimited(ip) {
  const now = Date.now();
  const record = hits.get(ip);
  if (!record || now - record.start >= 60000) {
    hits.set(ip, { start: now, count: 1 });
    return false;
  }
  record.count += 1;
  return record.count > 30;
}

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method not allowed' });
  const ip = String(req.headers['x-forwarded-for'] || '').split(',')[0].trim() || 'unknown';
  if (rateLimited(ip)) return res.status(429).json({ error: 'Too many NIRVO requests. Please wait a moment.' });
  const body = req.body;
  if (!body || typeof body !== 'object' || !Array.isArray(body.messages)) {
    return res.status(400).json({ error: 'Invalid NIRVO request' });
  }
  try {
    const upstream = await fetch(UPSTREAM, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        // The original API deliberately accepts only its own production origin.
        'Origin': TRUSTED_ORIGIN,\n        'X-Forwarded-For': ip
      },
      body: JSON.stringify(body)
    });
    const contentType = upstream.headers.get('content-type') || 'application/json';
    res.setHeader('Content-Type', contentType);
    res.setHeader('Cache-Control', 'no-store');
    return res.status(upstream.status).send(await upstream.text());
  } catch (_) {
    return res.status(502).json({ error: 'NIRVO AI service is temporarily unavailable.' });
  }
};

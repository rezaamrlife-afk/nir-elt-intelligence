// Same-origin bridge to the original NIRVO Groq proxy.
// Provider credentials and rate limiting remain in the standalone NIRVO backend.
const UPSTREAM = 'https://nirvo-nir-academy-ai.vercel.app/api/groq';
const TRUSTED_ORIGIN = 'https://nirvo-nir-academy-ai.vercel.app';

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method not allowed' });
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
        'Origin': TRUSTED_ORIGIN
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

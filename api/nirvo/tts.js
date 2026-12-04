// Same-origin bridge to the original NIRVO Gemini TTS proxy.
// Gemini credentials, voice selection and rate limiting remain in the standalone backend.
const UPSTREAM = 'https://nirvo-nir-academy-ai.vercel.app/api/tts';
const TRUSTED_ORIGIN = 'https://nirvo-nir-academy-ai.vercel.app';

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method not allowed' });
  const body = req.body;
  if (!body || typeof body.text !== 'string' || !body.text.trim() || body.text.length > 600) {
    return res.status(400).json({ error: 'Invalid NIRVO speech request' });
  }
  try {
    const upstream = await fetch(UPSTREAM, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'audio/wav',
        'Origin': TRUSTED_ORIGIN
      },
      body: JSON.stringify(body)
    });
    if (!upstream.ok) {
      const message = await upstream.text().catch(() => '');
      return res.status(upstream.status).json({
        error: message.slice(0, 300) || 'NIRVO speech generation failed.'
      });
    }
    const audio = Buffer.from(await upstream.arrayBuffer());
    res.setHeader('Content-Type', upstream.headers.get('content-type') || 'audio/wav');
    res.setHeader('Cache-Control', 'no-store');
    return res.status(200).send(audio);
  } catch (_) {
    return res.status(502).json({ error: 'NIRVO speech service is temporarily unavailable.' });
  }
};

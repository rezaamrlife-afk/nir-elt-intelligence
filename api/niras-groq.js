export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const body = typeof req.body === 'string' ? req.body : JSON.stringify(req.body ?? {});
  try {
    const upstream = await fetch('https://niras-nir-academy-ai.vercel.app/api/groq', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body
    });
    const payload = await upstream.text();
    res.status(upstream.status);
    res.setHeader('Content-Type', upstream.headers.get('content-type') || 'application/json');
    res.setHeader('Cache-Control', 'no-store');
    return res.send(payload);
  } catch (_) {
    return res.status(502).json({ error: 'The original NIRAS AI service is temporarily unavailable.' });
  }
}

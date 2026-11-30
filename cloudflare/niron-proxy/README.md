# NIRON API bridge for NIR Intelligence (Web)

This Worker belongs to **NIR Intelligence only**. It forwards three existing public NIRON API routes and does not access NIRON authentication, Supabase, Learning Lab, saved outputs, or learner data.

## Deploy

1. Sign in to Cloudflare and open **Workers & Pages**.
2. Create a Worker named `nir-intelligence-niron-proxy`.
3. Replace its starter code with `src/index.js` from this folder and deploy.
   - Alternatively, connect this repository and set the Worker root to `cloudflare/niron-proxy`.
4. Copy the deployed Worker URL, for example `https://nir-intelligence-niron-proxy.<your-subdomain>.workers.dev`.
5. In GitHub, open **Settings → Secrets and variables → Actions → Variables** for this repository.
6. Add repository variable:
   - Name: `NIRON_API_BASE_URL`
   - Value: the Worker URL, without a trailing slash.
7. Re-run the **Build NIR Intelligence** workflow on `main` after the integration PR is reviewed and merged.

## Routes

- `POST /api/grok`
- `POST /api/vocab`
- `POST /api/dictionary`

The Worker handles browser preflight requests and forwards POST requests to the existing NIRON Vercel API. The Groq key remains only in the existing NIRON server environment.

## Safety notes

- No files, settings, APIs, database tables, or user data in the original NIRON repository are changed.
- This bridge does not integrate NIRON login, Learning Lab, SRS, history, saved outputs, or cloud sync.
- The Worker accepts requests only from the NIR Intelligence GitHub Pages origin and limits request bodies to 24 KB. CORS origin checks are not authentication; public clients can spoof an Origin header. Before broad public launch, configure a Cloudflare rate-limiting rule for this Worker and monitor usage.
- Keep the original NIRON project independent. Do not add NIRON Supabase credentials or Groq keys to this repository or the Flutter app.

# Existing NIRON API bridge for NIR Intelligence

This Worker is the existing bridge used by the production NIR Intelligence app:

`https://niron-api-bridge.reza-amrlife.workers.dev`

**Update this Worker; do not create a second Worker.** Its deployed source must match `src/index.js` in this folder.

## Deploy the update

1. Sign in to Cloudflare and open **Workers & Pages**.
2. Open the existing Worker named **niron-api-bridge**.
3. Replace its script with the complete contents of [`src/index.js`](./src/index.js), then save and deploy.
   - Or, from this folder, run `npx wrangler deploy`. The `wrangler.toml` in this folder targets the existing Worker name.
4. In the Worker’s **Settings → Variables and Secrets**, verify that a secret named `GROQ_API_KEY` exists. It is used server-side by `POST /api/chat` and `POST /api/nirsim`. Do not paste it into source code, GitHub, or the Flutter app.
5. Optionally set `NIR_SIM_GROQ_MODEL` to a model supported by the Groq Chat Completions API. If unset, NIR SIM uses the existing default model.
6. Confirm the deployment is active.

## Routes

- `POST /api/grok`, `/api/vocab`, `/api/dictionary` — forward to the existing NIRON Vercel API.
- `POST /api/chat` — uses the Worker-side `GROQ_API_KEY` secret for shared NIR Intelligence chat.
- `POST /api/nirsim` — dedicated NIR SIM teaching-simulation API, with its own system prompt and optional `NIR_SIM_GROQ_MODEL` setting.

The first three routes continue to use the original NIRON server environment and its existing Groq key. The shared chat and dedicated NIR SIM routes call Groq directly through the Worker secret. No provider key is included in the web or mobile app.

## Production connection

The NIR Intelligence Vercel Production environment variable must be:

- Name: `NIRON_API_BASE_URL`
- Value: `https://niron-api-bridge.reza-amrlife.workers.dev`

This production variable has been added to the Vercel project and the production app has been redeployed.

## Allowed origins and safety

The Worker source explicitly allows the production Vercel origin `https://nir-elt-intelligence.vercel.app` as well as the NIR Intelligence GitHub Pages origin. Deploying the source update is required before the live Worker will accept the Vercel origin and the `/api/chat` route.

- The original `niron-nir-academy-ai` repository, its database, authentication, and user data are not changed.
- This bridge does not migrate NIRON login, Supabase data, Learning Lab, saved outputs, or cloud sync.
- CORS origin checks are not authentication. Configure Cloudflare rate limiting and monitor usage before a broad public launch.
- Keep all API keys in server-side secret storage only.

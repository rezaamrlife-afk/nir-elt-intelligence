# NIR SIM API Worker

This Worker is intentionally independent from `niron-api-bridge`.

## Deploy

From the repository root:

```sh
npx wrangler deploy --config cloudflare/nirsim-api/wrangler.toml
npx wrangler secret put GROQ_API_KEY --config cloudflare/nirsim-api/wrangler.toml
```

Set the Groq API key as a secret on **this Worker**. Do not reuse or modify the NIRON Worker configuration. The NIR SIM Worker optionally accepts `NIR_SIM_GROQ_MODEL`; otherwise it uses `openai/gpt-oss-120b`.

Expected endpoint:

```
https://nir-sim-api.reza-amrlife.workers.dev/api/nirsim
```

The Flutter service defaults to this endpoint. The `NIR_SIM_API_BASE_URL` compile-time define can override it for controlled environments.

## Supported tasks

- **NIR SIM classroom simulation** (the default when `task` is omitted): requires `level` A1–C1, a learner `profile`, and `messages`. Its existing scenario, role-play and teacher-evaluation behaviour is preserved.
- **NIR CEFR analysis** (`task: "cefr_analysis"`): accepts `inputType` (`Text` or `Vocabulary list`), optional `targetLevel` A1–C2, and `messages`. It uses a separate server-owned CEFR analysis prompt and returns evidence-led text/vocabulary analysis. Short samples are explicitly treated as low-confidence; this is diagnostic feedback, not an official CEFR examination.

Both tasks use this dedicated Worker and its existing server-side `GROQ_API_KEY`; the NIR SIM route remains isolated from NIRON. The CEFR task does not change NIR SIM's classroom simulation rules or validation.

## Isolation boundary

- NIR SIM requests are handled only by this Worker and its own Groq secret/configuration.
- This Worker does not proxy to the NIRON application or call NIRON endpoints.
- The existing `cloudflare/niron-proxy` source and NIRON routes are not changed by this separation.
- Allowlisted browser origin: `https://nir-elt-intelligence.vercel.app`.

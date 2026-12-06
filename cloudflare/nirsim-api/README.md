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

## Isolation boundary

- NIR SIM requests are handled only by this Worker and its own Groq secret/configuration.
- This Worker does not proxy to the NIRON application or call NIRON endpoints.
- The existing `cloudflare/niron-proxy` source and NIRON routes are not changed by this separation.
- Allowlisted browser origin: `https://nir-elt-intelligence.vercel.app`.

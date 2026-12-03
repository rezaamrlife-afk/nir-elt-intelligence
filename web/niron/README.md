# Integrated NIRON source

This directory contains an isolated copy of the original NIRON web application from `rezaamrlife-afk/niron-nir-academy-ai`.

- The standalone NIRON repository is not modified.
- The original UI, feature logic, and EN/FA/TR dictionaries are preserved in this copy.
- Only integration paths are scoped to `/niron/` and API calls use the existing NIRON API bridge Worker.
- The service worker cache is isolated and never clears NIR Intelligence or NIRVE caches.
- No original NIRON schema, migrations, or project settings are changed. The integrated source route uses the same existing NIRON API and Supabase project as the standalone app, so normal learner activity continues to use the same NIRON account data; no records are migrated, bulk-overwritten, or deleted.

The native Flutter NIRON workspace remains available in NIR Intelligence as well.

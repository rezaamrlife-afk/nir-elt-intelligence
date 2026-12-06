# NIR Intelligence

NIR Intelligence is a unified, responsive Flutter web/PWA and Android ELT workspace for NIR Academy.

**Production web app:** https://nir-elt-intelligence.vercel.app/

NIRAS is now a dedicated section that surfaces the original exam-authoring application. NIRA, NIRON, NIRVE and NIREV retain their independent workspaces and account/data boundaries; NIRVO remains its dedicated speaking workspace.

## Product structure

### Unified AI workspace

The shared chat selector contains General AI, NIR SIM and NIR CEFR Checker. NIR SIM uses its dedicated Cloudflare Worker route. NIR CEFR Checker uses a separate evidence-led CEFR analysis task on that same dedicated NIR SIM Worker; it does not fall back to generic chat. Existing historical chat records for retired module modes remain readable, while new work is routed to each module's dedicated workspace.

### NIRAS Exam Authoring workspace

NIRAS is surfaced as a dedicated module using the original production application rather than a partial rewrite. The full exam-authoring interface remains the source of truth:

- Original NIRAS email/password account, profile, password recovery and independent exam library.
- Block-based exam builder with sections, reading passages, writing/speaking tasks, rubrics and seven question types.
- Student/teacher preview, print/PDF and Word-compatible exports.
- AI question generation, Smart Fill and Reading/Writing/Speaking Skill Generator.
- Source-document ingestion from pasted text, PDF, DOCX and image files, including page-scope processing and question review.
- The original NIRAS app calls its own `/api/groq` route and uses its own Supabase project. No NIRAS credentials, API key or exam records are copied into NIR Intelligence.

On Flutter Web, the original NIRAS app is embedded in the NIRAS section. On non-web platforms, the section opens the original app externally so file selection, OCR dependencies, print/PDF and Word downloads retain their full browser behavior.

### NIRAS Exam Authoring workspace

- The original NIRAS application is embedded as a dedicated NIR Intelligence module on Web and Android; it is not duplicated or redesigned as a new Flutter exam builder.
- A same-origin Vercel proxy serves the original NIRAS app under `/niras/`, scopes its manifest/service worker to that path, and routes its original `/api/groq` requests back to the original NIRAS Vercel API.
- The integration proxy injects a login-first entry into the served response and skips the original introduction/landing screen. The original NIRAS repository and source HTML are not modified.
- NIRAS retains its original Supabase sign-in, profiles, exam library and records. Its Groq key remains in the original NIRAS Vercel environment; no key or exam data is copied into NIR Intelligence.
- Android uses an in-app WebView, supports the original document upload flow, routes Word Blob exports to the native share/save sheet, and handles the original print popup through the WebView print job.

### NIRVO Speaking Intelligence workspace

- Native Flutter workspace inside NIR Intelligence; the original standalone NIRVO application remains unchanged.
- Speaking Coach, Free Conversation, Roleplay, Vocabulary Focus, Weakness Focus, Smart Actions, speech recognition and Gemini TTS.
- Speaking Practice, IELTS Speaking Parts 1–3, learning memory, adaptive CEFR path, session dashboard and progress history.
- Original NIRVO email/password authentication and existing `sessions` history remain connected to the original NIRVO Supabase project. Existing records are read without migration or schema changes.
- Groq and Gemini TTS requests pass through same-origin serverless bridges to the original NIRVO backend; provider keys and rate limits remain server-side.
- When the learner is also signed in to NIR Intelligence, NIRVO learning data can be backed up in isolated `nirvo_*` collections using the existing NIR Intelligence records table. No SQL or schema changes are made.
- NIRON, NIRA and NIRVE workspaces and their storage remain separate.

### NIRON workspace

The NIRON section includes Core analysis, Vocabulary, Dictionary, Dictionary+, Learning Lab, Grammar Lab, Context Practice, Word Network, Adaptive Coach, History, Saved Outputs, Progress and Backup.

- Core analysis, vocabulary generation and dictionary lookup use the existing NIRON API through the Cloudflare Worker bridge.
- Grammar Lab uses the configured AI chat route for explanations and practice support.
- Learning Lab stores vocabulary and review progress locally, including spaced repetition.
- Context Practice and Adaptive Coach use local rule/data-based logic; they are not official CEFR or IELTS assessments.
- NIR Intelligence's NIRON records remain separate from the standalone NIRON app and database.

### Native NIRVE Writing Intelligence workspace

The NIRVE section is a native Flutter workspace, not an iframe. Its intended feature set on this branch includes:

- 18 writing modes across IELTS, TOEFL, Cambridge, academic and professional writing.
- Separate NIRVE email/password authentication, password reset and isolated session storage.
- Secure requests to the existing NIRVE API; the browser uses the same-origin `/nirve-api/analyze` route, rewritten to the standalone NIRVE API.
- Independent Writing and Thinking scores, task-specific criteria and examiner/teacher/coach feedback.
- Cognitive analysis, thinking gaps, suggested paragraph rewrite and cognitive map.
- Evolution Simulator, Critical Thinking Coach exercises and sentence-level proofreading.
- Local draft recovery and a complete archive of up to 100 essays and reports, with an additive cloud mirror in NIR Intelligence.
- Native Dictate and Read aloud controls, writing statistics, adjustable editor text size and exam timer.
- Band Trend and regression-based Band Prediction from saved writing sessions.
- Progress Validation, Next Practice, Writing DNA, recurring-weakness memory and targeted feedback.
- Cloud session summaries, Writing DNA and recurring-weakness sync through the separate NIRVE identity.
- Writing history, report restore, two-report comparison and PDF report export.

**Data boundary:** the complete essay/report archive is saved locally first and remains the recovery copy. When the user is signed in to NIR Intelligence, it is also mirrored to the dedicated `nirve_writing_archive` table in the NIR Intelligence Supabase project under per-user RLS policies. NIRVE session summaries, Writing DNA and recurring weaknesses continue to use the standalone NIRVE backend with separate NIRVE authentication. The standalone NIRVE app and its database schema are not modified by this integration.

## AI and API architecture

- The unified chat uses `GroqAiService` and the Cloudflare Worker route `/api/chat`. NIRAS AI authoring requests are kept on the original NIRAS `/api/groq` service through the isolated `/niras/` same-origin proxy.
- NIR SIM uses its own Flutter client service and dedicated Worker route `POST /api/nirsim`, with a server-owned ELT simulation system prompt, CEFR/profile validation and an independently configurable `NIR_SIM_GROQ_MODEL`.
- NIR CEFR Checker uses the same dedicated NIR SIM Worker endpoint with `task: "cefr_analysis"`, a separate server-owned CEFR analysis prompt, text/vocabulary-list routing, evidence-based A1–C2 analysis and optional target-level comparison. The existing NIR SIM classroom-simulation task and its A1–C1 learner validation remain unchanged.
- The NIR SIM route does not call or depend on NIRON's `/api/grok`, `/api/vocab` or `/api/dictionary` endpoints. It shares only the secure Worker host and server-side `GROQ_API_KEY`; no provider credential is shipped to the app.
- NIRON API requests continue to be routed to the existing NIRON service: `/api/grok`, `/api/vocab` and `/api/dictionary`.
- The shared Worker base URL is configured through `NIRON_API_BASE_URL`; NIR SIM has a dedicated endpoint path and may override its base with `NIR_SIM_API_BASE_URL`.
- The native NIRVE workspace uses its existing Supabase Auth and NIRVE API. Vercel rewrites `/nirve-api/:path*` to the NIRVE API origin; no Groq key is shipped to the Flutter client.
- NIRAS stays on `https://niras-nir-academy-ai.vercel.app/` and calls its own same-origin `/api/groq` proxy with the server-side `GROQ_API_KEY`; its separate Supabase identity and `exams` records remain unchanged.
- Configure `NIRON_API_BASE_URL` as a GitHub Actions variable and as a Vercel Production environment variable.

Worker endpoint: https://niron-api-bridge.reza-amrlife.workers.dev

## Current capabilities and limitations

### Implemented in NIR Intelligence

- Responsive web/mobile layout, navigation, themes and five UI languages: English, Persian, Turkish, Arabic and Chinese; Persian and Arabic layouts support RTL.
- Three shared chat modes, live Groq-backed chat, chat history, saved conversations, profile/settings and local persistence.
- NIRON API integration, Learning Lab, local spaced repetition, grammar notes, practice history, saved outputs, progress and local backup/restore.
- Dedicated NIRA, NIRON, NIRVO, NIRVE, NIREV and NIRAS sections keep their original module boundaries.
- GitHub Actions runs Flutter analysis, automated tests, a Web release build and a debug Android APK build.

### Known limitations / release checks

- Dictation depends on device/browser speech recognition and microphone permission; browser support varies, and recognition may pause after silence. Read aloud uses the device/browser speech engine; no paid speech API is added.
- The full-report cloud mirror requires a signed-in NIR Intelligence account. Local archive data remains available if cloud sync is unavailable.
- Google sign-in and full account-management flows are not included in the native NIRVE workspace; email/password sign-in, signup and password reset are implemented.
- Live end-to-end validation of NIRVE authentication, quota handling, analysis and follow-up requests requires a valid test account and the connected production API; GitHub CI does not prove those external services are available.
- NIRVO microphone/speaking controls and attachment controls in the shared chat are not full live voice or file-upload integrations.
- Some shared-chat mode labels and suggested prompts may remain English while the app chrome is localized.
- iOS packaging has not been configured.
- Do not treat local Context Practice or Adaptive Coach logic as official CEFR or IELTS scoring.

## Build, test and deployment

The GitHub Actions workflow is `.github/workflows/build.yml`. It runs:

- `flutter analyze --no-fatal-infos`
- `flutter test`
- `flutter build web --release`
- `flutter build apk --debug`

The workflow uploads Web and Android build artifacts. GitHub Pages deployment is restricted to pushes to `main`. The connected Vercel project builds the web app from the repository.

For local development, install Flutter stable and run:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run -d chrome
```

To build locally:

```bash
flutter build web --release --base-href / --dart-define=NIRON_API_BASE_URL=https://niron-api-bridge.reza-amrlife.workers.dev
flutter build apk --debug
```

The workflow generates Android and Web platform folders during CI.

## Data and safety boundaries

- The standalone NIRAS, NIRON and NIRVE repositories remain separate from NIR Intelligence.
- NIRAS keeps its own Supabase authentication, exam library and Groq API; do not merge or migrate its account or data.
- NIRVE uses isolated authentication/session storage and the existing NIRVE API; do not replace or merge it with NIR Intelligence host authentication.
- Keep provider credentials server-side. Never commit secrets to Flutter/Dart or browser-delivered JavaScript.
- Do not make database/schema changes as part of this UI integration without explicit approval.
- Preserve local records and existing NIR Intelligence features when extending sync or storage.

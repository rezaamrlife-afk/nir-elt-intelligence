# NIRAS original application audit and NIR Intelligence integration

## Source reviewed

- Original repository: `rezaamrlife-afk/niras-nir-academy-ai`
- Main application: `index.html` — 12,718 lines, approximately 527 KB
- Serverless AI route: `api/groq.js`
- Supporting files: `README.md`, `manifest.json`, `sw.js`, `privacy-policy.html`, app icons
- Original production host: `https://niras-nir-academy-ai.vercel.app/`
- Original Supabase project: `bvwudwvikijmzbutpdtw`
- Original production deployment source SHA matched the repository's current `main` SHA at audit time: `38d8240fabf6ac185d6ece8ed84f18486a715c0b`
- Vercel Production environment contains `GROQ_API_KEY`; its value was not read or exposed.

## Architecture and data boundary

NIRAS is a standalone single-page web application, not a simple prompt/chat screen. It owns its Supabase email/password authentication, refresh-token session, profiles and exam records. Its exam data is stored in the `exams` table; the structured exam body is persisted as JSON under `content.sections`. The original app calls its own same-origin `/api/groq` endpoint and uses the `openai/gpt-oss-120b` model. The serverless route reads `GROQ_API_KEY` from the NIRAS Vercel environment and forwards requests to Groq. Inside NIR Intelligence, a separate same-origin Vercel proxy maps `/niras/api/groq` back to that unchanged original endpoint.

The integration deliberately keeps the original NIRAS application as the source of truth. NIRAS sign-in, profile, exam library, records, API and provider key are not merged with NIR Intelligence, NIRA, NIRON, NIRVE or NIREV. No NIRAS Supabase schema or existing records are migrated or modified. No provider secret is added to Flutter or the NIR Intelligence repository.

## Feature inventory reviewed

### Identity and dashboard

- Landing/introduction flow and first-visit onboarding
- Email/password sign-up and sign-in
- Session restore, refresh-token renewal and sign-out
- Forgot-password email flow
- Profile name, avatar and password update
- Dashboard exam list, totals, export counts and last-updated indicator
- Create, open, autosave, export and delete exam records

### Exam builder

- Exam title and metadata: subject, level, book, unit/lesson, topic, total score and time limit
- Section types: Questions, Reading, Writing, Speaking and Custom
- Block editing, insertion, duplication, deletion and reordering
- Instruction, passage, divider, question, reading-task, writing-task and speaking-task blocks
- Question types: MCQ, True/False, short answer, fill blank, matching, ordering and multiple select
- Configurable options, correct answers, explanations, points and difficulty
- Reading passages with embedded comprehension questions
- Speaking prompts, main/follow-up questions and configurable speaking rubrics
- Writing tasks, task types, word limits and configurable scoring rubrics
- Automatic save after edits and live point-total feedback

### Preview and exports

- Student-copy and teacher-key preview
- Print-oriented exam document with question numbering and teacher answers
- PDF output through the browser print flow
- Word-compatible document download
- Student/teacher export selection and export-count tracking

### AI authoring

- Smart Fill for exam metadata
- AI question generator with topic, question type, difficulty and count controls
- Question review, selection and insertion into a chosen section
- Skill Generator for Reading, Writing and Speaking
- Reading passage length, question-count and question-type controls
- Writing task type, word limit and optional rubric
- Speaking part, question count and optional scoring rubric
- JSON parsing and retry handling for transient Groq failures

### Source-document question generation

- Paste-text and file-upload paths
- PDF extraction with PDF.js
- DOCX text extraction with Mammoth
- Image OCR path
- Quick, Standard and Deep document-processing modes
- PDF page-range selection and structure/scope selection
- Document analysis for subject, content type, difficulty, key terms, relationships and evidence-backed facts
- Chunked question generation, progress events, retry countdowns, review, selection, regeneration and insertion
- Question deduplication and diversity ordering

### Presentation and support

- Dark/light theme toggle
- Responsive dashboard and builder sidebar
- Toast notifications, modal flows and keyboard shortcuts
- PWA manifest, service worker and installable app assets
- External font and document-processing library loading

## Findings requiring attention in the original source

These are pre-existing findings. They were documented rather than silently changing the standalone application during this integration.

1. **The public AI proxy has no application-level authentication or rate limit** (original `api/groq.js:1–26). `api/groq.js` checks POST and the presence of `GROQ_API_KEY`, then forwards the raw request body to Groq. It does not validate the caller's Supabase session, constrain model/token parameters, impose a request-size limit, or implement rate limiting. This leaves the provider endpoint exposed to unauthorized usage and spend.
2. **The quality validator does not verify answer correctness** (original `index.html:11289–11355). It asks a second AI call to keep or reject questions using only question number, type and stem. It does not verify answer keys, source evidence or distractors. If too many questions are rejected, the fallback restores rejected questions to reach a 70% threshold, weakening the validation gate.
3. **Long-document analysis is front-loaded** (original `index.html:11163–11166). `masterAnalyze` analyses only the first 8,000 characters for its metadata/fact pass. Later generation can process chunks, but the document-level fact map can miss important material near the end.
4. **Quick PDF extraction is capped at 30 pages** (original `index.html:10630–10649). A separate full-PDF path is used for the page-scope workflow; the quick extraction path only loops through the first 30 pages.
5. **The image OCR path is currently broken in the reviewed source** (original `index.html:10667–10689). `extractImageTextOCR` calls `loadTesseract()`, but the file contains no definition or assignment for `loadTesseract` and no Tesseract script URL. The exception is caught and converted to an empty extraction result, so image uploads cannot complete OCR through this path.
6. **Image OCR is English-only even after the loader is repaired** (original `index.html:10676). The recognition call hard-codes the language code `eng`.
7. **Embedded Reading questions are omitted from the automatic score total** (original `index.html:8080–8086). `calcAutoScore` counts only top-level blocks with type `question`; it does not count question arrays inside `reading_task` blocks.
8. **Exam total-score and time-limit metadata are not persisted/reloaded** (original `index.html:8096–8110, 9579–9600). The builder edits `total_score` and `time_limit`, but `saveExam` omits both from its database payload and `openExam` does not restore them from the record.
9. **Word export omits task blocks** (original `index.html:10053–10103). The builder uses `reading_task`, `writing_task` and `speaking_task`, while `executeWordExport` checks legacy types `reading` and `writing`; the corresponding task blocks therefore do not appear in the Word file. The Word teacher key also lacks complete answer rendering for matching, ordering and multiple-select items.
10. **Some Word-export metadata is inserted without HTML escaping** (original `index.html:10064–10070). Subject, level, topic, book and unit values are concatenated into the HTML document without passing through `escHtml`.
11. **Sign-out depends on a successful network request** (original `index.html:7561–7570). The local token and user state are cleared after awaiting the remote logout request; a network exception can prevent local cleanup.
12. **Exam-list HTTP failures can look like an empty library** (original `index.html:7637–7645). `getExams` returns an empty list for non-OK responses, so the dashboard may render the empty state rather than the load-error state.

The original Supabase policies/schema are not included in this repository. The browser uses the public Supabase anon key as expected for a client app, but row-level security and ownership policies could not be verified from source alone.

## NIR Intelligence integration

- Added NIRAS as a dedicated sidebar workspace and module route.
- Applied the already-approved NIRAS module accent palette; no global theme, sidebar styling or layout redesign was made.
- On Flutter Web, the original production NIRAS app is embedded in the NIR Intelligence module through the same-origin `/niras/` route.
- The Vercel serverless proxy forwards requests to the fixed original NIRAS origin, rewrites only the original app's root-relative manifest, icon, service-worker and Groq API paths, and scopes the original PWA service worker to `/niras/`.
- The proxy injects a login-first bootstrap into the response at delivery time: it hides the introduction, opens the original `#page-auth` login UI when no NIRAS session exists, and prevents the original landing/back route from bypassing login. The original repository and deployed HTML remain unchanged.
- On Android, the original app runs in an in-app WebView. The integration handles the Word Blob download through the native share/save sheet and allows the original print popup to use the platform WebView print job. The original app's file input remains in the WebView so the platform file chooser can serve the existing PDF/DOCX/image upload flow.
- NIRAS continues to use its own Supabase project, namespaced browser storage, session key, exam records and original Groq API. Users sign in once again inside Intelligence on first use because browser storage is origin-scoped; the existing NIRAS account and exam records remain in the original Supabase project. The injected storage adapter prefixes NIRAS localStorage keys and scopes clear/key/length operations, preventing NIRAS from clearing or reading other Intelligence module storage. No NIRAS provider key, auth token, exam record or database schema is copied into NIR Intelligence.
- NIRAS's Supabase identity and exam records remain separate.
- The old NIRAS shared-chat mode is removed from the new chat-mode picker and the Modes grid routes NIRAS to the dedicated workspace. Existing historical NIRAS chat records remain readable.

## Explicitly unchanged

- Original NIRAS repository and production application
- NIRAS Groq API implementation and Vercel environment
- NIRAS Supabase project, authentication, tables, RLS policies and existing exam records
- Other NIR Intelligence modules, their APIs and their data boundaries
- Approved NIR Intelligence global visual system and sidebar styling

This integration does not claim to repair the pre-existing source findings listed above. They require a separate, tested change to the original NIRAS repository.

# NIR Intelligence

NIR Intelligence is a unified, responsive Flutter web/PWA and Android app for NIR Academy's ELT tools. It combines a multi-mode AI chat workspace with a dedicated NIRON grammar and vocabulary workspace.

**Production web app:** https://nir-elt-intelligence.vercel.app/

The project is active and has a live AI backend. It is not a prototype-only chat app. Some capabilities remain local or are represented by interface elements only; see **Current capabilities and limitations** below.

## Product structure

### Unified AI workspace

The chat workspace includes nine modes:

- General AI
- NIRON — Grammar & Vocabulary
- NIRVO — Speaking practice
- NIRVE — Writing
- NIREV — Assessment
- NIRAS — Exam authoring
- NIRA AI — Teacher assistant
- NIR SIM — Scenario simulation
- NIR CEFR Checker — Text-level analysis

The modes use the shared Groq-backed chat service with mode-specific system guidance and selected options. They are not currently separate integrations with each standalone NIR product's dedicated backend.

### NIRON workspace

The NIRON section includes Core analysis, Vocabulary, Dictionary, Dictionary+, Learning Lab, Grammar Lab, Context Practice, Word Network, Adaptive Coach, History, Saved Outputs, Progress and Backup.

- Core analysis, vocabulary generation and dictionary lookup use the existing NIRON API through the Cloudflare Worker bridge.
- Grammar Lab uses the configured AI chat route for explanations and practice support.
- Learning Lab stores vocabulary and review progress locally, including a spaced-repetition schedule.
- Context Practice and Adaptive Coach use local rule/data-based logic adapted inside NIR Intelligence. They do not call an AI model and do not modify the standalone NIRON app.
- NIRON learning records, saved outputs, history and backup data belong to NIR Intelligence; they are not shared with the standalone NIRON app or its database.

## AI and API architecture

- The unified chat uses `GroqAiService` and the Cloudflare Worker route `/api/chat`.
- The Worker calls Groq server-side. The Groq credential is a Worker secret named `GROQ_API_KEY`; it must never be placed in client code.
- NIRON API requests are routed by the Worker to the existing NIRON service:
  - `/api/grok`
  - `/api/vocab`
  - `/api/dictionary`
- The Flutter client receives its Worker base URL through the build-time setting `NIRON_API_BASE_URL`.
- For GitHub Actions builds, configure `NIRON_API_BASE_URL` as a repository Actions variable. For Vercel builds, configure the same variable in the project's Production environment.
- The Worker restricts browser origins and validates chat request size and message structure.

Worker endpoint: https://niron-api-bridge.reza-amrlife.workers.dev

## Current capabilities and limitations

### Implemented

- Responsive web/mobile layout, navigation, themes and five UI languages: English, Persian, Turkish, Arabic and Chinese; Persian and Arabic layouts support RTL.
- Nine selectable AI modes with mode-specific instructions, option groups and suggested prompts.
- Live Groq-backed chat, chat history, saved conversations, profile/settings and local persistence.
- NIRON API integration for Core analysis, vocabulary and dictionary functions.
- NIRON Learning Lab, local spaced repetition, grammar notes, practice history, saved outputs, progress and local backup/restore.
- Local Context Practice and Adaptive Coach logic.
- Web update handling and synchronization between tabs in the same browser storage context.
- Flutter analysis and automated tests in the GitHub Actions workflow.

### Not yet implemented or not equivalent to a dedicated product integration

- No user account authentication, subscription/payment system or cross-device cloud sync.
- Chat history and NIRON learning data are stored locally on the device/browser. Browser-tab synchronization is not cloud synchronization.
- NIRVO's microphone/speaking panel and voice sheet are interface elements; live recording, speech recognition and spoken AI responses are not connected.
- Attachment controls are interface elements; file/image capture and upload are not connected.
- NIRVO, NIRVE, NIREV, NIRAS, NIRA AI, NIR SIM and CEFR Checker currently use the shared Groq chat service with mode-specific prompts, not each standalone product's own dedicated API/workflow.
- Context Practice and Adaptive Coach are deterministic local checks and recommendations, not model-generated assessments. They must not be treated as official CEFR or IELTS scoring.
- Some mode labels and suggested prompts may remain English while the app chrome is localized.
- iOS packaging has not been configured.

## Build, test and deployment

The GitHub Actions workflow is `.github/workflows/build.yml`. It runs Flutter analysis and tests, builds a web release and a debug Android APK, and publishes GitHub Pages on pushes to `main`. The connected Vercel project also deploys the web app.

For local development, install Flutter stable and run:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run -d chrome
```

To build locally:

```bash
flutter build web --release --dart-define=NIRON_API_BASE_URL=https://niron-api-bridge.reza-amrlife.workers.dev
flutter build apk --debug
```

The GitHub Actions workflow generates the Android and web platform folders during CI, so they do not need to be generated manually for the normal hosted build.

## Data and safety boundaries

- The standalone NIRON repository and its database are separate from this project.
- NIR Intelligence uses its own local storage keys for its NIRON learning records.
- Do not copy provider credentials into Flutter/Dart, JavaScript shipped to browsers, or repository files.
- Before adding cloud sync or authentication, define a separate data migration and privacy plan; do not silently replace local records.

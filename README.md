# NIR Intelligence

One unified Flutter app for all NIR Academy ELT tools, with a ChatGPT-style experience.
**Prototype v0.1.0**: real navigation, theming, localization, RTL and local storage;
**no AI backend is connected** (see "Not implemented").

This is a new, independent project. It does not read, modify or depend on any existing
NIR Academy app, repository, Supabase project or credential.

## Get the APK and the web preview (no local setup)

1. Create a new empty GitHub repository (e.g. `nir-academy-ai`) and push this folder to `main`.
2. In the repo: **Settings → Pages → Source: GitHub Actions**.
3. The **Build NIR Intelligence** workflow runs automatically (or run it from the Actions tab).
4. When it finishes:
   - **APK**: open the run → Artifacts → `nir-academy-ai-debug-apk` → install `app-debug.apk` on Android
     (allow "install unknown apps").
   - **Web preview**: `https://<your-user>.github.io/<repo>/`

## Run locally

Requires Flutter stable (3.22+) and, for Android, Android Studio / SDK.

```bash
flutter create --org academy.nir --project-name nir_academy_ai --platforms android,web .
rm -f test/widget_test.dart      # generated test refers to a template app
flutter pub get
flutter run -d chrome            # web preview
flutter run                      # connected Android device / emulator
flutter build apk --debug        # build/app/outputs/flutter-apk/app-debug.apk
flutter build web --release      # build/web
```

`flutter create .` only adds the `android/` and `web/` folders; it keeps `lib/` and `pubspec.yaml`.
Add `ios` to `--platforms` later; nothing in `lib/` is platform specific.

## Architecture

```
lib/
  main.dart                 app entry, MaterialApp, localization delegates
  core/                     theme (light/dark tokens), l10n (5 languages), app state, shared widgets
  data/                     models, the 9 learning modes (options, prompts, layout), sample chats
  services/ai_service.dart  AiService interface + PrototypeAiService (the integration seam)
  features/                 shell (sidebar/drawer), chat, history, modes, profile, settings
```

State: a single `ChangeNotifier` (`AppState`) exposed through an `InheritedNotifier`
(no extra packages). Persistence: `shared_preferences` (theme, language, profile, chats).

### Connecting real AI later
Implement `AiService.send(AiRequest)` (for example a `SupabaseAiService` that calls an Edge
Function) and assign it to `AppState.ai`. `AiRequest` already carries `modeId`, the learner's
prompt, the selected options (level, skill, ...) and chat history. Return `AiReply(prototype: false)`
and the UI renders it as a normal assistant message and hides the prototype banner.

## Implemented

- Responsive shell: permanent sidebar ≥ 900 px, drawer on phones; Android back returns to Chat
- Sections: Chat, History (search, grouped, delete), Learning Modes, Profile, Settings
- 9 modes, each with identity colour/icon, localized description, suggested prompts and its own interface:
  - option chips per mode (e.g. NIRAS: skill / item type / item count / level)
  - NIRVO: voice-first speaking panel; NIR CEFR Checker: large paste-friendly composer
- Chat: bubbles, new chat, suggested prompts, mode selector, attachment sheet, voice sheet,
  typing indicator, copy, animated messages, Enter-to-send on desktop/web
- Light and Dark themes (+ system), exact dark palette from the brief
- English, Persian, Turkish, Arabic, Chinese UI; correct RTL for Persian and Arabic
- Local persistence of chats, theme, language and profile; sample chats (clearly labelled)

## Not implemented (by design or pending)

- Any real AI response: replies are labelled **Prototype response** and only echo the captured request
- Sample conversations are hand-written and labelled **Sample**
- Voice: UI + animation only (no recording / speech recognition / TTS)
- Attachments: UI only (nothing is picked or uploaded)
- Supabase, authentication, cloud sync, subscriptions
- Mode option labels and the suggested prompts are English only (UI chrome and mode descriptions are localized)
- Persian/Arabic/Chinese use platform fallback fonts; bundle a font (e.g. Vazirmatn, Noto) for a branded look
- Markdown rendering for future AI answers
- iOS project (architecture is ready; add `ios` to `--platforms`)
- Automated tests

## Verification status

The source was written without being compiled (the authoring environment could not reach
Flutter's SDK servers). The CI workflow performs the first real compile. If it reports errors,
paste the log and they can be fixed quickly.

# NIRON Native capability parity audit

Scope: `lib/features/niron/` and `lib/services/niron_*.dart` compared with the original NIRON workspace in `web/niron/index.html`.

## Preservation constraints

- Keep the standalone `niron-nir-academy-ai` repository unchanged.
- Keep the existing Flutter NIRON modules and all NIRA/NIRVE modules.
- Do not delete, rename, hide, or overwrite existing user records.
- Keep NIRON Native data isolated under its existing `nir_intelligence_*` storage keys.
- No database/schema/SQL changes as part of this work.
- Preserve the current Native UI and visual identity; make only focused usability and capability additions.

## Capability map

| Original NIRON capability | Native status | Evidence / next work |
|---|---|---|
| Core vocabulary and grammar analysis; diagnosis, analysis, practice, pathway, definitions | Present | Native Core panel and five report sections; verify every response field against original output schema. |
| CEFR A1–C2 and IELTS 5–9 targets | Present | Native settings expose both scales. |
| Vocabulary generation and active/passive/IELTS modes | Present | Native Vocabulary Hub. |
| Dictionary and extended dictionary | Present | Native Dictionary and Dictionary+ panels. |
| Learning Lab and saved vocabulary | Present | Native local store and Learning Lab panel. |
| Spaced repetition / graded reviews | Present | Native local store implements Again/Hard/Good/Easy scheduling and due dates. |
| Grammar practice and AI explanation | Present | Native Grammar Lab, local question bank, AI explanation route. |
| Contextual and productive practice | Present | Native Context Practice and AI sentence feedback/review. |
| Vocabulary network | Present, parity needs verification | Native Word Network panel exists; compare relation types, depth and filtering with original graph engine. |
| Adaptive Coach and weak-area guidance | Present, local implementation | Native local coach uses review and practice evidence; compare prioritisation rules with original. |
| History, Saved Outputs, export/import backup | Present | Native local store exposes these collections and additive ID-based import. |
| Progress dashboard, mastery pathway, CEFR progress | Present, partial parity | Native dashboard exists; compare original retention, activity-window and evidence visualisations. |
| Confusable-word intelligence | Not confirmed in Native | Original source contains explicit confusable-word logic; Native source has no corresponding confusable-word implementation identified. Add without changing existing Word Network records. |
| Retention / retrievability analytics | Not confirmed in Native | Original source includes retention calculations; Native mastery and due scheduling are not equivalent to retention analytics. |
| NIRON-specific Focus Mode | Not confirmed in Native | Original workspace has a Focus Mode control; platform theme/profile settings are not a substitute. |
| NIRON-specific sign-in/sign-up/forgot-password UI | Shared platform account; parity not confirmed | Native app uses NIR Intelligence account/profile. Verify that the original NIRON account workflows are not required independently before porting. |
| Language selector and RTL | Shared platform locale; partial parity | Native uses app locale and supports Persian/Turkish explanation paths; verify all five original UI languages and RTL layouts. |
| Dedicated mobile navigation | Improved in this branch | On narrow screens, all Native modules are available from a full-width selector instead of an undiscoverable horizontal chip strip. |
| Original web PWA installation flow | Platform-dependent | Native Flutter distribution replaces browser PWA installation; do not duplicate browser-only install prompts in Native. |

## Changes in this branch

- Narrow-screen NIRON module navigation now presents all 15 existing modules in a single full-width selector.
- Desktop/tablet chip navigation is retained.
- The existing full-workspace entry now prefers an in-app browser surface and falls back to the platform browser, so the complete integrated web workspace remains reachable while Native parity work continues.
- No existing module, learning record, API route, storage key, or visual theme was removed or renamed.

## Verification still required before calling parity complete

1. Run Flutter formatting, analysis and the complete test suite.
2. Add widget-level tests for the narrow-screen module selector.
3. Compare original and Native vocabulary graph/confusable-word behavior.
4. Port original retention/retrievability calculations with backward-compatible local data defaults.
5. Audit Focus Mode and language/RTL coverage.
6. Test on narrow Android devices, tablet and desktop/web.
7. Verify cloud sync and backup round-trips without replacing or deleting local records.

This audit is a source-based checklist, not a claim that full feature parity has already been achieved.

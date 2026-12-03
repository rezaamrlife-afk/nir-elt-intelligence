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
| Adaptive Coach and weak-area guidance | Expanded in this branch | Native local coach now includes due review guidance, retention risk, confusable pairs, 14-day accuracy trends, long-session decline, time-of-day comparison and CEFR/POS mastery gaps when evidence thresholds are met. |
| History, Saved Outputs, export/import backup | Present | Native local store exposes these collections and additive ID-based import. |
| Progress dashboard, mastery pathway, CEFR progress | Present, partial parity | Native dashboard includes saved records, due queue, mastery stages, CEFR bands, activity streak and 14-day activity; compare remaining original visual/evidence detail. |
| Confusable-word intelligence | Added in this branch; new evidence only | Native meaning/collocation drills now record the selected distractor ID on incorrect answers. Adaptive Coach shows pairs repeated at least twice, with both meanings. Older logs without distractor IDs are safely skipped. |
| Retention / retrievability analytics | Added in this branch | Native Learning Engine now ports the original 0.9 forgetting-curve estimate, risk-ranked review queue, due/lapse/context modifiers, and a clearly labelled estimate. It does not alter stored due dates or claim a measured score. |
| NIRON-specific Focus Mode | Added in this branch | Hides NIRON header and module navigation while keeping the selected module visible and providing a clear exit control. No module is removed or hidden from normal navigation. |
| NIRON-specific sign-in/sign-up/forgot-password UI | Shared platform account; parity not confirmed | Native app uses NIR Intelligence account/profile. Verify that the original NIRON account workflows are not required independently before porting. |
| Language selector and RTL | Shared platform locale; partial parity | Native uses app locale and supports Persian/Turkish explanation paths; verify all five original UI languages and RTL layouts. |
| Dedicated mobile navigation | Improved in this branch | On narrow screens, all Native modules are available from a full-width selector instead of an undiscoverable horizontal chip strip. |
| Original web PWA installation flow | Platform-dependent | Native Flutter distribution replaces browser PWA installation; do not duplicate browser-only install prompts in Native. |

## Changes in this branch

- Narrow-screen NIRON module navigation now presents all 15 existing modules in a single full-width selector.
- Desktop/tablet chip navigation is retained.
- The existing full-workspace entry now prefers an in-app browser surface and falls back to the platform browser, so the complete integrated web workspace remains reachable while Native parity work continues.
- Adaptive Coach now displays retention estimates, risk-ranked review priorities, repeated confusable-word pairs from new drill evidence, and evidence-gated weak-point trends.
- Incorrect vocabulary-drill choices now persist the selected distractor ID in the existing practice-log collection; prior records remain valid.
- NIRON Focus Mode hides only the surrounding NIRON navigation chrome until the user exits; it does not remove any module.
- No existing module, learning record, API route, storage key, or visual theme was removed or renamed.

## Verification still required before calling parity complete

1. Confirm the active Flutter format, analysis and complete test workflow after the latest commits.
2. Run the added widget-level tests for the narrow-screen module selector and Focus Mode.
3. Continue parity work on original vocabulary-network relation types and the original adaptive drill-selection strategy.
4. Audit full NIRON UI-language coverage and RTL layout across EN/FA/TR/AR/ZH.
5. Test on narrow Android devices, tablet and desktop/web.
6. Verify cloud sync and backup round-trips without replacing or deleting local records.

This audit is a source-based checklist, not a claim that full feature parity has already been achieved.

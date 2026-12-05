# NIR Intelligence Color Design System

System: NIR Academic Intelligence  
Principle: One brand, one interface foundation, distinct module identities.

## Governance layers
1. Brand: Deep Ink, Brand Brown, Warm Ivory and Signature Gold. Used by the platform shell, logo and global navigation.
2. Interface: Light/Dark background, surfaces, text, borders and component states. Shared by all workspaces.
3. Module identity: Dedicated accent, strong, soft and dark-mode variants. Used for module actions, active tabs, progress, charts and login accents.
4. Semantic: Success, warning, error and information. Meaning never changes between modules.
5. Data visualization: Ordered chart series colors. Always pair colors with labels, values or markers.

## Global tokens
| Token | Light | Dark |
|---|---|---|
| Background | #F7F5EF | #171410 |
| Sidebar | #FFFFFF | #211D18 |
| Surface | #FFFFFF | #211D18 |
| Surface Alt | #F0EEE7 | #2B251D |
| Raised Surface | #EAE5D9 | #342D23 |
| Primary Action | #2B251D | #E6C65C |
| On Primary | #F4F0E6 | #211D18 |
| Main Text | #211D18 | #F4F0E6 |
| Secondary Text | #625D53 | #C6BFB1 |
| Border | #DED8CA | #494033 |
| Signature Gold | #D4AF37 | #D4AF37 |
| Champagne Gold | #E6C65C | #E6C65C |

## Module identities
| Module | Light Accent | Light Soft | Dark Accent | Dark Soft |
|---|---|---|---|---|
| NIRA AI | #5147A8 | #EEECFA | #B5AEFF | #302C50 |
| NIRON | #176B63 | #E3F1EE | #76C9BC | #1D3B36 |
| NIRVO | #285F9B | #E7F0FA | #8BBEF0 | #1E344B |
| NIRVE | #8A4052 | #F6E9ED | #E4A0B1 | #462A35 |
| NIREV | #75469A | #F1EAF7 | #C6A0E4 | #3D2A4E |
| NIRAS Mode | #805D18 | #F5EEDB | #E1BF6A | #453A25 |
| NIR SIM Mode | #A64F3B | #F8ECE8 | #E49A84 | #472D29 |
| CEFR Checker Mode | #526B7A | #EAF0F3 | #A0BDCC | #2B3940 |

NIRA, NIRON, NIRVO, NIRVE and NIREV are native workspaces and receive a scoped module theme. NIRAS, NIR SIM and CEFR Checker are Chat Modes in the current app structure; their accents apply to mode icons/cards and do not create separate workspace themes.

## Semantic tokens
| Meaning | Light | Dark |
|---|---|---|
| Success | #16845B | #4BC995 |
| Warning | #A66B16 | #E7B65B |
| Error | #B93D45 | #F07878 |
| Information | #2877B8 | #71B5F0 |

## Component rules
- Global background, cards, sidebar, app bars, borders and typography use interface tokens.
- Global navigation and the NIR logo always use Brand tokens, never the currently selected module accent.
- Module primary buttons, selected tabs, progress indicators, module icons and workspace headers use the active module accent.
- Semantic status colors are reserved for their meaning and never repurposed as module identity.
- Gold is a signature highlight, not a general-purpose text color on light surfaces.
- Chart colors must be accompanied by labels, values, or markers.
- Do not introduce one-off HEX values in feature screens. Add or reuse a named token instead.
- Do not change application behavior, auth boundaries, storage, APIs, or original standalone app repositories as part of color-system work.

## Implementation entry points
- lib/core/design_system/colors/brand_palette.dart
- lib/core/design_system/colors/light_palette.dart
- lib/core/design_system/colors/dark_palette.dart
- lib/core/design_system/colors/module_palette.dart
- lib/core/design_system/colors/semantic_palette.dart
- lib/core/design_system/colors/chart_palette.dart
- lib/core/theme.dart

ModuleTheme is applied by HomeRouter only to the five native core workspaces. The shell deliberately retains global brand navigation colors.

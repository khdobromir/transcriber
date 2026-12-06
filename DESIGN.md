---
version: alpha
name: Transcriber — Balanced Material 3 Expressive
description: Native desktop transcription workspace with dynamic Material color, expressive controls and restrained reading surfaces.
omitted:
  - section: colors
    reason: >-
      Semantic color roles are generated at runtime by Material Color Utilities
      from the active HCT seed, scheme variant and appearance mode. No static
      component palette is normative. Runtime contrast is verified in theme tests.
typography:
  display:
    fontFamily: Roboto Flex
    fontSize: 36px
    fontWeight: 650
    lineHeight: 44px
  headline:
    fontFamily: Roboto Flex
    fontSize: 28px
    fontWeight: 600
    lineHeight: 36px
  title-large:
    fontFamily: Roboto Flex
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
  title-medium:
    fontFamily: Roboto Flex
    fontSize: 16px
    fontWeight: 550
    lineHeight: 24px
  body-large:
    fontFamily: Roboto Flex
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
  body-medium:
    fontFamily: Roboto Flex
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
  body-small:
    fontFamily: Roboto Flex
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
  label-large:
    fontFamily: Roboto Flex
    fontSize: 14px
    fontWeight: 550
    lineHeight: 20px
  label-small:
    fontFamily: Roboto Flex
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
  transcript:
    fontFamily: Roboto Flex
    fontSize: 16px
    fontWeight: 400
    lineHeight: 26px
rounded:
  none: 0px
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 28px
  full: 9999px
spacing:
  xxs: 2px
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 24px
  xxl: 32px
  xxxl: 48px
components:
  button-primary:
    typography: "{typography.label-large}"
    rounded: "{rounded.full}"
    height: 56px
  button-standard:
    typography: "{typography.label-large}"
    rounded: "{rounded.full}"
    height: 44px
  text-field:
    typography: "{typography.body-medium}"
    rounded: "{rounded.md}"
    height: 48px
  card:
    rounded: "{rounded.lg}"
    padding: 16px
  panel:
    rounded: "{rounded.xl}"
    padding: 24px
  icon-button:
    rounded: "{rounded.full}"
    size: 40px
---

# Transcriber design specification

## Overview

**Target, not implemented-state documentation.** Balanced Material 3 Expressive adapted to a native desktop transcription workspace: confident hierarchy, purposeful shape contrast, dynamic colors, tactile controls and quiet reading surfaces. Full visual and UX redesign, medium density, Roboto Flex, multiple Material schemes, full Expressive motion with reduced-motion support, native window decorations. Keep the four destinations (Transcription, History, Models, Settings) and all existing capabilities.

Use [Material 3](https://m3.material.io/) and the `m3-expressive` skill for standard component details. This document specifies project decisions and desktop adaptations; its tokens are logical Qt pixels, not official Google values. `AGENTS.md` governs engineering. `docs/gui/material-you.md` describes existing behavior. Implement in small, working increments, not an entire speculative component library.

## Colors

All semantic colors are generated at runtime by the existing Material Color Utilities HCT/seed pipeline in `ThemeController` and exposed through `UiStyle.colors`. `omitted` deliberately excludes static color tokens; never hardcode a component palette to satisfy a design tool. The fallback seed `#6750A4` is an algorithm input, not a component color; any startup fallback palette belongs only in the theme layer.

| Setting | Contract |
| --- | --- |
| Appearance | System (default), Light, Dark |
| Seed source | Supported desktop wallpaper, local image, presets, custom HEX |
| Schemes | Tonal Spot (default), Expressive, Vibrant, Neutral |
| Fallback | Last valid seed or `#6750A4`; invalid scheme ID → Tonal Spot |
| Contrast | Existing Material contrast 0.0; verify actual semantic pairs |

Use existing vendored scheme implementations. Persist selection independently of seed source and appearance mode; preserve cache, monitoring, retries and source precedence. Switching schemes must not re-extract the image, restart QML or interrupt tasks. Keep existing appearance on upgrade. Expressive colors are optional, not a prerequisite for Expressive components.

| Runtime role family | Use |
| --- | --- |
| `surface` / `onSurface` | Workspace, text field, reading surface and primary text |
| `surfaceContainerLowest`, `surfaceContainerLow`, `surfaceContainer`, `surfaceContainerHigh`, `surfaceContainerHighest` | Tonal surface hierarchy; cards use Container, standard buttons High, dialogs stronger surfaces |
| `onSurfaceVariant` | Secondary labels, metadata, inactive navigation |
| `primary` / `onPrimary` | Main action, important progress, high-emphasis selection |
| `primaryContainer` / `onPrimaryContainer` | Prominent source or task summary |
| `secondaryContainer` / `onSecondaryContainer` | Tonal actions, navigation selection, grouped settings |
| `secondary` / `onSecondary`, tertiary role pairs | Limited supporting emphasis |
| `outline`, `outlineVariant` | Boundaries and dividers |
| `error` / `onError`, `errorContainer` / `onErrorContainer` | Errors and appropriate destructive actions |
| Inverse roles | Transient messages if required |

Transparent controls inherit the host surface and matching foreground. Use matching role pairs from one scheme, including swatch foregrounds. Artwork and literal seed swatches are exempt. Status must have readable text, not color alone. Do not invent success/warning colors without a tested semantic role.

Minimum contrast targets: normal enabled text 4.5:1; large text and meaningful control boundaries/icons/focus 3:1. Test actual dynamic role pairs across all schemes, modes and representative seeds in `tests/test_theme.cpp`; test composited states and selection in QML. DESIGN.md lint cannot establish runtime contrast.

## Typography

Use the YAML role scale: Display for exceptional figures, Headline for page titles, Title for sections, Body for text, Label for controls. Avoid all-caps by default. Transcript: 16/26, normal weight, left aligned, roughly 60–95 characters per line when space permits. Do not sacrifice readability or selectable text for visual effects.

Package pinned, licensed [Roboto Flex](https://github.com/googlefonts/roboto-flex) through existing distribution mechanisms; record provenance, hash and OFL. Test `wght` and optional `opsz` using [Qt 6.8 font APIs](https://doc.qt.io/qt-6.8/qml-font.html) on actual platforms. Use licensed static instances or tested Roboto fallback if variable rendering fails; provide system glyph fallback. No runtime font downloads. Verify Cyrillic, Latin, mixed scripts, actual line boxes and scaling. Native dialogs retain system fonts.

## Layout

Native title bar and dialogs; left navigation rail, page heading and flexible workspace. Medium density, 4-pixel rhythm; 8–12 for related controls, 16 section spacing, 24 gutters, 32 major separation. Default page inset 24, compact 16; connected groups 2 gap. Reflow rather than shrink text or hit targets.

| Layout property | Target logical px |
| --- | ---: |
| Minimum / initial client size | 720 × 420 / 1120 × 780 |
| Compact / expanded rail | 80 / 216 |
| Expanded rail threshold | 1120 |
| Two-pane minimum content width | 844 |
| Left pane minimum / preferred | 400 / 400–480 |
| Right pane minimum | 420 |
| Pane gap | 24 |

Measure available content width, including insets and scrollbars. Keep the rail compact if expanding it would collapse an otherwise fitting two-pane workspace. Below threshold use a scrollable single-column workflow. Wider windows favor the reader. Preserve focus, draft, selection and scroll state through resizing, navigation, theme and language changes. Active-operation status and cancellation remain accessible on every page.

### Transcription

Source → recognition settings → start → progress → read/export.

- Prominent source surface, URL/file field and native chooser (Ctrl+O). Basic settings: connected Small/Medium/Turbo selection, existing searchable language picker, output directory.
- Group advanced compute, recognition, media/cache and credentials controls in an accessible disclosure; retain every existing option/default. One dominant 56-high start action (Ctrl+Enter), with clear disabled context.
- Expand the result reader to available space. Show meaningful empty, streaming, ready and unavailable states; preserve title, path, read-only selection/copy, scroll, follow-latest, tail-preview notice, and full TXT/SRT/VTT actions. Do not steal scroll or selection during streaming. Keep directory/log and retry actions.
- Keep current task and selected history result visibly distinct when necessary, including return-to-current-result. Use actual progress, ETA when available and cancellation. Show durable, selectable diagnostic text with actual recovery actions.

### History

Grouped list rows: title, model, date and textual status; clear hover, selection, focus and unavailable states. Preserve refresh and result opening. Group by date only when existing roles support it. Search/filter is optional and requires separate justification and implementation; never display fake controls.

### Models

Selectable cards or rows, factual speed/quality descriptions, distinct selected/installed/verified/downloading/corrupt states where supported by real data. Preserve download, model/VAD import, backup/recovery, cancellation, storage path and diagnostics. Shell and page progress must reflect the same backend state; avoid competing primary cancel actions.

### Settings

Group mode, seed source, palette scheme, presets/custom HEX, reduced motion and language. Small live preview of an action, selected state, surface, body text and status; never starts a task. Few choices use connected groups, longer choices menus, binary preferences switches. Preserve image picker/refresh, source feedback, existing settings and independent system mode/wallpaper source.

## Elevation & Depth

Use tonal elevation first: quiet workspace, low-tonal rail, contained form/reader, stronger floating surfaces. Reserve subtle shadow, scrim or outline for meaningful separation. No glassmorphism, blurred wallpaper, gratuitous gradients or continuous decorative effects competing with CPU recognition.

## Shapes

Use YAML radii; `full` means half the shorter dimension. Moderate corners for fields, 16 for cards/grouped surfaces, 28 for prominent panels/dialogs. Main filled action rests as a pill and responds to press. Connected groups use large outer corners and 4–8 inner corners, with an expressive selected shape and stable hit areas. Use public Qt 6.8 per-corner properties or measured paths; do not build a generic morph engine for a single control.

## Motion & Micro-interaction

Full Expressive motion communicates meaningful changes. Separate bounded spring-like spatial movement from color/opacity effects; use actual Material component guidance where practical. These are project targets, not official spring constants:

| Interaction | Target |
| --- | --- |
| Hover state | 90–120 ms |
| Press shape/state | 100–150 ms |
| Selection/shape | 200–320 ms, spring-like |
| Disclosure/reflow | 220–320 ms, bounded |
| Page change | 160–240 ms, restrained |
| Dialog/popup | 160–220 ms, focus-safe |
| Palette change | 180–250 ms, only with safe contrast |
| Determinate progress | Short updates, optional slow wave while active |
| Indeterminate progress | Looping wave or shape morph during genuine work |

Centralize motion tokens; use Qt 6.8 public APIs. Keep transitions reversible, hit targets/focus stable, and backend actions independent of animations. Stop loops when hidden or inactive; no idle decorative loops. Reduced motion immediately stops loops and spatial effects, retaining actual progress and status with static feedback. Test native and software rendering. Prefer simple measured implementations over costly per-frame rendering. If necessary, document a concrete deviation rather than adding dependencies solely for motion.

## Voice & Content Strategy

Concise descriptive labels and verbs; Russian translatable source strings, English catalog. Preserve paths, recognition language codes and transcript contents. Report actual task/model state, unknown ETA as unknown, and errors with preserved data/next action when known. Important actions use visible labels; icon-only controls require accessible names and tooltips.

## Components

Evolve `gui/UiStyle.qml`, `Ui*` components and `gui/theme.cpp`; centralize semantic roles and visual tokens. Introduce reusable components as working pages require them. Use public Qt Quick Controls/Templates APIs and preserve test hooks and interaction semantics.

| Component | Target behavior |
| --- | --- |
| `UiButton` | Filled, tonal, outlined, text; 44 standard / 56 main; shape/state feedback |
| Connected group | Real selection semantics, 2 gap, expressive shape, keyboard navigation |
| Icon button / `UiIcon` | Material Symbols Rounded; 20–24 icon in ≥40 target (48 preferred for isolated/frequent actions); accessible label |
| Navigation rail | Compact/expanded, selected tonal indicator, icon/label, accessible names |
| `UiField`, `UiTextArea` | Clear label, focus, selection, placeholder and error; no clipping |
| `UiCombo`, `UiSpin` | Native keyboard/value/range behavior and readable popup |
| `UiCheck`, `UiSwitch` | Distinct checked/unchecked and disabled; meaningful indicator motion |
| `UiCard` / rows | Tonal or outlined containment, distinguish static and selectable; no nested competing click targets |
| `UiProgress` | Determinate wavy/linear variant with truthful value; expressive indeterminate loading; static reduced-motion variant |
| `UiStatus` | Readable actual status, optional icon, not color alone |
| Dialogs/menus | Bounded content, semantic elevated surface, native focus trap/return and appropriate keyboard dismissal |
| Chips, split buttons, snackbars | Only when real workflow requires them; persistent errors remain visible |

All relevant controls cover rest, hover, pressed, focus-visible, selected/checked, disabled and error. Typical state-layer opacity 8% hover and 10–16% pressed, adjusted for contrast; distinct 2-pixel focus outline. Preserve Tab/Shift+Tab, Enter/Space and Escape semantics as appropriate. Package only needed pinned [Material Symbols](https://fonts.google.com/icons) assets, with licenses and provenance; verify packaged loading. Native window decorations and app logo are unchanged.

## Do's and Don'ts

Preserve existing behavior and architecture (see `AGENTS.md`), especially cancellation, independent result identity, localization, settings and security. No Android clone, generic card dashboard, fixed brand palette, fake actions or speculative features. Use shared tokens, but do not prebuild unused variants or generalize an isolated implementation.

### Acceptance

Capture before/after real screenshots using `TRANSCRIBE_GUI_VISUAL_DIRECTORY`; extend existing `ComponentGallery.qml`, theme, QML, transcript and GUI integration tests rather than introducing a new harness.

| Area | Evidence |
| --- | --- |
| Theme | Four schemes, both modes, representative seeds, persistence and fallback; runtime contrast |
| Layout | 720 × 420, 1120 × 780, wide desktop, both sides of breakpoints, no clipping |
| DPI/language | 100/150/200%, Russian/English, long paths/labels, mixed-script text |
| Input | Keyboard, pointer, selection, shortcuts, accessible states and native dialog focus |
| Lifecycle | Idle/start/run/cancel/finalize/complete/fail/interrupted; independent history and active results, model recovery |
| Reader | Streaming, follow-latest, selection/scroll preservation, tail/full-file/export actions |
| Motion | Reversal, resize, theme/navigation during work, mid-task reduced motion, no idle loops |
| Performance | Compare idle/active CPU and frame behavior to baseline under real CPU ASR; 60 Hz target, not a guarantee |
| Distribution | Actual offline fonts/icons/licenses in AppImage and Windows ZIP; report untested platforms separately |

Start with the main transcription workspace and the shared components it actually needs. Integrate and verify each usable increment before redesigning the next page. Add tokens, variants and animation machinery only when concrete implementation requires them. Update this document for deliberate design decisions; do not generate routine progress journals. Never label unimplemented targets as completed.

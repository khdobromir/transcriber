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

**Status:** approved design direction and proposed implementation baseline, not a
claim that the current application already meets this specification.

Transcriber is a native, local, CPU-first desktop tool for turning audio and video
into readable text. Its design is **Balanced Material 3 Expressive**: confident
hierarchy, purposeful shape contrast, dynamic color, tactile controls and
expressive feedback, with a quiet, readable transcript workspace.

The scope is a full visual and UX redesign, not a theme-only update. Retain the
four primary destinations (Transcription, History, Models, Settings) and all
existing capabilities while improving workflow, composition and discoverability.
Use medium density, Roboto Flex, multiple Material color schemes, full Expressive
motion with reduced-motion support, and native system window decorations.
Adapt Material to desktop input, window sizes and long sessions instead of
copying a mobile screen. Expressiveness should concentrate around decisions,
selection, primary actions and changing task state, not the document being read.

This file defines the target visual language. `AGENTS.md` governs engineering
and verification; `docs/gui/material-you.md` describes the existing implementation.
Consult `m3-expressive`, `qt-ui-design` and `qt-qml` when implementing this design.
Use official [Material 3](https://m3.material.io/) guidance for component details
not specified here. Project-specific values below intentionally adapt Material
for desktop and are not claimed to be official Google token values.

All lengths in YAML and prose are **logical Qt pixels**, not physical pixels or
CSS device units. YAML follows the [DESIGN.md alpha format](https://github.com/google-labs-code/design.md)
for portable tokens; the prose additionally specifies runtime color roles,
responsive rules, motion and native behavior. Dynamic colors are resolved in C++,
not exported as fixed CSS colors. Do not treat this file as executable QML.

## Colors

### Dynamic palette

Keep the pinned Material Color Utilities and the existing HCT/image-seed pipeline.
All themed component colors must resolve through `ThemeController` and `UiStyle`.
The YAML `omitted` declaration intentionally excludes the static `colors` section
and all component color references. It does not omit the application's color
system: the semantic role contract below is normative. Resolve every themed
foreground, background, icon, outline and interaction state through the active
`UiStyle.colors` roles, supplied by `ThemeController`. Use the camelCase runtime
role names. Never infer a fixed brand palette or generate static component colors
because a design tool or exporter cannot represent runtime bindings.
The fallback seed `#6750A4` is an algorithm input, not a component color. A
bootstrap palette, if necessary before controller initialization, belongs only
in the centralized theme layer, not page or component code. Preserve successful
cached seeds, source precedence, retry and wallpaper monitoring semantics. Never
fetch fonts, wallpaper or color data at runtime.
The DESIGN.md linter cannot evaluate runtime color contrast; a clean lint result
is not accessibility evidence. Extend `tests/test_theme.cpp` to check actual
Material Color Utilities role pairs across all supported schemes, representative
seeds and both modes as scheme support is implemented. Use QML tests and visual
checks for composited state layers, focus, selection and transitions.

| Setting | Required behavior |
| --- | --- |
| Appearance mode | System, Light, Dark; System remains default |
| Seed source | Current wallpaper (supported desktops), local image, presets, custom HEX |
| Default scheme | Tonal Spot; preserve existing users' appearance on upgrade |
| Optional schemes | Expressive, Vibrant, Neutral |
| Fallback | Last valid seed, otherwise `#6750A4`; invalid scheme ID falls back to Tonal Spot |
| Contrast | Start from the existing 0.0 Material scheme contrast; verify actual role pairs |

Use the already vendored scheme implementations where available. Persist scheme
selection under the existing appearance settings, independently of source and
light/dark mode. A scheme change must not re-extract the wallpaper, restart the
QML engine, change the draft or interrupt a task. Show an accurate preview of the
selected scheme. The Expressive scheme is a color option, not a prerequisite for
Expressive component design. Do not force vivid colors on all users.

### Semantic role contract

| Role family | Application |
| --- | --- |
| `surface`, `onSurface` | Window/workspace, transcript and primary text |
| `surfaceContainerLowest/Low/Container/High/Highest` | Surface hierarchy, panels, controls, dialogs, popups; extend the role map where needed |
| `onSurfaceVariant` | Secondary labels, metadata, inactive navigation |
| `primary`, `onPrimary` | Main action, important progress, strong selection |
| `primaryContainer`, `onPrimaryContainer` | Prominent source or task summary, selected high-emphasis region |
| `secondaryContainer`, `onSecondaryContainer` | Navigation selection, secondary actions, grouped settings |
| `secondary`, `onSecondary` | Supporting accents when justified |
| `tertiary`, `onTertiary`, `tertiaryContainer`, `onTertiaryContainer` | Limited additional semantic emphasis, not arbitrary decoration |
| `outline`, `outlineVariant` | Control boundaries, focus-compatible separators and low-emphasis dividers |
| `error`, `onError`, `errorContainer`, `onErrorContainer` | Genuine errors and destructive actions where appropriate |
| Inverse roles | Transient messages if needed, with readable matching foregrounds |

The following bindings define the color properties of the six YAML component
entries without static color tokens. Variants follow the corresponding semantic
roles rather than deriving arbitrary colors from a fixed palette.

| YAML component | Runtime background | Runtime foreground |
| --- | --- | --- |
| `button-primary` | `primary` | `onPrimary` |
| `button-standard` | `surfaceContainerHigh` | `onSurface` |
| `text-field` | `surface` | `onSurface` |
| `card` | `surfaceContainer` | `onSurface` |
| `panel` | `surface` | `onSurface` |
| `icon-button` (transparent variant) | Host surface, no independent fill | Matching host foreground (normally `onSurface`) |

Resolve actual foreground/background pairs from one scheme. Never assume a fixed
white or black foreground on a dynamic fill, including custom color swatches.
For status, use text and an icon alongside color. Do not invent a green success
or yellow warning without a contrast-checked semantic role; neutral/primary
status with explicit wording is acceptable. Keep selected transcript text and
keyboard focus visible in all schemes.

Use minimum contrast targets of 4.5:1 for normal enabled text, 3:1 for large
text (or prefer 4.5:1 for consistency) and 3:1 for meaningful control boundaries,
icons and focus indicators against adjacent colors. Disabled controls remain
recognizable but need not meet enabled-text contrast targets. Test actual
rendered colors, including state layers and transitions, not only raw tokens.
No fixed theme colors inside ordinary page/component code; artwork and seed
swatches are legitimate exceptions.

## Typography

Roboto Flex is the target UI and transcript typeface. Use the role-based scale
in YAML; the transcript is intentionally more spacious than controls. Display
is reserved for important numbers or a sparse empty state, Headline for page
titles, Title for sections, Body for text, Label for controls and metadata.
Avoid all-caps labels by default. Keep normal width and use weight/size as the
primary hierarchy tools. Do not animate font axes continuously in reading areas.

- Use `wght` and, where supported and tested, `opsz` for optical refinement.
  Keep other axes at default unless a specific visual need is demonstrated.
- Qt 6.8 supports `font.variableAxes`; verify the actual renderer, font backend,
  packaged binary and weight mappings on Linux and Windows. Avoid conflicting
  weight properties. Use consistent typography bindings across Controls and Text.
- Package a pinned, licensed font with provenance, hash and OFL notice through
  the existing asset/distribution policy. Do not rely on a system-installed font,
  network download at launch, or an unapproved runtime font dependency.
- If variable rendering is defective, use licensed static Roboto Flex instances
  or a tested Roboto fallback. Provide system fallback for missing glyphs; verify
  Cyrillic, Latin, punctuation, and mixed-script ASR output. Native OS dialogs
  keep their system typography.
- Apply line-height targets where the control permits; do not clip glyphs to
  achieve a fixed line box. Measure actual layout, localization and DPI scaling.
- Transcript text: 16/26 by default, normal weight, left aligned, readable measure
  of roughly 60–95 characters when space allows. Preserve native selection,
  copy, scrolling, wrapping and actual transcript contents. Long paths, URLs,
  diagnostics and recognition languages must wrap or elide with full access.

References: [Roboto Flex](https://github.com/googlefonts/roboto-flex),
[Qt 6.8 font properties](https://doc.qt.io/qt-6.8/qml-font.html).

## Layout

### Desktop shell and density

Keep native system title bars, resize controls, native dialogs, window shortcuts
and platform conventions. Do not implement custom title bars or frameless windows.
Use a stable navigation rail at the left, a page header and flexible workspace.
Use medium density: a 4-pixel layout rhythm, 8–12 for related controls, 16 for
normal section spacing, 24 for major gutters, 32 for spacious separation.
Default page inset 24; compact inset 16. A 2-pixel gap is reserved for connected
control groups. Normal form controls are 44–48 high; compact icon targets at
least 40 x 40, with 48 preferred for high-frequency or isolated actions.
Never shrink text or click targets to fit an overcrowded layout; reflow instead.

| Layout property | Target logical pixels |
| --- | ---: |
| Minimum client area | 720 x 420 (preserve) |
| Initial client area | 1120 x 780 (retain unless tested improvement) |
| Compact rail | 80 |
| Expanded rail | 216 |
| Expand rail at window width | 1120 |
| Two-pane workspace content width | >= 844 |
| Left pane minimum / preferred | 400 / approximately 400–480 |
| Right pane minimum | 420 |
| Pane gap | 24 |

Use actual available content width, not physical monitor size or device name.
The 1120 expanded-rail target is an intentional change from the old 1000 threshold
so a two-pane workspace need not collapse when the rail expands. Confirm this
with actual insets, scrollbars and layout constraints; if necessary, prioritize
workspace continuity by keeping the rail compact until both panes fit. Update
breakpoint tests to check the new contract, not to skip old coverage. Below the
two-pane threshold use a single vertically scrollable workflow; ensure all
controls and results remain accessible at the minimum client size. Avoid nested
scrolling where possible; the transcript reader may have its own viewport.

On wider windows give most extra space to the reading pane; do not stretch form
fields and paragraph line lengths without limit. Preserve focus, draft values,
selection and scroll positions through reflow, navigation, appearance and locale
changes. Existing mounted pages and backend ownership remain the default.
The shared active-operation area stays accessible from every destination.

### Screen requirements

#### Transcription

The primary workflow is Source → Recognition settings → Start → Progress → Read
and export. Give the user a clear path through these actions without hiding the
advanced controls needed by experienced users.

| Region | Target design and UX |
| --- | --- |
| Source | Prominent but restrained tonal surface, URL/file field and clearly labeled file chooser; retain native file dialog and Ctrl+O |
| Basic settings | Connected single-select model group for Small / Medium / Turbo, language selection with the existing searchable dialog, output location |
| Advanced settings | Accessible disclosure with grouped compute, recognition, media/cache and credentials parameters; preserve every existing option and default |
| Primary action | One dominant 56-high start action; clear disabled reason/context when unavailable; retain Ctrl+Enter |
| Result | Main reading pane with meaningful empty, streaming, ready and unavailable states; stable result title, path and export actions |
| Exports | Compact labeled actions for full TXT, SRT and VTT, with secondary directory/log actions; wrap on narrow screens |
| Active operation | Persistent task status, determinate/indeterminate indicator, ETA if known, and clearly labeled cancellation; distinct task/result identities |

Do not make the entire left form a grid of identical cards. Group related
settings through typography, spacing and connected surfaces. Preserve custom
model paths, language auto-detection, prompt/terms, threads/chunks/jobs, VAD,
working audio, cache controls, file/browser cookies and all retry/error actions.
Do not persist cookies. Do not introduce drag-and-drop, editing, timestamps or
new export behavior as visual affordances without implementing and testing them.

The reader must be a document workspace rather than a small disabled text field.
Expand its viewport with the window and preserve read-only selection/copy and
streaming behavior. Do not auto-follow while the user is reading older content
or selecting text. Keep the existing return-to-latest action and tail-preview
notice. Preserve independent active-task and selected-history results; label them
explicitly when they differ and retain the return-to-current-result action.
Never fabricate percentages or ETA. Keep cancellation reachable in other pages.
Show errors in context with selectable technical details and real recovery actions.

#### History

Use grouped list rows with clear title, model, date and textual status. Establish
visual hierarchy within each row, with selected/hover/focus/disabled states.
Retain refresh, unavailable-result handling and opening a saved result. Where the
existing date roles reliably support it, group records by date without changing
backend ordering or result identity. Search/filter is a desirable UX enhancement,
not permission to show a nonfunctional field or to redesign history persistence;
implement only with a real model/filter and tests. Empty and error states should
explain what happened and offer available next actions, without decorative clutter.

#### Models

Use selectable model cards or rows, not visually identical generic buttons.
Distinguish selected model from installed/verified/download/corrupt states and
provide concise, factual speed/quality descriptions. Do not infer model size,
accuracy or installation status from the name; use existing verified metadata
or omit unavailable values. Keep download, local import, VAD import, backup and
recover, cancel, storage path and diagnostic text. If progress appears both here
and in the shell, both reflect the same backend state; avoid competing primary
cancel actions. Respect model locks and worker lifecycle.

#### Settings

Group appearance and language into coherent connected surfaces: theme mode,
color source, palette scheme, presets/custom HEX, reduced motion and interface
language. Include a small real-palette preview of a filled action, selected state,
surface, body text and status; preview must not start any task. Use connected
single-select groups where choices are few, menus for longer options and a
switch for persistent binary preferences. Keep file/image picker and refresh,
source availability feedback, and system mode separate from wallpaper source.
Change appearance live without losing active work. Preserve Russian/English
localization and existing settings migration behavior.

## Elevation & Depth

Use tonal elevation first. Maintain a flat base workspace, low-tonal navigation,
contained form/reader regions and stronger surfaces for floating dialogs or menus.
Do not add shadows to every card. Reserve subtle elevation/shadow for genuinely
floating content; use a clear outline or scrim where needed for separation.
Avoid glassmorphism, blurred wallpaper, transparency as a primary surface,
heavy gradients and layered effects that compete with text or CPU recognition.
Ensure dialog boundaries and text remain visible in both modes and in Neutral.

## Shapes

Use the named radius scale in YAML and make shape contrast purposeful. Text fields
and small controls use moderate corners; related content uses 16; prominent
contained panels and dialogs may use 28. Filled main actions are pill-shaped
at rest; pressed or selected states can move toward a smaller radius according
to the Expressive component pattern. The `full` token means half the shorter
actual dimension in QML, not a literal enormous corner radius.

Connected controls use large outer corners and small inner corners. For a
three-item group, the first and last item retain outer rounding while middle
edges use the 4–8 radius range; selection may become pill-shaped with a visible
state indicator. Keep a stable target/label area while the shape changes. Use
public per-corner Rectangle properties (available in Qt 6.8) or measured paths
for more complex contours. Do not approximate every expressive shape with an
unrelated generic capsule or invent a new radius for each page.

## Motion & Micro-interaction

Full Expressive motion is the normal mode, not a requirement for continuous
movement. Every animated state must convey a meaningful change. Separate
**spatial** transitions (position, size, shape) from **effects** (color, opacity,
state layers). Use bounded spring-like easing for deliberate spatial changes and
controlled easing for effects. Prefer the actual component/motion specifications
from `m3-expressive` where they fit desktop and the Qt baseline.

The following are project target durations/settling ranges, not official spring
constants. Centralize motion in `UiStyle.qml` or an equivalent shared token
layer. Measure and refine rather than hardcoding one duration everywhere.

| Token / interaction | Default | Reduced motion |
| --- | --- | --- |
| Hover state layer | 90–120 ms | Immediate |
| Press shape/state | 100–150 ms | Immediate |
| Selection / connected group shape | 200–320 ms, spring-like | Immediate |
| Disclosure / panel reflow | 220–320 ms, bounded | Immediate |
| Page change | 160–240 ms, restrained fade/short spatial transition | Immediate |
| Dialog / popup | 160–220 ms, focus-safe | Immediate |
| Palette change | 180–250 ms, coherent interpolation where contrast remains safe | Immediate |
| Determinate progress | Smooth short updates, optional slow wave while active | Static geometry, actual value |
| Indeterminate loading | Meaningful looping wave or shape morph only while active | Static marker and explicit status text |

Use reversible transitions: rapid clicks, resizing, cancellation, navigation or
palette changes must not queue stale animations or leave the control between
states. Keep focus and hit geometry stable; avoid layout feedback loops and
animation of expensive whole-page layers. Do not delay actual backend actions
until visual effects finish. State truth comes from backend properties.

Qt 6.8 public APIs are the baseline: `Behavior`, `NumberAnimation`,
`ColorAnimation`, `Transition`, suitable easing and bounded spring-like QML
animation. Use paths/shapes for waves or morphs only where justified and tested;
prefer efficient rendering over elaborate per-frame Canvas or shader work.
No new Qt minimum or rendering dependency just for an effect. If a desired
morph is impractical, use an expressive, accessible simpler transition and
record the deviation. Do not claim a true physical spring if only easing is used.

Pause infinite animations when the corresponding operation or visibility ends;
no periodic decorative animation while idle. Reduced motion must suppress loops
and spatial effects immediately, including when toggled mid-task. Retain state
feedback, actual progress and status text. Verify on the software rendering
path used in tests and on native hardware rendering. Profile idle and active
GUI during CPU transcription, record frame/CPU evidence, and resolve animation
regressions; 60 Hz smoothness is a target, not a guaranteed performance claim.

## Voice & Content Strategy

Use concise, descriptive labels and action verbs. Russian remains the source
language for translatable QML/C++ strings; maintain the English catalog and
placeholder equivalence. Do not hardcode untranslated new interface text.
Keep technical values, paths and transcript content verbatim; preserve the
recognition language names and codes from the existing source of truth.

Distinguish task states (starting, running, cancelling, finalizing, completed,
interrupted, failed) and model states with accurate wording. Do not call a task
completed until backend verification says so. Errors should explain what failed,
what was preserved and what the user can do next, if known. Show ETA only if
available, never as a guarantee. Avoid celebratory messages during routine work.
Use visible labels for important actions; icon-only controls need tooltips and
accessible names. Preserve meaningful keyboard shortcuts and native dialog behavior.

## Components

### Implementation contract

Evolve the existing shared QML components rather than copy styling into each page.
`gui/UiStyle.qml` owns semantic roles and shared typography, shape, spacing,
state and motion tokens. `gui/theme.cpp` owns dynamic palette resolution.
Use existing `Ui*` components and public Qt Quick Controls/Templates APIs;
introduce a reusable component only where an actual repeated pattern requires it.
Do not add a second UI framework, a second parallel theme controller, private Qt
APIs or web/Compose dependencies. Retain `objectName` test hooks and accessible
semantics or update corresponding tests deliberately.

| Component | Required target behavior |
| --- | --- |
| `UiButton` | Filled, tonal, outlined and text variants; 44 standard / 56 main action; explicit selected, pressed, hover, focus and disabled states; shape response |
| Connected button group | Single/multi-selection only when semantics warrant it; shared outline rhythm, 2 gap, shape transition, visible selection, arrow/tab keyboard behavior consistent with radio/toggle semantics |
| Icon button / `UiIcon` | Standardized Material Symbols, preferably pinned local SVG assets or tested glyphs with correct licensing; 20–24 icon in >=40 target, tooltip and accessible name; no emoji icons or handmade inconsistent strokes |
| Navigation rail | Stable compact/expanded modes, primary destinations, selected tonal indicator, icon + label where possible, compact tooltips and explicit accessible names |
| `UiField`, `UiTextArea` | Outlined or filled semantic variant; visible labels, focus, selection, placeholder, disabled/error text; no clipped or inaccessible floating labels |
| `UiCombo`, `UiSpin` | Native keyboard semantics, readable values and popup items, focus/hover/pressed states, range validation retained |
| `UiCheck`, `UiSwitch` | Clearly distinguish checked/unchecked and disabled; meaningful indicator geometry and motion; labels clickable through native control behavior |
| `UiCard` / grouped rows | Filled or outlined containment, shared shape scale; distinguish selectable from static surfaces; do not use clickable card wrappers around independent interactive children |
| `UiProgress` | Expressive linear/wavy determinate variant and clear indeterminate variant; no wave that misrepresents percentage; static reduced-motion variant; accessible status and value |
| Loading indicator | Bounded morphing shape for actual unknown-duration work where useful; do not replace measured progress with a spinner |
| `UiStatus` | Text + optional icon, semantic state and contrast; no reliance on color alone |
| Dialog / menu | Semantic elevated surface, native focus trap/return, keyboard dismissal as appropriate, bounded content, actual actions |
| Tooltip / transient feedback | Accessible label and supporting hint; only add snackbars for actionable/noncritical feedback, never hide durable errors there |
| Chips / split buttons | Optional when real workflow calls for them; not mandatory decorations or substitute checkboxes |

Use a consistent icon family (Material Symbols Rounded is the target). Package
only needed licensed assets; preserve provenance and verify asset loading in
AppImage and Windows ZIP. Native OS dialogs and app identity artwork are exempt
from component shape and typography rules. Do not change the app logo or OS
window decorations as an incidental redesign.

### Accessibility and states

Every interactive component must cover rest, hover, pressed, focus-visible,
selected/checked (where applicable), disabled and error (where applicable).
Use matching foreground/background roles; typical neutral state-layer opacity
is 8% hover and 10–16% pressed, adjusted to actual contrast. Provide a clear
keyboard focus outline (target 2 logical px, with adequate contrast) distinct
from hover. Keep focus order natural, Enter/Space activation and Escape dismissal
where appropriate. Do not introduce keyboard traps or duplicate accessible
controls; grouped items expose the selected/checked state and readable names.
Do not convey errors, progress or model availability through color alone.

### Gallery and acceptance

Extend `gui/ComponentGallery.qml` into the living test surface for variants,
long labels, color/selection states, error and reduced motion. Do not require
network or user data for gallery execution. Use `tests/test_qml.cpp`,
`tests/test_theme.cpp`, `tests/test_transcript_view.cpp`, controller and GUI/CLI
integration tests instead of introducing a parallel test infrastructure.

| Acceptance area | Required evidence |
| --- | --- |
| Themes | All four schemes in light/dark; seed changes, persistence, invalid source/ID fallback; representative combinations including high/low chroma seeds |
| Layout | 720 x 420, 1120 x 780, wide desktop; both sides of rail and content breakpoints; no clipped or unreachable controls |
| DPI | 100%, 150%, 200%; correct text/geometry and native rendering |
| Localization | Russian and English, long strings/paths, mixed-script transcript, no missing translations |
| Input | Tab/Shift+Tab, Enter/Space, shortcuts, keyboard navigation/selection, pointer states, native dialog focus return |
| Lifecycle | Idle/start/run/cancel/finalize/complete/fail/interrupted, selected history independent of active task, model operations and recovery |
| Transcript | Streaming/selection/scroll preservation, follow-latest, tail notice, full-file/export actions, long text |
| Motion | Rapid reversal, navigation/resize/theme switch during a task, reduced motion toggled mid-animation, no idle loops |
| Performance | Compare idle/active CPU and frame behavior with baseline; measure meaningful regressions, especially software and native rendering |
| Packaging | Fonts/icons/licenses present, actual GUI assets load offline in target AppImage/ZIP; native Linux and Windows validation recorded separately |

Use `TRANSCRIBE_GUI_VISUAL_DIRECTORY` and existing QML screenshot tests to capture
before/after gallery and page states. Inspect real screenshots, not only mockups.
Run existing `all_qmllint`, `gui_translations` and applicable CTest suites as
documented in `AGENTS.md`. For new components, add focused assertions without
weakening existing functional or lifecycle tests. For native platforms that are
unavailable, record the gap; an offscreen Linux test is not Windows acceptance.

## Do's and Don'ts

**Do:** preserve Qt-free core, JSONL v1, backend state ownership, all current
capabilities, settings compatibility, security and localization. Make the most
important action obvious, favor grouped tonal surfaces, use dynamic semantic
colors, reserve the strongest visual emphasis for important actions, and keep
the reading surface quiet. Review every visible state, not only the happy path.

**Don't:** turn the application into an Android clone, a generic card dashboard,
a browser-style frontend or a glass desktop widget. Do not add gratuitous hero
banners, decorative animations, placeholder features, competing primary actions,
fixed purple branding, manual magic colors, unnecessary shadows, or repeated
labels. Do not simplify away advanced options, native behavior or error recovery.
Do not swap GUI frameworks or upgrade Qt solely to mimic a visual reference.

### Rollout and design decisions

1. Capture the current GUI baseline and map existing states/actions to the target.
2. Implement centralized tokens, fonts/icons and color scheme support; verify
   compatibility, persistence and packaged assets before replacing pages.
3. Implement and test reusable components and state/motion variants in the gallery.
4. Redesign shell and each of the four pages, preserving all backend contracts.
5. Refine animation and reading behavior; profile under real CPU load.
6. Run visual, accessibility, localization, functional and package acceptance.

Each step should be reviewable and independently testable. Treat the YAML tokens,
runtime semantic color contract and chosen visual direction as the baseline.
Adjust a specific token only for a measured desktop, accessibility or
implementation reason. Record intentional
changes and deviations in this file and relevant implementation documentation.
Do not silently substitute a generic Material UI for Expressive. Implementation
may be incremental; do not describe an unimplemented feature as finished.

References: [Material 3](https://m3.material.io/),
[Google Expressive design research](https://design.google/library/expressive-material-design-google-research),
[Qt 6.8 Rectangle](https://doc.qt.io/qt-6.8/qml-qtquick-rectangle.html),
[Material Symbols](https://fonts.google.com/icons),
[DESIGN.md format](https://github.com/google-labs-code/design.md).

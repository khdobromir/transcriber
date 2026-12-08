# Material You interface

Transcribe uses Qt Quick Controls Material as the startup style, with application
components for a shared Material 3 palette. The style never changes after QML
registration. Appearance and language updates preserve the window and mounted
pages; the backend owns the editable launch draft, active operation and selected
history result. Cookie fields remain in memory and are not persisted.

## Appearance

Settings offers system/light/dark modes, Tonal Spot, Expressive, Vibrant and
Neutral schemes, wallpaper, a local image, four seed presets, a HEX color, and
reduced motion. Scheme selection is stored independently of the seed source
and mode. The first-run defaults are Tonal Spot, wallpaper and system mode.
An unknown scheme ID falls back to Tonal Spot. Missing sources preserve the
last successful seed across restarts, falling back to
`#6750a4`. Palette calculations are local and never upload images.

The pinned Material Color Utilities sources and documented portability patches
are under `third_party/material-color-utilities`. The algorithm composites alpha
on white in sRGB, fits inside 128 × 128, quantizes with Celebi (128 colors), scores
one candidate, and builds light/dark palettes for the selected scheme at
contrast 0.0. Scheme changes reuse the current seed even during image analysis.
Decoder subsampling is used where supported. All semantic colors come from the same
scheme; selected text and keyboard focus have explicit colors.

The cache contains at most 16 successful seeds and no original images. Its
identity includes content SHA-256, library revision and algorithm version 2.
Settings, seed and selected source persist under `ui/appearance`.

Supported images: PNG, JPEG, WebP, GIF, BMP. Animated formats use only frame zero.
Limits are 64 MiB input, 32 million pixels, 16384 pixels per side and a 128 MiB
QImageReader allocation ceiling. This is not a total-process RSS guarantee.
One worker and one newest pending request bound concurrency. Events coalesce for
300 ms; superseded results cannot replace the current theme. Transient failures
retry after 5, 30 and then 60 seconds even when metadata is unchanged.

## Desktop integration

* Omarchy reads `~/.local/state/omarchy/current/background`. The link, target and
  containing directories are watched and re-armed after replacement. A selected
  still stays authoritative even when it has a paired intro video. A selected
  video uses one frame through the bundled FFprobe/FFmpeg, with a five-second
  deadline and cancellation. No wallpaper playback is added.
* Windows selects the primary display explicitly through native monitor
  geometry and `IDesktopWallpaper`. Different monitor wallpapers and slideshows
  do not use `GetWallpaper(nullptr)`. A solid background uses the desktop color.
  Native setting/display notifications, focus and a 30-second poll refresh the
  source. Moving the app window does not select another monitor's palette.
* Other Linux desktops use manual picture/color selection. The app never writes
  desktop configuration.

System mode uses `QStyleHints::colorScheme`. If unknown on Omarchy, it follows
`mode`, `theme_type`, `light.mode`, then background luminance in the current theme.
Unknown mode falls back to dark. Explicit light/dark overrides detection.

## Layout and component policy

The application font is Roboto Flex with system glyph fallback. Navigation
uses the four embedded Material Symbols Rounded glyphs. Both resources are
available offline. See [font provenance and licenses](../../third_party/README.md#gui-fonts).
The selectable transcript uses 16 logical pixels and Qt's text line metrics.
It has no fixed 26-pixel line box.

The supported minimum client area is 720 × 420 logical pixels. All pages scroll.
Navigation switches between 80-pixel icons and a 216-pixel labeled rail at window
width 1120. Transcription switches to two columns at 844 pixels of available
width after insets and the scrollbar gutter. The form has a separate source
panel and a 56-pixel start action. In two columns the form caps at 480 pixels
and the transcript reader expands into the remaining width and height. Active
operation progress and cancellation stay in the shell. The source, result and
history selection are independent.

History rows show the result title, status, model and a date formatted for the
interface language. Arrow keys move the focus outline through the list. Enter
or Space opens an available result. The viewed result keeps its tonal selection
and checkmark when focus moves elsewhere. Opening a result focuses the reader
and brings it into view in the single-column layout. Results are ordered
chronologically.

Models identifies the selected preset and groups installation, verification and
recovery feedback with the download and import actions. The text describes the
latest model operation. There is no background hash scan or per-preset verified
badge. The shell provides the model cancel action.

Settings previews the live palette with a reading surface, a primary action
sample, a selected state and a status sample. The samples are static UI with no
task actions. The preview wraps below the source controls in the compact layout.

| Component | Implementation and state coverage |
| --- | --- |
| Button / navigation | Qt Quick Templates, semantic fill/ink, bounded press and selection shapes, hover state layer, disabled and focus |
| Connected choice group | Model and appearance mode use exclusive, radio-accessible buttons with a 2-pixel gap. Tab enters at the selected option, arrows select adjacent options, and Home/End select the extremes. Shape transitions preserve all button widths |
| Text field / transcript | Templates, outlined/container surface, selection and focus; no floating-label animation |
| Checkbox / switch | Templates, bounded indicator size and switch thumb movement with native drag tracking |
| Combo / spin box | Templates with public popup/delegate/indicator APIs; no Material private helpers |
| History row | Public ListView and ItemDelegate; semantic hover and press layers, persistent tonal selection and a separate focus outline |
| Dialog / card | Public Dialog/Pane with semantic surfaces; dialog enter/exit transitions disabled |
| Progress | Rounded linear active segment, separated track and determinate stop mark. The shell represents the active operation with motion. Its duplicate indicators in task and model details show the same state statically |

Controls use Material's fast spatial and effects curves with the desktop timings
in DESIGN.md. Spatial feedback is bounded to the control and does not change hit
areas. State layers use the current palette without interpolating semantic color
pairs. The advanced disclosure uses a short translation after opening, so layout
and focus settle immediately. Reduced motion applies final geometry and state
layers immediately. Page, dialog and palette changes are immediate. This keeps
focus handoff and contrast independent of full-surface transitions.
Indeterminate progress sweeps only while visible, including stopping in a
minimized window. Reduced motion displays a centered mark for unknown progress.
Determinate progress moves only when the reported value changes. The flat
indicator uses rectangles so a CPU transcription can share the window with it.

`ComponentGallery.qml` and the GUI tests exercise normal, hover, press, focus,
selection, disabled and reduced-motion states in both themes. Decoration opacity
is used for disabled controls; text contrast thresholds concern enabled content.

## Build and acceptance

Use the existing GUI build presets. Qt LinguistTools is required to update and
validate the English catalog. Test targets include `test_theme`, `test_qml`, and
the existing controller, process, translation and real-speech suites. The
`TRANSCRIBE_GUI_VISUAL_DIRECTORY` variable saves reproducible component/page
screenshots using synthetic input.
Set `TRANSCRIBE_GUI_MOTION_DIRECTORY` for `gui_qml_materialComponentStates` to
record numbered frames from the live component gallery for a short clip.

MSVC builds retain compiled QML bytecode and use Qt's public `--only-bytecode`
cache-generator option. Qt 6.8's script-to-C++ output otherwise triggers C4702
inside SDK conversion templates. Application C++ still uses `/W4` and `/WX`;
QML lint and runtime tests remain enabled.

The local acceptance platform is Omarchy x86_64 / Wayland. Record the actual OS,
Hyprland, Qt, display resolution, scale and client size. Exercise both languages,
both modes, 100/150/200% scaling, 720 × 420, the navigation threshold in both
directions, and the two-column threshold. The release-package validation for
Windows 11 x64 remains open until it runs on an actual Windows machine; mocks
and a Linux build do not constitute Windows acceptance.

`scripts/package-linux-preview.py` builds a diagnostic AppImage using an
explicitly SHA-256-verified release as the source of unchanged bundled tools,
a Qt 6.8.3 build with `CMAKE_SKIP_RPATH=ON`, and the locked appimagetool. It copies
Material/QML/image plugins, resolves runtime dependencies, includes the new
license, and records the actual glibc requirement and a worktree fingerprint.
It does not inherit compatibility claims from the base bundle or modify the
installed application. The ordinary release builders remain separate.

A finished acceptance report must identify the exact package SHA-256 and record
all tested and unverified scenarios, including real speech and TXT/SRT/VTT.

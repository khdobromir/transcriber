# User guide

[Quick Start](quick-start.md) · [CLI](cli.md) · [Русский](ru/guide.md)

For package downloads, SHA-256 verification and launch instructions, see
the [v0.5.0 quick start](quick-start.md#verify-and-launch).

## Inputs and models

Supply one local audio/video file or one plain HTTP(S) URL. Conversion uses
FFmpeg; URLs use yt-dlp and depend on the site's current extractor/access rules.
Only use material you are authorized to process. Live streams are rejected.

In current builds, use **Recognition language** on **Transcription** or
`--language CODE` in the CLI. The picker searches codes and both English and
Russian names. Select **Auto-detect** or pass `--language auto` to detect the
language locally. The default is Russian (`ru`), and the GUI remembers the
selection independently of its interface language. Recognition transcribes
the original speech. The v0.5.0 packages use Russian recognition.

Automatic detection uses the start of each chunk's audio after VAD when enabled.
It chooses one language per chunk with the same model loaded for transcription.
Short, quiet, noisy or mixed-language recordings can yield uncertain results.
Choose a known language manually for a recording with one language. For speech
that switches languages within one chunk, split the recording by language if
you need separate transcripts. The terms prompt supplies context to the model.

The presets map to quantized models: `small` → `small-q5_1`, `medium` →
`medium-q5_0`, `turbo` → `large-v3-turbo-q5_0`. The GUI defaults to medium unless
a valid prior selection exists. Speed, memory and accuracy depend on the CPU
and input; small is a useful first test, not an accuracy guarantee.

Select a preset on **Transcription / Расшифровка**, then download it with VAD on **Models / Модели**.
Download and import verify the exact SHA-256 in [models.tsv](../../scripts/models.tsv).
Import recognition and VAD files separately, matching the selected preset.
An arbitrary GGML file cannot be imported as a known preset. Advanced GUI/CLI
also accept a custom model path; the preset manager's hash guarantee does not
extend to arbitrary custom paths. VAD is enabled by default and needs its own
model; disable it explicitly if unavailable.

The presets are multilingual. One model serves the languages it supports.
English-only custom models require the explicit setting `en`; use a
multilingual model for auto-detection. The `yue` code requires a model with a
Cantonese token, such as `turbo`. Run `transcribe --list-languages` for engine codes.

Downloads can reuse valid partial files through HTTP Range. An installed corrupt
model is preserved; the explicit backup-and-recover action copies it before
replacement. A wrong imported file does not replace the installed model.

## Tasks, results and history

The GUI runs one task at a time. Input/model controls lock while a task or model
operation is active. Advanced settings expose threads, chunks, workers, VAD,
terms, cookies, cache and working-audio retention. GUI thread/worker value `0`
means automatic; CLI explicit `--threads`/`--jobs` require positive integers.

Live TXT grows in recording order, even with parallel chunks. The GUI shows up
to the last 512 KiB; **Full TXT / Полный TXT** opens the complete file on disk. Subtitles
are finalized after successful recognition/merge. The result is complete only
after the backend, manifest and all three exports agree. A progress bar at 100%
can still be followed by export/validation failure.

Use **Cancel / Отменить** or CLI Ctrl+C. Cancellation before completion preserves partial
text and working files when available; it does not resume ASR at the previous
position. Retry starts a fresh task with the same in-memory settings. Late cancel
cannot undo a saved success. Forced termination, OS shutdown and Windows console
close do not guarantee final file publication.

History scans the selected output roots in the background. Selecting an older
result does not change the current task; **Show current task result / Показать результат текущей задачи**
returns to it. Removed results appear unavailable. History also understands older
`source.txt` results; it does not duplicate the transcript in settings.
For a saved result with a source in `result.json`, **Transcribe again…** fills the form
with its source, requested language, model, threads, chunks, workers and VAD.
Review the form before starting a new run. Add any necessary prompt or cookies
in the advanced controls. Older manifests without a language fall back to Russian.
See the [CLI reference](cli.md) for the recorded language fields.
Keyboard shortcuts: Ctrl+O opens input, Ctrl+Enter starts, Ctrl+Q closes, F5
refreshes history. Native export opening needs an associated OS application.

## Appearance and language

In the current GUI, open **Settings** to choose a palette from the desktop
wallpaper, a local picture, a preset or a custom HEX color. Wallpaper palettes
are available on Windows and Omarchy. The preview updates as you make changes,
and image processing stays on your device.

Under **Appearance and language**, choose a **Theme mode** (System, Light or
Dark) and a **Color scheme** (Tonal Spot, Expressive, Vibrant or Neutral).
These settings are independent of the palette source. Enable **Reduce motion**
to limit animation. The default is System mode, Tonal Spot and desktop wallpaper.

**Interface language** offers Automatic, Русский and English. Automatic chooses
Russian on Russian systems and English otherwise. These preferences take effect
immediately, preserve the current task and inputs, and are saved between
launches. Native OS dialogs may use the system language.

## Data and upgrades

| Data | Linux | Windows |
|---|---|---|
| Models/default-model | `~/.local/share/transcribe` | `%LOCALAPPDATA%\Transcribe` |
| Results, default parent | `~/Transcriptions` | `%USERPROFILE%\Transcriptions` |
| Downloaded-media cache | `$XDG_CACHE_HOME/transcribe/media` if absolute, otherwise `~/.cache/transcribe/media` | `%LOCALAPPDATA%\Transcribe\cache\media` |
| GUI settings/history paths | Qt user AppConfigLocation, `settings.ini` | Qt user AppConfigLocation, `settings.ini` |

`TRANSCRIBE_HOME` overrides model/application data on both platforms. It does
not override Linux cache or result locations. `TRANSCRIBE_GUI_SETTINGS_FILE`
selects a separate settings INI for isolated tests; output and cache have their
own controls. Set overrides before starting the GUI/CLI.

Replace the complete ZIP/AppImage to upgrade the application. User data lives
outside it and is retained. Keep the bundled CLI/tools together: incomplete
packages deliberately fail instead of using tools from PATH. Do not copy new
executables into an older package. Linux `install.sh` is a separate CLI source
installation route, not an AppImage updater.

On Windows use short parent paths: input paths over 240 UTF-16 units and result
parents over 169 units are rejected to leave room for external-tool suffixes.
Long-path manifests do not remove these deliberate integration limits.

## URL cache and authentication

Downloaded media is reused by default, with a 10 GiB managed-cache limit.
**Download again / Скачать заново** / `--refresh-cache` bypasses a hit and refreshes it;
`--no-cache` disables reads/writes. The cache is local media, not a recognition
resume store. Source files are never deleted by working-file cleanup.

For authorized restricted sources, use either a Netscape cookies file or a
yt-dlp browser/profile specification (`firefox`, `chromium:PROFILE`). The two
authentication options are mutually exclusive. Cookies and prompts are not
saved in GUI settings; retry retains task parameters in memory. Tool logs and
source metadata can still contain private URLs or paths: redact before sharing.

Downloader calls ignore ambient config/cache directories and disable playlists
and plugin directories.
Custom extractor plugins are unsupported. Source installation needs
a yt-dlp supporting `--no-plugin-dirs` (bundled version: 2026.08.19). An extractor
failure is not proof of an ASR failure. See [troubleshooting](../troubleshooting.md).

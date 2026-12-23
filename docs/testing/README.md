# Testing

[Developer guide](../developer/getting-started.md) · [Integration matrix](integration-coverage.md)
· [Candidate checks](candidate-validation.md) · [Manual checks](manual.md)

Use a build preset from [source instructions](../build/from-source.md). Run
`ctest --preset linux-gui-debug -N` to see the actual suite inventory: platform,
GUI and FFmpeg availability affect it. Models/account credentials are unnecessary
for ordinary CTest. Linux installer tests substitute network/build tools and use
temporary HOME; run them without sudo.

| Layer | What it establishes | What it does not establish |
|---|---|---|
| `unit` | CLI/audio/features, protocol/export boundaries, package helper/static-source contracts | Full engine accuracy, deployed package startup |
| `integration` | Native platform/processes, real FFmpeg where available, mock-Whisper pipeline, machine JSONL, GUI with real CLI | Live service compatibility or real model output |
| `installation`, `preflight` | Isolated installer/upgrade/error behavior, smoke prerequisite handling | Your existing installation/data compatibility without a matching scenario |
| `gui` | Controller/model local-HTTP cases, real QML window/keyboard, DPI 100/150/200% | Native dialogs/portal/clipboard on each desktop |
| Explicit real smoke | Pinned engine/model/input and checked exports across process/frontend boundary | WER or a general speed/accuracy guarantee |
| Final package smoke | Actual setup/ZIP/AppImage hashes, clean environment, bundle/source/notice policy | An untested native desktop or a rebuilt artifact |

```sh
ctest --preset linux-cli-debug -L unit
ctest --preset linux-gui-debug
TEST_CASE_FILTER=reliability_ ctest --preset linux-cli-debug -R '^pipeline$' --repeat until-fail:20
cmake --build out/build/linux-gui-debug --target all_qmllint
(for script in install.sh scripts/*.sh; do bash -n "$script" || exit 1; done)
shellcheck -x install.sh scripts/*.sh
```

`TEST_CASE_FILTER` selects the C++ harness's case-name substring; no match fails
instead of passing silently. QtTest accepts its own function-name arguments.
Keep Linux permission/symlink/signal assertions alongside portable Windows
cases; equal suite counts are not a portability requirement.

## Static analysis and sanitizers

Static CI also checks changed owned C++ ranges with clang-format 18.1.8.
The local command and tool setup are in [CONTRIBUTING](../../CONTRIBUTING.md#formatting).
PR uses its base SHA; manual dispatch uses the merge-base with
`origin/master`. Vendor/generated trees and untouched old code are excluded.
Formatting does not replace compilation or static analysis.

`dependency_pins` compares the installer, CLI smoke, GUI workflow fetch/checkout
and both platform Whisper manifests offline. Fixture tests reject one changed
declaration and accept a consistent update. This complements existing source/hash
mapping checks; a real dependency upgrade must also update clone tags, archive
hashes, Windows patch baselines and corresponding source mappings as applicable.

Install developer tools explicitly. The scripts do not install them:

```sh
cmake -S . -B out/build/analysis -DCMAKE_CXX_COMPILER=clang++ \
  -DCMAKE_BUILD_TYPE=Release -DTRANSCRIBE_BUILD_GUI=ON -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
CLANG_TIDY=clang-tidy-18 bash scripts/check-static.sh out/build/analysis
```

CI uses clang-tidy 18 and cppcheck. Analysis selects owned
src/tests/gui translation units, excluding generated/vendor code. Fixes are
disabled. An analyzer-only Qt include adjustment works around LLVM #62985
without disabling the NewDelete checker or changing normal compilation.
Cppcheck uses the Qt library model and the actual SDK's MOC revision and helper
markers. Suppressions need local explanations.

For Linux ASan/UBSan use a separate Clang build with
`-DCMAKE_CXX_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer -O1'`
and `-DCMAKE_EXE_LINKER_FLAGS='-fsanitize=address,undefined'`. Run CTest with
`ASAN_OPTIONS=detect_leaks=1:halt_on_error=1` and
`UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1`. Qt SDK is not instrumented.
Investigate sanitizer diagnostics rather than adding global suppressions. Local
sandbox ptrace/loopback restrictions must be reported, not presented as passes.

## Real and network checks

Linux `smoke_real` uses installed medium/VAD and whisper.cpp `samples/jfk.wav`:

```sh
out/build/linux-cli-debug/smoke_real --binary out/build/linux-cli-debug/transcribe \
  --app-home /path/to/isolated/data --artifacts /absolute/new/evidence
```

The parent of the new evidence directory must exist. The five-second English
sample uses `--language en`. The harness verifies a transcript keyword and the
export bounds. It uses installed prerequisites.
`scripts/ci-real-smoke.sh` is the explicit pinned-source/network bootstrap for
this separate check. Installed GUI real smoke uses
[russian-speech.json](../../tests/fixtures/russian-speech.json), the public
30–60 second interval, its license and small-model/input hashes.
For a local run against speech in another language, set
`TRANSCRIBE_REAL_LANGUAGE` to the corresponding code and use a matching sample.

Run `python tests/check_ytdlp_plugins.py /absolute/path/to/yt-dlp` explicitly to
check plugin isolation offline: an owned marker must load in the positive control
and stay unloaded after `--no-plugin-dirs`. Final AppImage/ZIP smoke runs the
same positive/negative check against the extracted bundled executable and records
its version. This is not a live extractor test.
Live URLs, optional cookies, cache refresh and native UI acceptance have separate
results. Never use personal credentials/media in public CI artifacts.

## CI and release evidence

[CI](../../.github/workflows/ci.yml) builds with warnings-as-errors and covers
Ubuntu GCC/Clang 18, Debian, Arch, native MSVC CLI, Windows Qt ZIP,
Qt 6.8.3 on Windows and Linux, Qt 6.11.2 on Linux, static analysis and
ASan/UBSan/LSan. Reliability/cache repeats run on Ubuntu GCC. Test logs and
configuration are retained even on failure. Native Windows jobs exercise CLI Debug/Release, GUI Debug, and the shared
GUI Release build used to test the ZIP and installer.
For Windows test DLL deployment, see [Build from source](../build/from-source.md#windows-development).
[Real Whisper smoke](../../.github/workflows/real-smoke.yml) runs on PRs into
`master`, by manual dispatch and on its weekly schedule;
[Linux portable](../../.github/workflows/linux-portable.yml) builds and tests a
single final AppImage, including offline Ubuntu/Debian payloads. CI and Linux
portable run their real ASR steps on PRs into `master` and on manual dispatch
with `real_smoke=true`; merges do not automatically rerun these workflows.
Final package checks compare the Linux launcher icons and both Windows PE icon
groups/images with the tracked derived artwork.

PR runs test the proposed merge tree (checkout uses the PR merge SHA, not its
head alone). For final release acceptance, manually dispatch all three workflows
on `master` and confirm each run's SHA matches the final commit, with real steps
executed and the final ZIP/AppImage artifacts verified. See the
[release procedure](../build/releasing.md#automated-package-evidence) for commands;
do not infer final-binary acceptance from a green PR or old runs.
Merge/release/publication require separate maintainer authorization and the
[release procedure](../build/releasing.md).

## GUI localization

`gui_translations` checks every extracted GUI string against the English TS
catalog, including finished translations and matching placeholders; extraction
uses a temporary directory and does not rewrite source files. `gui_controller`
checks locale selection, persisted preferences, preflight diagnostics and model
operations across language changes. `gui_cli_integration` switches languages
while actual CLI workers are held at a fixture barrier, then confirms the same
workers finish and publish TXT/SRT/VTT. `gui_qml_*` checks retained messages,
history, input text and keyboard focus. Minimum-window/palette scenarios run in
both languages at normal, 150% and 200% scale.

`protocol_contract` and `machine_protocol` check the optional bilingual JSONL
extension, malformed fields, size limits, old events and unchanged Russian CLI
output. Native OS dialogs and external-tool/OS diagnostic details may retain
their original language; transcript content is never translated. These tests use
fixtures and do not establish native desktop acceptance or ASR accuracy.

`gui_transcript_view` runs the large streaming/reading/selection regression in its
own process with a 60-second budget. Each general `gui_qml_*` scenario runs in a
separate process with its own 30-second budget, including the complete data rows
for palette tests. `gui_qml_registration` compares QtTest discovery against the
CTest scenario list and fails if a test is missing or listed twice. DPI 150/200%
variants remain separate. All original assertions remain enabled.

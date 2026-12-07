# Integration coverage

[Testing](README.md) · [CI source](../../.github/workflows/ci.yml)

`gui_cli_integration` runs Backend with the actual built `transcribe`. Only
FFmpeg, Whisper and yt-dlp are replaced by native deterministic tool fixtures.
The WAV and Unicode/space/emoji paths are controlled. Workers announce readiness
and PID after publishing partial text; barriers synchronize cancellation/races
instead of relying only on elapsed sleeps.

| Scenario | Linux | Windows |
|---|---|---|
| GUI → CLI → preview → completed/exports | GUI CI | GUI package CI |
| Multiple parts/workers, ordered TXT and subtitle offsets | GUI/pipeline CI | GUI package CI |
| URL temporary/final directory and cache reuse | Mock downloader | Mock downloader |
| Cancel after partial, descendants gone, retry | Native process fixtures | Native Job Object fixtures |
| Tool error 17, old saved result intact, retry | GUI CI | GUI package CI |
| History restart and independent preview | GUI CI | GUI package CI |
| Actual FFmpeg 1/2/17/256 splits and sample bounds | System FFmpeg | Pinned package FFmpeg |
| CLI/audio/features unit cases | Common cases plus POSIX permissions/symlinks | Common portable cases |
| Installer/signals/supervisor owner SIGKILL | Independent POSIX suites | Platform/Job Object cases instead |
| Protocol/model Range/recovery/state boundaries | Shared vectors and local HTTP | Shared vectors and local HTTP |

Equal suite counts are not required. Real ASR, deployed packages, live services,
optional cookies and native UI acceptance are distinct layers, not consequences
of mock integration passing.

See [CI and release evidence](README.md#ci-and-release-evidence) for the
toolchain matrix and candidate validation, and
[Static analysis and sanitizers](README.md#static-analysis-and-sanitizers)
for analyzer and instrumentation details.

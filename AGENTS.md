# Agent instructions

## Working principles

The maintainer owns product and engineering decisions; AI assists with implementation, investigation and review. Solve the requested problem, not an imagined future one. Prefer the smallest understandable change that meets the requirements. Explain significant trade-offs before introducing new dependencies, abstractions, public contracts or features. Do not equate lines of code, tests, documents or agent activity with progress.

Keep the project understandable, buildable and maintainable without AI. Write documentation for humans: explain non-obvious decisions and procedures, keep one canonical source per fact, and link rather than duplicate. Prefer compilers, tests, static analysis, sanitizers and measurements to AI opinions. Never weaken a check just to pass it.

## Project and canonical references

Transcriber is a native, local, CPU-first transcription tool for Linux and Windows: C++23, CMake, Qt Quick/QML (Qt 6.8 minimum), and pinned external whisper.cpp, FFmpeg and yt-dlp. Before editing, inspect `git status --short`, the relevant implementation and tests. Read only the documentation relevant to the task:

| Area | Source |
| --- | --- |
| Development and Git | `CONTRIBUTING.md`, `docs/developer/getting-started.md` |
| Architecture | `docs/architecture/overview.md`, `docs/architecture/adr/` |
| CLI/GUI contract | `docs/architecture/protocol-v1.md` |
| GUI lifecycle | `docs/architecture/gui-states.md`, `gui/states.hpp` |
| Visual design | `DESIGN.md` (target), `docs/gui/material-you.md` (implementation) |
| Build and verification | `CMakePresets.json`, `docs/build/from-source.md`, `docs/testing/README.md` |
| Distribution | `docs/build/releasing.md`, platform packaging guides |

Current code and tests establish implemented behavior; historical release evidence does not establish current acceptance. Report contradictions rather than silently choosing a convenient interpretation. Respect more specific nested project instructions when present.

## Skills

Use relevant installed `.agents/skills/` guidance, not every skill for every task. External skills are locked in `skills-lock.json`; their installed copies are not tracked source. Do not install/update unrelated skills or execute bundled scripts without understanding them. Report missing skills rather than inventing their contents.

| Skill | Apply when |
| --- | --- |
| `cpp-pro` | Writing or materially changing C++, particularly memory, resource ownership and concurrency |
| `qt-cpp-review` | Reviewing Qt/C++ integration, QObject lifetime, signals, threads and controllers |
| `qt-qml` | Writing or changing QML |
| `qt-qml-review` | Reviewing substantial QML changes |
| `m3-expressive` | Designing or changing Material visual components and motion |
| `qt-ui-design` | Desktop UX, adaptive layout and accessibility |
| `systematic-debugging` | Investigating defects and regressions before fixing them |
| `verification-before-completion` | Before claiming implementation or verification is complete |
| `ponytail` | All implementation tasks; prefer the smallest complete change. |
| `ponytail-review` | Review changes for unjustified complexity, duplication and unnecessary code. |

Ponytail must not override correctness, resource safety,
accessibility, compatibility, required functionality or
meaningful regression coverage. Prefer simplicity over line-count reduction.

## Engineering invariants

- Keep `src/` Qt-free; QML presents state and handles interaction, C++ owns tasks, validation, models and files. Preserve QProcess, argument vectors/stdin and JSONL v1 as the GUI/CLI boundary. No parallel transcription pipeline.
- Preserve public CLI defaults, result formats and paths; platform adapters own native behavior. Preserve ordered partial TXT, export validation, cancellation/commit arbitration, process-tree cleanup and independent GUI completion checks. A late cancellation must not revoke committed success.
- Preserve independent active-task and selected-result identities, backend draft, worker generations, stale-callback guards and state across theme/language changes. Keep bounded protocol parsing and isolated argument-based tool invocation.
- Follow C++ Core Guidelines and Qt ownership rules: RAII for native resources, explicit ownership (unique by default, shared only when genuinely necessary), no double ownership of parented QObjects. Check lifetimes, captures, buffers, bounds, overflow and exception paths. Respect thread affinity, use context-bound callbacks where appropriate, keep expensive work off the GUI thread, and preserve cooperative cancellation and teardown. No detached threads or sleeps as a synchronization substitute.
- Do not introduce needless templates, frameworks, abstraction layers or a higher Qt minimum. Test memory/lifetime changes with the existing static analysis and ASan/UBSan procedures, and race-sensitive changes with suitable targeted checks or TSan where supported. Report limitations.
- Read `DESIGN.md` for UI changes; evolve shared `Ui*` components and `UiStyle.qml`. Preserve existing functionality, accessibility, localization, dynamic themes, reduced motion and transcript selection/streaming. No simulated features or progress.

## Security and user data

Do not commit or expose credentials, cookies, private media/URLs, transcripts, model weights, secret-bearing logs or local configuration. Preserve non-persistence of cookies, input/path/size/hash/protocol validation, tool isolation, dependency pins, source mappings and license notices. Test installers against isolated temporary directories without sudo; never modify the user's actual installation or run account-dependent tests without permission.

## Change and verification

Establish scope and baseline; reproduce defects and identify causes; add focused regressions at the lowest meaningful boundary. For substantial changes, explain the approach and verification plan before editing. Implement, review the diff, run relevant fresh checks and update only affected canonical docs. Do not create speculative scaffolding or a parallel test infrastructure.

Use the existing presets (examples for Linux):

```sh
cmake --preset linux-cli-debug
cmake --build --preset linux-cli-debug --parallel 2
ctest --preset linux-cli-debug
```

```sh
cmake --preset linux-gui-debug
cmake --build --preset linux-gui-debug --parallel 2
cmake --build out/build/linux-gui-debug --target all_qmllint
ctest --preset linux-gui-debug -L gui
```

Run the full applicable suite for broad changes; use native Windows presets for Windows verification. Follow the canonical formatting (clang-format 18.1.8), sanitizer and packaging procedures. Preserve warnings-as-errors and all meaningful assertions. For UI work, capture and inspect actual screenshots using `TRANSCRIBE_GUI_VISUAL_DIRECTORY`; use `ComponentGallery.qml` and existing tests. Follow the visual acceptance criteria in `DESIGN.md`.

Distinguish compilation, mock ASR, real ASR, native desktop and exact-package acceptance. An unavailable platform, blocked command or old result is not a pass. Report concise evidence: changed behavior, relevant files, commands/results, unverified scenarios and risks. For review-only tasks, report findings without editing.

## Documentation and Git

Follow `CONTRIBUTING.md`. Synchronize both READMEs for user-facing changes; keep technical documentation in English and preserve dated evidence. GUI source strings are Russian; update the English TS catalog with `update_translations` and run `gui_translations` when strings change. Never translate transcript content or literal paths.

Follow the Git workflow and commit message requirements in `CONTRIBUTING.md`.

The agent may independently commit and push verified changes to the current feature branch. Commit messages must record enough factual context for the maintainer to independently understand the changes and write pull request descriptions.

The maintainer owns pull request descriptions, integration decisions, and release publication. Do not generate or submit pull requests unless explicitly requested.

Do not force-push, rewrite published history, merge into `master`, delete branches, create tags, or publish releases without explicit approval.

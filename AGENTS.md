# Agent instructions

## Scope and priorities

These instructions apply to the entire Transcriber repository. Follow more specific
instructions in nested `AGENTS.md` files when present. User requirements and
maintainer-approved changes take precedence over ordinary project conventions.
Prefer correctness, safety, portability, and maintainability over speed of delivery
or speculative optimization. Keep changes proportionate to the task.

## Project context

Transcriber is a native, local, CPU-first speech transcription application for
Linux and Windows. It uses C++23, CMake, and a Qt Quick/QML desktop frontend
(Qt 6.8 minimum). Speech recognition, media preparation, and downloads use pinned
external tools (whisper.cpp, FFmpeg, and yt-dlp).

Before editing, inspect `git status --short`, the relevant implementation and
existing tests. Read the applicable canonical documentation rather than assuming
that historical reports describe current behavior:

| Area | Source of truth |
| --- | --- |
| Development conventions | `CONTRIBUTING.md`, `docs/developer/getting-started.md` |
| Architecture and ownership | `docs/architecture/overview.md`, `docs/architecture/adr/` |
| CLI/GUI contract | `docs/architecture/protocol-v1.md` |
| GUI lifecycle | `docs/architecture/gui-states.md`, `gui/states.hpp` |
| Design | `DESIGN.md` (target design), `docs/gui/material-you.md` (existing implementation) |
| Build and tests | `CMakePresets.json`, `docs/build/from-source.md`, `docs/testing/README.md` |
| Distribution | `docs/build/releasing.md`, platform packaging documentation |

Resolve contradictions against current code, tests, and explicit requirements.
Do not silently treat an intended design or an old release report as implemented.

## Skills

Use project-local skills in `.agents/skills/`. External skills are managed through
`skills-lock.json`; their installed copies are not repository source. Read the
relevant `SKILL.md` and only the reference files needed for the task. Skills are
supplementary guidance, not authority to change project architecture or ignore
these instructions. Do not load every skill for every task.

| Skill | When to use |
| --- | --- |
| `cpp-pro` | Writing or materially changing C++ code; especially ownership, lifetimes, concurrency, memory, or native APIs. |
| `qt-cpp-review` | Reviewing changes to Qt/C++ integration, QObject lifetimes, signals, threads, and GUI controllers. |
| `qt-qml` | Writing or changing QML, bindings, components, layouts, and C++/QML integration. |
| `qt-qml-review` | Reviewing nontrivial QML changes before declaring them complete. |
| `m3-expressive` | Designing or changing visual components, tokens, interaction states, motion, and page composition. |
| `qt-ui-design` | Desktop UX, adaptive layouts, accessibility, localization, and UI design review. |
| `systematic-debugging` | Reproducing and investigating bugs, regressions, races, failures, and unexpected behavior before proposing a fix. |
| `verification-before-completion` | Before claiming any implementation, fix, or validation is complete. |

For meaningful UI changes, combine `m3-expressive`, `qt-ui-design`, and `qt-qml`;
review with `qt-qml-review`. For mixed C++/QML changes, also use the relevant C++
skills. If a skill is missing, inspect the lockfile and report the limitation;
do not invent its contents or silently install/update unrelated dependencies.
Do not change the skill set or lockfile without a task-related reason and user
approval. Do not execute a skill's bundled scripts blindly: inspect their purpose
and compatibility first.

## Architectural invariants

- Keep `src/` and `transcribe_core` independent of Qt. Keep QML responsible for
  presentation and user interaction; C++ owns tasks, validation, models, and files.
- Preserve the GUI-to-CLI process boundary: QProcess, argument vectors/stdin, and
  versioned JSONL protocol v1. Do not introduce a second transcription pipeline.
- Keep Linux and Windows native behavior in the existing platform/process
  adapters. Maintain public CLI defaults, result formats, paths, and compatibility
  unless the task explicitly changes them.
- Preserve cancellation/completion arbitration, ordered partial TXT publication,
  export validation, and independent verification of completed results. Never
  revoke a committed result because of a late cancellation or cleanup failure.
- Keep active task identity separate from selected history/result identity.
  Preserve backend-owned draft state, worker generations, and stale-callback
  protection. Do not recreate the QML engine or restart workers to change theme
  or language.
- Keep external tool invocation isolated and argument-based, not shell-built.
  Preserve process-tree cleanup, bounded protocol parsing, and tool resolution.
- Avoid new frameworks, dependencies, broad refactors, or duplicate abstraction
  layers without a demonstrated need. Do not require a newer Qt version merely
  to implement a visual feature.

## C++ correctness and resource safety

Follow the C++ Core Guidelines where applicable, the existing code style, and
Qt's documented ownership rules. Use the supported compiler/toolchain matrix.

- Prefer RAII, value semantics, standard containers, and explicit ownership.
  Prefer `std::unique_ptr` for exclusive ownership; use `std::shared_ptr` only
  for genuine shared lifetime. Treat raw pointers/references as non-owning unless
  an API contract explicitly says otherwise. Do not double-own parented QObjects.
- Review lifetimes of references, views, iterators, lambdas, callbacks, buffers,
  native handles, and QObjects. Avoid dangling captures and callbacks into
  destroyed objects. Use context-bound connections and guarded references when
  appropriate; respect QObject thread affinity and deletion semantics.
- Check bounds, integer conversions/overflow, initialization, exception safety,
  cleanup on every exit path, and ownership transfers. Use checked conversions
  for external sizes, timestamps, offsets, and counts. Keep resource consumption
  bounded. Do not use manual allocation or unsafe casts without a concrete reason.
- Keep blocking I/O, hashing, decoding, and expensive computation off the GUI
  thread. Use the established worker/cancellation patterns. Avoid detached
  threads, arbitrary sleeps as synchronization, data races, and lock-order hazards.
  Document non-obvious synchronization and ownership contracts.
- Preserve Linux process-group/supervisor and Windows Job Object/handle cleanup
  semantics. Test actual lifetime and cancellation behavior at the appropriate
  integration boundary, not only mocked happy paths.
- Do not silence warnings, weaken validation, disable tests, or add broad
  sanitizer suppressions to obtain a passing build. Use ASan/UBSan and relevant
  static analysis for resource-sensitive changes; use targeted race checks or
  TSan where supported. Report actual coverage and tool limitations.
- Prefer simple, idiomatic implementations over gratuitous templates, coroutines,
  custom allocators, or performance claims unsupported by measurements.

## GUI and design

Material 3 Expressive is the target visual language, adapted for a desktop
productivity application rather than a literal Android port. Read `DESIGN.md`
before visual changes when it exists. If it is absent, use the existing Material
You documentation and relevant skills; do not invent a project-wide redesign.

- Reuse and evolve the shared `Ui*` components and `UiStyle.qml`. Centralize
  semantic colors, typography, geometry, spacing, and motion tokens. Preserve
  dynamic palette generation, light/dark/system modes, and reduced motion.
- Use supported public Qt/QML APIs and declarative bindings. Preserve accessibility
  names, keyboard navigation, focus, selection, and meaningful interaction states.
- Preserve all existing functionality, native dialogs, error and cancellation
  behavior, text selection, and streaming transcript semantics during redesign.
  Do not show simulated progress or expose actions that the backend cannot perform.
- Preserve the current minimum supported client size (720 x 420 logical pixels),
  responsive layout behavior, Russian/English localization, and 100/150/200%
  scaling. Validate changed layouts in both color modes and languages.
- Extend `ComponentGallery.qml` and existing QML tests for new component variants
  and interaction states. Capture and inspect real application screenshots for
  meaningful visual changes; a passing build alone is not visual acceptance.

## Security and user data

Never expose or commit cookies, credentials, private URLs/media, transcripts,
model weights, logs containing secrets, or local configuration. Do not persist
cookie inputs or change the project's credential policy. Treat external input,
process output, manifests, paths, and downloads as untrusted. Preserve path,
size, hash, and protocol validation and existing tool isolation.

Do not test installers against the user's actual installation, HOME, model cache,
or data directories. Use isolated temporary paths and ordinary permissions.
Do not use sudo, modify the host system, or run live account-dependent tests
without explicit authorization. Preserve dependency pins, hashes, licenses,
source mappings, and packaging integrity checks.

## Workflow and verification

1. Establish scope and inspect the worktree, relevant docs, code, tests, and skills.
2. For bugs, reproduce or establish evidence, identify the root cause, and add a
   focused regression at the lowest useful boundary. For substantial changes,
   outline the approach and verification plan before editing.
3. Implement a focused change. Preserve unrelated work and public contracts.
4. Review the diff, run appropriate build/test/static checks, and inspect results.
5. Update affected documentation and translations. Report verification evidence,
   skipped checks, platform limitations, and remaining risks.

Use existing presets and targets; do not create a parallel test infrastructure.
Typical Linux CLI verification:

```sh
cmake --preset linux-cli-debug
cmake --build --preset linux-cli-debug --parallel 2
ctest --preset linux-cli-debug -L unit
ctest --preset linux-cli-debug
```

Typical Linux GUI verification:

```sh
cmake --preset linux-gui-debug
cmake --build --preset linux-gui-debug --parallel 2
cmake --build out/build/linux-gui-debug --target all_qmllint
ctest --preset linux-gui-debug -N
ctest --preset linux-gui-debug -L gui
```

Run the full applicable CTest preset for broad changes. For Windows use the
corresponding native `windows-*-debug` or release presets. Follow the documented
Clang-Tidy, sanitizer, formatting (clang-format 18.1.8), and packaging procedures
when relevant. Keep warnings-as-errors and all existing assertions enabled.
Do not confuse mock ASR, real ASR smoke, packaged-artifact tests, and native
desktop acceptance. An unavailable platform or failed/blocked command is not
a pass. Ordinary deterministic tests do not require personal media or accounts.

For visual work, use the existing `TRANSCRIBE_GUI_VISUAL_DIRECTORY` screenshot
facility in `tests/test_qml.cpp`. Check the compact/expanded navigation and
one-/two-column transitions, focus/hover/pressed/disabled/selected states, long
text and error messages, and reduced motion. For animation-heavy work, profile
where tooling is available and check responsiveness during CPU transcription.

## Documentation, localization, and Git

- Keep Russian `README.md` and English `README.en.md` synchronized for user-facing
  changes. Technical documentation is primarily English. Update relevant guides
  and `CHANGELOG.md` according to `CONTRIBUTING.md`; preserve historical records.
- GUI source strings remain Russian and translatable. Update the English TS
  catalog with the existing `update_translations` target when strings change,
  translate new messages, rebuild, and run `gui_translations`. Preserve
  placeholders and never translate transcript content or literal paths.
- Follow the documented focused work-branch policy. Do not edit `master` directly
  for implementation work; preserve unrelated changes. Do not switch branches or
  overwrite existing work unexpectedly. Use Conventional Commits when authorized
  to commit. Do not push, merge, tag, release, or publish without explicit approval.
- Do not commit generated builds, caches, private data, or downloaded skills.
  Keep `skills-lock.json` versioned. Avoid unrelated formatting changes.

## Completion standard

Do not claim success based on intention, code inspection alone, or a stale test
run. Run fresh relevant checks after the final changes. For implementation tasks,
report the changed behavior, key files, actual commands/results, unverified
scenarios, and residual risks. For review-only tasks, lead with evidence-backed
findings ordered by severity and do not modify code unless asked. If verification
is blocked, state precisely what was and was not established.

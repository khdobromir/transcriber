# Release procedure

[Build](from-source.md) · [Candidate validation](../testing/candidate-validation.md)
· [Manual matrix](../testing/manual.md) · [Source materials](dependency-source-materials.md)

A package build is not permission to merge, tag or publish. Those are separate
maintainer actions. Never move an existing release tag or replace tested public
assets. v0.4.0 was published on 2026-10-11 from
`926366a1c4f7ec2d1cc188f8448591809cc3282c`; its
[final summary/journal](../releases/v0.4.0/validation.md) records actual evidence
and limitations. Earlier results do not validate a future release.

Starting with v0.4.1, GitHub Release titles, release-note headings and annotated
tag messages use only `vX.Y.Z`, for example `v0.4.1`, without the application name.
Tags already follow that format. Versioned package/source filenames retain the
`Transcribe-` prefix. Do not rename historical releases.

Prereleases use `vX.Y.Z-beta.N` (or `alpha.N` / `rc.N`). The numeric project
version and `TRANSCRIBE_VERSION_SUFFIX` are defined together in CMakeLists.txt;
CLI, GUI, package manifests and filenames use the combined version. Mark the
GitHub release as prerelease, never latest. Stable publication requires removing
the suffix, rebuilding final packages and completing the recorded open acceptance.

## Prepare and freeze

1. Finish code, dependency/packaging changes and `project(... VERSION ...)`, the
   single version source. Update README, CONTRIBUTING, CHANGELOG and
   `docs/releases/vX.Y.Z/{notes,validation}.md` before freeze.
2. Build GCC/Clang/MSVC with warnings-as-errors; run relevant CTest, QML lint,
   static analysis, ASan/UBSan/LSan, application-only build, install and help/version.
   Check data/settings/model/result preservation and legacy history upgrade.
3. Create small Conventional Commits and a clean candidate branch/PR. Record
   source SHA, tree/fingerprint and dirty flag. An RC name is not a readiness claim.

## Automated package evidence

PRs into `master` automatically run **CI** and **Linux portable GUI** with real
smoke enabled, plus **Real Whisper smoke**, against the proposed merge tree.
A green PR does not validate binaries built from the final `master` commit.
After the authorized merge, record the final `master` SHA and manually dispatch
all three workflows on `master` (set `real_smoke=true` for CI and Linux portable).
`--ref master` resolves the branch at dispatch time: for each run, verify its
`headSha` is that exact SHA before using its logs, manifests and artifacts as
release evidence. If `master` advances before dispatch, recheck and run against
the new final SHA. Do not rely on a skipped real step or a PR artifact as a
final package pass. Manual dispatch on other candidate refs is also available.
The CI matrix is [defined here](../../.github/workflows/ci.yml); do not freeze a
job-count claim that can drift. Record source SHA and concrete run links.

```sh
gh workflow run ci.yml --ref master -f real_smoke=true
gh workflow run linux-portable.yml --ref master -f real_smoke=true
gh workflow run real-smoke.yml --ref master
# Inspect each new run ID's headSha, jobs and real steps (gh run view RUN_ID).
gh run list --workflow ci.yml --branch master --event workflow_dispatch --json databaseId,headSha,status,conclusion
gh run list --workflow linux-portable.yml --branch master --event workflow_dispatch --json databaseId,headSha,status,conclusion
gh run list --workflow real-smoke.yml --branch master --event workflow_dispatch --json databaseId,headSha,status,conclusion
```

```sh
bash scripts/package-linux.sh --container --release --real-smoke --result-file /output/candidate.json
python3 tests/check_linux_candidate.py dist/candidate.json
```

```powershell
./scripts/package-windows.ps1 -QtRoot C:/Qt/6.8.3/msvc2022_64 -Release -RealSmoke -TestInstaller
```

Release mode forbids dirty source and skipped tests. Source identity is captured
before configure and rechecked after final smoke. Windows validates the extracted ZIP and installed payload from the same staged tree before
retaining candidates in the output directory. `-TestInstaller` needs a disposable Windows user/VM. Linux builds once and
checks that same AppImage SHA-256 in builder and offline clean Ubuntu/Debian,
without Qt/Python/FFmpeg/yt-dlp installed. The reports must identify the expected
container tags and distinct Docker image IDs; the smoke runs use the inspected
IDs. Each records the manifest hash extracted from the tested AppImage. Real
mode verifies the same public audio and model hashes in both containers for local ASR. No post-acceptance repacking or opportunistic glob selection.

The builders restore still-pinned inputs from the earlier build-input archives
listed in `packaging/retained-inputs.json`. This preserves exact bytes when an
upstream autobuild or continuous URL disappears. The whole transport archive
and every restored member are verified by SHA-256; members with different current
pins are ignored. Normal downloads cover inputs absent from the retained set.

Retain application/source/dependency/input/model/package hashes, toolchain,
manifest, test logs and verified build-input bytes. Moving continuous URLs are
not immutable sources. After a payload/source change, use a new candidate identity and refresh affected
evidence rather than assigning old test results to changed bytes.

## Manual scope and privacy

Desktop checks cover the exact setup/ZIP/AppImage hashes on clean Windows 11 and native Linux:
Unicode unpack, first model import/download, local ASR, cancel/close/retry/history,
TXT/SRT/VTT, keyboard, dialogs, clipboard and display scales. Record small,
medium+VAD and turbo/chunks as actually exercised. Service URL/cache/network
checks are separate from local recognition. See the [manual checklist](../testing/manual.md).

The v0.4.0 maintainer decisions waived Ubuntu desktop, cookies and 10–15 minute
recording requirements while keeping clean-container checks and native acceptance.
The user confirmed VK/cache and a five-minute Windows 11 24H2 recording. Preserve
these dated decisions; do not claim waived cases passed or silently extend their
scope to later releases. Record each release's actual testing scope explicitly.

Every result names OS/build and source/package/input/model hashes. Private media,
URLs/cookies/transcripts remain local; CI uses pinned public fixtures. Server
2022 with SDK is not a clean Windows 11 desktop; offscreen is not native portal
testing; short ASR smoke is not WER. The maintainer's 2026-10-11 policy allowed explicitly recorded manual exceptions
for previous releases. For the new installer, require clean, standard-user
Windows 11 lifecycle acceptance on the exact setup. Do not treat skipped tests
or blockers in the [distribution audit](distribution-audit.md) as passes.

## Binary source and notice materials

Map actual payload inventory to verified sources, recipes, patches, build settings
and license/notice texts. Preserve shared-library replacement/relinking materials.
The application source archive and build-input archives form a versioned set;
neither alone replaces the whole distribution source offer. Do not infer legal
completeness from a helper succeeding or from upstream package naming.

| Material / check | Owned implementation |
|---|---|
| Binary/source pins, platform/Qt mapping | [source-inputs.json](../../packaging/source-inputs.json), [selector](../../scripts/package_inputs.py) |
| Qt original sources/notices/settings and ICU SDK identity | [Qt notices](../../scripts/package_notices.py), [SDK sources](../../scripts/package_sdk_sources.py), [SDK settings](../../scripts/package_sdk_settings.py) |
| Standalone yt-dlp embedded notices without execution | [collector](../../scripts/package_standalone_notices.py) |
| Copied Linux libraries/fonts/CA payload and authenticated exact APT sources | [library provenance](../../scripts/package_linux_notices.py), [source provenance](../../scripts/package_linux_sources.py) |
| Runtime/libfuse/squashfuse/musl and exact Alpine recipes | [AppImage runtime sources](../../scripts/package_runtime_sources.py) |
| FFmpeg binary enable flags, parent/recipe/source identity and notices | [FFmpeg dependency collector](../../scripts/package_ffmpeg_sources.py) |
| Git/Gitiles/SVN original source retention | [Git](../../scripts/package_git_sources.py), [canonical TAR](../../scripts/package_canonical_sources.py), [SVN](../../scripts/package_svn_sources.py) |
| Cargo registry crates and native yt-dlp dependencies | [registry collector](../../scripts/package_cargo_sources.py), [materials guide](dependency-source-materials.md) |

Exact source versions/checksums are required: no nearest-version fallback. Cache
hash mismatch, unsafe paths/redirects, missing notices or unmatched SDK/binary
pins fail packaging. Preserve source data without executing it during collection.
Canonical Gitiles TARs intentionally pin normalized retained bytes; other archives
pin original bytes. Git/SVN helpers retain explicit revisions/properties and do
not run checkouts/hooks. Bounded transient-network retries never relax hashes.

[Platform notices](../../THIRD_PARTY.md) and
[v0.4.0 coverage](../releases/v0.4.0/binary-source-coverage.md) explain concrete
materials and residual upstream reproducibility limits. In particular rav1e's
recipe-time `cargo update cc` does not prove the final dependency resolution.
Retained-input `corresponding_sources_complete=false` is not automatically a
verdict about the full application-plus-input deliverable. Validate that actual
combined set, preserving explicit limitations and original legal texts.
The [pre-modernization inventory](../archive/releasing-before-modernization.md)
retains the detailed historical component/recipe investigation.

## Authorized staging and publication (two repositories)

The main `khdobromir/transcriber` release gets exactly three uploaded assets:
`Transcribe-<version>-windows-x64-setup.exe`, `Transcribe-<version>-windows-x64.zip`,
`Transcribe-<version>-linux-x86_64.AppImage`. GitHub-generated source archives do not count.

The matching `khdobromir/transcriber-build-inputs` release gets the explicit
application source archive, both platform build-input archives, AppImage and ZIP
manifests, ZIP and setup validation, CI/run/source-offer records, and `distribution.json`
(the cross-repository inventory). The [checker](../../scripts/release_assets.py)
defines exact names for both sets. No standalone checksum assets. Preserve the
legacy single-repository inventory and dated notes on already published releases;
`release_assets.py inventory` and `verify-github` without `--set` still check it.
For the split sets the checker needs the selected commit in the local application
repository. It streams both retained archives without extraction, checks their
actual members against the index and committed pins, and matches their manifests,
SDK settings and Linux distro-source provenance to the selected builds. Rebuild
older split candidates lacking this evidence; legacy release verification is unchanged.
This structural check does not replace the source-offer and licensing review.

The verified v0.5.0 retained archives were 1,418,844,489 bytes (Linux) and
995,804,891 bytes (Windows). Both are below GitHub's per-asset 2 GiB limit.
Staging refuses an asset at or above the limit; if actual future candidates exceed
it, require a separately reviewed verified split/reassembly procedure before
publication. No LFS or large files in Git history.

### Stage the exact final-SHA artifacts

From the clean application checkout at the selected final master SHA, after the
three manual workflows above have succeeded, download artifacts into isolated
directories. Set `version` from CMake and use explicit candidate/run paths. Keep
evidence and GitHub JSON outside the asset directories.

```sh
version=$(PYTHONPATH=scripts python3 -c 'from pathlib import Path; from package_source import application_version; print(application_version(Path.cwd()))')
source=$(git rev-parse HEAD)
work=/absolute/path/to/isolated-workspace
mkdir -p "$work/evidence"
gh run download "$LINUX_RUN" -n Transcribe-linux-x86_64 -D "$work/linux"
gh run download "$WINDOWS_RUN" -n Transcribe-windows-x64 -D "$work/windows"
fields=workflowName,event,headSha,status,conclusion,url
gh run view "$LINUX_RUN" --json "$fields" > "$work/evidence/linux-ci-artifact.json"
gh run view "$WINDOWS_RUN" --json "$fields" > "$work/evidence/windows-ci-artifact.json"
gh run view "$REAL_WHISPER_RUN" --json "$fields" > "$work/real-whisper-run.json"
# Inspect each run's jobs and the real-smoke and installer steps. Set these to
# the actual extracted paths (upload-artifact can preserve a dist/ prefix):
linux_candidate="$work/linux/dist/candidate.json"
windows_zip="$work/windows/Transcribe-<actual candidate filename>.zip"
# Obtain the exact source archive digest for the source-offer review:
git archive --format=tar.gz --prefix="Transcribe-$version/" "$source" > "$work/review-source.tar.gz"
sha256sum "$work/review-source.tar.gz" "$windows_zip.build-inputs.tar.gz"
```

Prepare these JSON records (actual data only, no private paths, URLs, models,
credentials or transcripts):

- `evidence/release-validation.json`: `application_version`, `source`,
  `real_whisper_run` (object from the command above), and `manual` (object
  recording actual desktop acceptance, OS/build and asset hashes, including
  `windows_11_setup` with `sha256`, `os_build` and `outcome: "passed"` only for the exact
  accepted setup). Record all other unverified scenarios. Staging copies in
  the exact-container `linux_clean` evidence from the Linux artifact.
- `evidence/source-offer-verification.json`: `application_version`, `source`,
  `source_archive_sha256`, `build_inputs_sha256` (object with `linux`, `windows`),
  `materials_reviewed: true`, `blocking_issues: []` and a nonempty `review`
  citing the actual notices, source provenance and replacement/relink evidence.
  Do not set these success fields while material obligations are unresolved.

```sh
delivery="$work/delivery"
python3 scripts/release_assets.py stage "$delivery" --version "$version" --source "$source"   --linux-candidate "$linux_candidate" --windows-zip "$windows_zip" --evidence "$work/evidence"
python3 scripts/release_assets.py inventory "$delivery/build-inputs" --set build-inputs   --version "$version" --source "$source"
python3 scripts/release_assets.py inventory "$delivery/application" --set application   --materials "$delivery/build-inputs" --version "$version" --source "$source"
```

### Owner actions, only after separate authorization

1. Merge through the normal workflow; test exact final `master` before tagging.
   Create an annotated `vX.Y.Z` only if absent. Verify local and remote peeled
   application tags both point to the checked application commit. Create the
   separate materials tag on the reviewed documentation tree in that repository.
   Never reuse or move a tag. Both release titles use `vX.Y.Z`; prerelease
   suffixes require `--prerelease` on both (and no stable/latest promotion).
2. In **both** release notes include the literal line ``Application commit: `<full SHA>` ``
   with the application's full SHA. Link directly from the application notes
   to `https://github.com/khdobromir/transcriber-build-inputs/releases/tag/v<version>`
   under **Corresponding source and build materials**. Put the reciprocal
   application release/commit link and any component rebuild notes in the
   materials release. `SOURCE-MATERIALS.txt` in the packages carries the same
   version-specific offer. Preserve a public offer for as long as binaries are
   available and longer where the applicable terms require it.
3. Create and check the materials draft first (substitute `MATERIALS_ID` from
   the draft release's REST record; list `/releases` as owner). Only then
   publish materials. The gate below fetches public release metadata without
   GitHub CLI credentials and checks filenames, upload state, size, digest,
   tag and application commit. Also independently download and verify public
   materials with the same inventory before publishing the binaries.

   ```sh
   materials_repo=khdobromir/transcriber-build-inputs
   main_repo=khdobromir/transcriber
   gh release create "v$version" -R "$materials_repo" --verify-tag --draft      --title "v$version" --notes-file "$work/materials-notes.md" "$delivery/build-inputs/"*
   gh api "repos/$materials_repo/releases/$MATERIALS_ID" > "$work/materials-github.json" &&
   python3 scripts/release_assets.py verify-github "$delivery/build-inputs" --set build-inputs      --version "$version" --source "$source" --github-json "$work/materials-github.json" &&
   gh release edit "v$version" -R "$materials_repo" --draft=false &&
   python3 scripts/release_assets.py verify-public-sources "$delivery" --version "$version" --source "$source" &&
   mkdir "$work/public-materials" &&
   find "$delivery/build-inputs" -maxdepth 1 -type f -printf '%f\n' | while IFS= read -r name; do
     curl --fail --location --output "$work/public-materials/$name" \
       "https://github.com/$materials_repo/releases/download/v$version/$name" || exit 1
   done &&
   python3 scripts/release_assets.py verify-github "$work/public-materials" --set build-inputs      --version "$version" --source "$source" --github-json "$work/materials-github.json"
   ```

4. Only after that succeeds, stage the binary release as a draft. Verify uploaded
   bytes against the already tested local set and recheck public source access
   immediately before the final manual publish. Use the actual `APPLICATION_ID`.

   ```sh
   gh release create "v$version" -R "$main_repo" --verify-tag --draft      --title "v$version" --notes-file "$work/application-notes.md" "$delivery/application/"*
   test "$(gh api "repos/$main_repo/commits/v$version" --jq .sha)" = "$source" &&
   gh api "repos/$main_repo/releases/$APPLICATION_ID" > "$work/application-github.json" &&
   python3 scripts/release_assets.py verify-github "$delivery/application" --set application      --materials "$delivery/build-inputs" --version "$version" --source "$source"      --github-json "$work/application-github.json" &&
   python3 scripts/release_assets.py verify-public-sources "$delivery" --version "$version" --source "$source" &&
   gh release edit "v$version" -R "$main_repo" --draft=false
   ```

5. Download public binaries into a new directory and run the same exact-set
   verifier against freshly fetched public release metadata. Smoke the actual
   downloads and compare GitHub-generated application source archives with the
   tagged tree separately. Record final-SHA runs, tags, URLs and hashes. Do not
   modify historical releases. If verification fails, stop and investigate; do
   not overwrite tested public assets or fall back to old checksum files.

There is no automatic tag, asset upload or publication workflow. See
[GitHub release asset digests](https://docs.github.com/en/rest/releases/assets#get-a-release-asset)
and the [distribution audit](distribution-audit.md) for obligations and blockers.

# Binary distribution audit (v0.6.0 preparation)

[Release gate](releasing.md) · [Retained sources and rebuild inputs](dependency-source-materials.md)
· [Package notices](../../THIRD_PARTY.md)

This is an engineering audit, not a legal determination or a release pass.
The baseline was the actual public **v0.5.0** ZIP and AppImage, verified against
GitHub's asset sizes/SHA-256 and inspected after extraction. The setup payload
is generated from the same staged tree as the ZIP. CI compares the actual
installed files with the ZIP manifest. Its additional Inno engine and language
resources have a separate pin and notice. No v0.6.0-tagged candidate has been
created. Repeat the checks against all three exact release candidates and
record the commit, digests and conclusions in the source-offer record. A pin
or matching version string is not proof of complete Corresponding Source.

## Findings and requirements

| Scope | Evidence and action |
| --- | --- |
| Transcribe, json and Material Color Utilities | The complete application `git archive` and original MIT and Apache-2.0 texts cover the app and these compiled libraries. Preserve the vendored origins, portability patches, copyrights and any upstream notices. No end-user license is added by setup. |
| whisper.cpp / ggml | The MIT license comes from pinned `927cfce34f31707e17f2bff35c349632fb9e2c3a`; keep ggml sources, CPU-variant settings, loader/Unicode patch and commands in the application and input archives. All formats execute a separate local engine. Models and VAD weights are neither installed nor present in the archives. |
| Qt | Shared Qt 6.8.3 QtBase, QtDeclarative/QML and deployed modules/plugins are under the applicable Qt LGPLv3 and third-party terms. Compare the platform manifest and deployed plugin/module list to the exact Qt module archives and their `LICENSES`/`qt_attribution.json`, retained SDK settings, and actual ICU/dependency payload. Keep both LGPLv3 and GPLv3 texts. Verify compatible modified libraries/plugins can be substituted and actually load. Qt's [LGPL obligations](https://www.qt.io/licensing/open-source-lgpl-obligations) include notices, source access, and not restricting modification/debugging via reverse engineering. |
| Qt `opengl32sw.dll` | Windows ZIP contained SHA-256 `b04de4541863bc7d8879040a78889c4849c1b1da2784c4630f734c146c2998ce`, matching the DLL in the [Qt signed llvmpipe archive](https://download.qt.io/development_releases/prebuilt/llvmpipe/windows/). Binary strings identify Mesa 11.2.2 and LLVM 3.6.2. Packaging now checks this DLL hash and retains the exact Qt binary archive, Mesa and LLVM original archives and notices. Mesa is generally MIT, LLVM 3.6.2 uses University of Illinois/NCSA with included third-party terms; the original files govern. Confirm the exact Qt prebuild flags/patches and other statically linked parts against those sources, rather than assuming a source rebuild reproduces the signed DLL. |
| FFmpeg / ffprobe | The BtbN October 1, 2026 builds report FFmpeg 8.1.3-based configuration and `--enable-chromaprint`. The actual Linux `ffmpeg` and Windows `avformat-62.dll` contain `fftw_*` code/symbols; the recipe uses `-DFFT_LIB=fftw3` and static libchromaprint. FFTW 3.3.11's retained `COPYING`, `COPYRIGHT`, and manual state GPLv2 or later for ordinary free redistribution. The upstream `lgpl` label is not a license grant for the combined binary. Keep the original FFmpeg config, archive notices, build script/cross files, licensing texts and all exact dependency source. Review static FFTW and the compatibility of the *entire* enabled graph (e.g. librsvg, native codec/crypto dependencies) before selecting and conveying applicable terms. |
| yt-dlp | The pinned 2026.08.19 standalone's [upstream licensing section](https://github.com/yt-dlp/yt-dlp/tree/2026.08.19#licensing) distinguishes Unlicense source from the standalone with GPLv3+ dependencies. Preserve its embedded notices and sources for Python/packaging, curl impersonation, Windows and Linux wheels, and Linux Readline. Retained libidn2/libunistring and the curl/CFFI recipes must support rebuilding/relinking the actual native wrapper; a source URL or ZIP extraction of `.dist-info` is not that proof. |
| AppImage runtime, Linux distro libraries | Retain exact runtime (type2 8f39b89e…), libfuse, squashfuse, musl sources, Alpine APKBUILDs/patches and applicable MIT/LGPL notices; the runtime is not just the tool that builds the image. Match the deployed shared objects and package data to Ubuntu source packages using `linux-library-provenance.json` and `linux-source-provenance.json`. Preserve original Debian copyright notices for X11/XCB/graphics/desktop and other bundled libraries, DejaVu and CA data. Host glibc is not the package's LGPL replacement mechanism for bundled libraries. |
| Microsoft runtime / Direct3D | ZIP had app-local `concrt140`, `msvcp140*` and `vcruntime140*`, plus a `D3Dcompiler_47.dll` not separately mapped to a redist path. Packaging now takes CRT DLLs from VS's `VC/Redist/.../x64/Microsoft.VC*.CRT` and D3D from Windows SDK `Redist/D3D/x64`, records versions and hashes, and refuses surprise D3D DLLs. Qt 6.8.3 can also copy `vc_redist.x64.exe`; the packager discards it (and legacy `vcredist_x64.exe`) because the CRT is already app-local, and payload smoke rejects either installer. Verify every filename against the build's [Visual Studio REDIST list](https://learn.microsoft.com/en-us/visualstudio/releases/2022/redistribution), Windows SDK license/distributable list and the publisher's rights under those terms. Use unmodified binaries only. Do not copy SDK/source/license-restricted inputs to the public repository. |
| Fonts and artwork | Current app embeds Roboto Flex (SIL OFL 1.1) and the modified Material Symbols Rounded subset (Apache 2.0). Retain notices, the source revisions and subset tooling in [third_party](../../third_party/README.md), and check reserved font names when modifying a font. Linux also ships the distro's DejaVu font and its notice. Setup shares the maintainer-supplied [application icon](../../packaging/ICONS.md); no stock asset added other than Inno wizard resources. |
| Installer engine | Official Inno Setup 6.7.3 compiler, English/Russian message files, engine and uninstaller from the [pinned distribution](../../packaging/windows/inno-setup.json). The [pinned Inno license](../../packaging/windows/licenses/Inno-Setup.txt) permits use and redistribution subject to retaining copyright/site notices and not misrepresenting origin or modified sources. The setup retains engine notices and carries the license in the installed payload; the materials carry the license/source/compiler input. The [vendor](https://jrsoftware.org/inno-setup/purchase) requests a commercial license purchase from commercial users. Confirm the intended publisher's use with the vendor if applicable. No SDK, code signing certificate or extra runtime is bundled by this step. |

## Replacement and source access

On Windows extract the whole ZIP, or install into an isolated user profile and
use the active slot recorded in Installed Apps. Copy the full slot to a writable
test directory before swapping compatible Qt DLLs/plugins next to `bin` or
FFmpeg DLLs next to `bin/tools/ffmpeg.exe` and `ffprobe.exe`. On Linux run
`./Transcribe-<version>-linux-x86_64.AppImage --appimage-extract` in a fresh
directory and use `squashfs-root/AppRun` with the compatible libraries in
`squashfs-root/usr/lib`. Test startup plus real recognition/exports in each
modified tree. For a statically linked component, provide the exact source,
patches, complete recipes and sufficiently complete build or relink inputs to
produce/install a compatible modified combined work; simply swapping a DLL
does not prove this for the contents of that DLL. See
[LGPLv3 §4](https://www.gnu.org/licenses/lgpl-3.0.html) and
[GPLv3 §1 and §6](https://www.gnu.org/licenses/gpl-3.0.html).

The split repositories can provide equivalent direct network access (e.g.
GPLv3 §6(d)) if the same version's **complete** materials are accessible to
all binary recipients at no additional charge. Keep prominent, version-specific
links in release notes and packaged notices, make sources independently
accessible before binary publication, retain all license/copyright notices
inside the binary packages, and maintain availability for the applicable term.
Public GitHub metadata, SHA-256 and successful downloads establish accessibility
and byte identity, not legal completeness. An expired upstream link or a generic
link to the app's MIT checkout is not an adequate replacement.

## Open publication blockers

- **FFmpeg combined terms:** establish authority to convey the exact FFTW-linked
  variants and the full enabled graph under compatible terms; preserve the
  complete controls/patches/configuration. Check the actual final rav1e build-tool
  resolution (`cargo update cc`) and any pinned upstream build inputs not proven
  by the baseline archive. If incompatible, get a reviewed, newly pinned build
  and rerun acceptance; do not silently relabel or remove functionality.
- **Complete corresponding/relink materials:** review the retained graphs and
  recipes against the exact Qt SDK/llvmpipe, FFmpeg and yt-dlp payloads. Validate
  a compatible replacement or rebuild/relink, especially the standalone's native
  static libidn2 chain, and record any missing upstream modifications/build steps.
- **Proprietary redists and actual candidate:** confirm the exact MSVC/Windows SDK
  terms and files from the native builder, not just historical file names.
  Review Inno terms for the intended distribution; verify all three final
  package notices, payloads and public source URLs. Do not mark the offer
  reviewed or clear `blocking_issues` until material questions are resolved.
- **Exact final acceptance:** native CI and clean, standard-user Windows 11
  installer acceptance, exact AppImage/ZIP real smoke, and source-first public
  verification still have to be performed on the release commit/bytes.

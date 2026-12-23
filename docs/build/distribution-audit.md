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

## FFmpeg decision (release-blocking)

Independent recheck on 2026-12-24 used the GitHub SHA-256-verified v0.5.0
AppImage and ZIP. Linux `ffmpeg -version`/`ffprobe -version` and the Windows
`avformat-62.dll` configuration show `--enable-version3 --enable-chromaprint`.
Both platform payloads contain `fftw_dft_*` strings; Linux `readelf -d` and Windows
`objdump -p` show no FFTW or Chromaprint shared-library dependency. This agrees
with the pinned [FFTW recipe](https://github.com/BtbN/FFmpeg-Builds/blob/e88e49f624457c455700b058f0a84ca87d499cc2/scripts.d/25-fftw3.sh)
(`--disable-shared --enable-static`) and
[Chromaprint recipe](https://github.com/BtbN/FFmpeg-Builds/blob/e88e49f624457c455700b058f0a84ca87d499cc2/scripts.d/50-chromaprint.sh)
(`BUILD_SHARED_LIBS=OFF`, `FFT_LIB=fftw3`, `Libs.private: -lfftw3`). The
[FFTW FAQ](https://www.fftw.org/faq/section1.html) distinguishes its GPL and
separately licensed use. [FFmpeg's legal notes](https://ffmpeg.org/legal.html)
explain that external libraries affect what terms apply to the build. Retaining
GPL notices does not by itself establish authority to convey these binaries.
The issue also affects prior distributions with these dependency pins; this
audit does not change any historical artifact or make a legal determination.

Transcribe invokes `ffprobe` for media metadata and `ffmpeg` for first audio
track decode, mono 16 kHz PCM WAV conversion, silence detection and chunking.
It does not request fingerprints, video encoding, rendering, hardware
acceleration or network streaming from FFmpeg. yt-dlp selects `bestaudio/best`;
replacement acceptance must also check its postprocessing/fixups for supported
sources. No change to Transcribe's MIT license is proposed.

| Option | Assessment |
| --- | --- |
| A. Keep the current binaries | Best codec/format continuity, already available and pinned on both platforms, no build-time increase. The large dependency graph remains: combined terms, exact corresponding source, relink/build controls (including librsvg and the final rav1e Cargo resolution) and redistribution authority are not established. A commercial FFTW license alone would not resolve the rest. Do not select this option without that evidence. |
| B. Pin a producer's FFTW-free pair | Lower ongoing CI cost than building, if the same supported revision is available for both platforms. A name such as `lgpl`, `essentials` or `static` proves neither graph nor codec coverage. FFmpeg publishes source; third-party downloads need exact binary hashes, source/configuration, toolchain provenance, compatible terms and actual feature tests. No verified pair meeting these conditions was identified in this audit. |
| C. Build from the pinned FFmpeg source without automatic external dependencies | Recommended for a reviewed follow-up. Broad native demuxer/decoder support can stay enabled while omitting unneeded libraries, and the same source/configuration can be retained using current package CI and source archives. More build time and toolchain/security maintenance; Windows Unicode and native builds, the Linux glibc baseline, exact-source rebuilding and actual supported-codec/yt-dlp compatibility need verification. External-library-only inputs (such as libopenmpt/libgme sources or libbluray media) and compressed container variants are not assumed equivalent; decide whether to cover them or retain explicitly reviewed dependencies before replacing the pin. |

For C, a Linux-only diagnostic build used the pinned `330caae0c1ac` source
(SHA-256 from `source-inputs.json`), GNU 16.2.1, and:

```sh
./configure --disable-autodetect --disable-debug --disable-doc --disable-ffplay \
  --disable-x86asm --disable-encoders --enable-encoder=pcm_s16le \
  --disable-muxers --enable-muxer=wav,null
make -j4 ffmpeg ffprobe
```

This retained the native demuxers/decoders. The local executables were about
25 MiB each (public Linux executables about 136 MiB each, before AppImage
compression); `-L` reported LGPL 2.1-or-later, `readelf` listed only libc/libm,
and no FFTW symbols or Chromaprint configure flag were found. The prototype
and historical Linux and Windows tools (the latter under Wine) probed duration
and converted synthetic Unicode-named WAV, MP3, FLAC, AAC/M4A, Vorbis/Ogg,
Opus/WebM, MPEG-4/AAC MP4 and AC-3/Matroska to 16 kHz mono WAV. The local
prototype also passed `test_split` (1/2/17/256 chunks, Unicode, bounded samples,
interruptions). This is not a native Windows build, a compatibility decision
for optional formats, or proof of a reproducible final release configuration.
Before pinning a replacement, run the exact package/offline and native Windows
checks, retain the matched sources, configuration/patches and toolchain
settings, confirm the applicable terms/notice material, and refresh the
artifact/retention mapping. Do not publish the current dependency build.

## Other evidence and limits

- The public Qt 6.8.3 manifests identify the actual Core/Gui, QML/Quick and
  SVG modules, Windows `qwindows`, and Linux XCB/Wayland/QtDBus components.
  The Windows llvmpipe DLL hash matched the recorded signed prebuild; this is
  attribution, not proof of the flags/patches needed to rebuild it. SDK
  settings and module-license notices are retained; a compatible modified
  Qt replacement was not tested on the final ZIP/setup/AppImage.
- Both yt-dlp executables carried original embedded notices, including Python.
  Original component texts and retained native input mappings do not prove
  the rebuilding/relinking of the final bundled wrappers. Keep the platform
  distinctions in the [materials guide](dependency-source-materials.md).
- Microsoft's Visual Studio 2022 list permits unmodified files from `VC\Redist`
  subject to the applicable license and excludes `debug_nonredist`. It does
  not prove rights to the Windows SDK D3D file. Review the installed SDK's
  own agreement/list and the exact native builder files; a manifest path or
  historical filename is not a substitute. Extra Qt-deployed CRT installers
  are now excluded for the app-local route.
- The packaged Inno notice matches the license at the pinned source commit
  (ignoring line endings). This verifies notice text, not the intended
  publisher's status or satisfaction of separate vendor terms.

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

- **FFmpeg combined terms:** resolve the [FFmpeg decision](#ffmpeg-decision-release-blocking)
  for both platforms and verify the actual replacement or establish authority
  and complete materials for the current graph. The current pins are not cleared.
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

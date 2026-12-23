Transcribe for Windows 11 x64

1. For the ZIP, extract the entire tree and run bin\transcribe-gui.exe.
   For setup.exe, run Setup and start Transcribe from the Start Menu. It
   installs for the current user without needing administrator permissions.
2. Keep the application files together. Do not install over a portable copy.
3. Open the Models tab and download medium (or small/turbo) and VAD.
   Models are stored separately in %LOCALAPPDATA%\Transcribe\models.
4. Choose a local audio/video file or paste a URL and start transcription.

Results are saved under %USERPROFILE%\Transcriptions by default.
Each task has its own folder containing TXT/SRT/VTT, logs, source.txt and
result.json. Cancel keeps partial text and working audio. Closing an active
window asks for confirmation and waits for cancellation.

CLI example (PowerShell):
  .\bin\transcribe.exe --out C:\Transcriptions "C:\Media\Lecture.mp4"
Keep the entire extracted directory tree, including bin\tools, Qt DLLs,
plugins and QML files. Do not move just the EXE. Models and user results are not bundled. Uninstall via Installed Apps;
user data is kept.

Corresponding sources: SOURCE-MATERIALS.txt. License notices: THIRD-PARTY.md.
package-manifest.json records source revision, build status and file hashes.

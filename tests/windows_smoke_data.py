"""Synthetic application data and live path probes for Windows package smoke."""
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import subprocess
import time
import wave


def seed_data(data, settings, results, history):
    # The caller owns these roots. Create each file exclusively even in a new
    # profile, so a stale run or unexpected redirection cannot replace data.
    data.mkdir()
    results.mkdir()
    example = results / "Demo"
    sentinels = {
        data / "default-model": b"small\n",
        data / "models/ggml-small-q5_1.bin": b"not model weights: installer smoke fixture\n",
        settings: ("[General]\nmodel=small\n[ui]\nlanguage=en\n[history]\ndirectories="
                   + history.as_posix() + "\n").encode("utf-8"),
        example / "result.json": b'{"version":1,"status":"completed","code":0,"title":"Demo","model":"small"}\n',
        example / "transcripts/transcript.txt": b"Synthetic transcript.\n",
        example / "transcripts/transcript.srt": b"1\n00:00:00,000 --> 00:00:01,000\nSynthetic transcript.\n",
        example / "transcripts/transcript.vtt": b"WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nSynthetic transcript.\n",
        history / "result.json": b'{"version":1,"status":"interrupted","title":"Saved history","model":"small"}\n',
    }
    for path, body in sentinels.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("xb") as stream:
            stream.write(body)
    return sentinels


def verify_data(sentinels):
    for path, expected in sentinels.items():
        if path.read_bytes() != expected:
            raise RuntimeError(f"Application data changed: {path}")


def probe_cli(bin_dir, workspace, environment, data, results):
    audio = workspace / "Пути 😀.wav"
    with audio.open("xb") as stream, wave.open(stream, "wb") as out:
        out.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
        out.writeframes(b"\0\0" * 16000)
    # Invalid model data deliberately fails recognition. The result event and
    # source metadata are emitted only after the actual model/output resolution.
    # Machine protocol cancels when its controller closes stdin; keep it open
    # until the child exits, as the real GUI does.
    read, write = os.pipe()
    try:
        run = subprocess.run([bin_dir / "transcribe.exe", "--machine", "--no-vad", "--threads", "1", audio],
                             env=environment, cwd=workspace, stdin=read, capture_output=True, timeout=60)
    finally:
        os.close(read)
        os.close(write)
    events = [json.loads(line) for line in run.stdout.decode("utf-8").splitlines()]
    if run.returncode == 0 or not events or events[-1]["type"] != "failed" or not events[-1]["result"]:
        raise RuntimeError("CLI did not resolve the isolated model/output paths before failing recognition")
    result = Path(events[-1]["result"])
    model = data / "models/ggml-small-q5_1.bin"
    if (result.parent.resolve() != results.resolve() or
            str(model).replace("\\", "/") not in (result / "source.txt").read_text(encoding="utf-8").replace("\\", "/")):
        raise RuntimeError("CLI used a different default-model or result path")


def visible_window(pid):
    user = ctypes.windll.user32
    visit_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    user.EnumWindows.argtypes = [visit_type, wintypes.LPARAM]
    user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user.IsWindowVisible.argtypes = [wintypes.HWND]
    found = False

    @visit_type
    def visit(window, unused):
        nonlocal found
        owner = wintypes.DWORD()
        user.GetWindowThreadProcessId(window, ctypes.byref(owner))
        found = owner.value == pid and bool(user.IsWindowVisible(window))
        return not found

    user.EnumWindows(visit, 0)
    return found


def probe_gui(bin_dir, workspace, environment, settings, history):
    environment = dict(environment, QT_QPA_PLATFORM="windows", QT_QUICK_BACKEND="software", QT_FORCE_STDERR_LOGGING="1")
    child = subprocess.Popen([bin_dir / "transcribe-gui.exe"], env=environment, cwd=workspace,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        # Backend writes history/timestamps after scanning its saved directories.
        # The result outside the default output proves that it read this INI.
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if child.poll() is not None:
                raise RuntimeError(f"Deployed GUI exited early: {child.returncode}, {child.stderr.read()!r}")
            try:
                snapshot = settings.read_bytes()
            except (FileNotFoundError, PermissionError):
                # QSettings can replace the INI while this process reads it.
                snapshot = b""
            if (b"timestamps=" in snapshot and any(line.startswith(b"directories=") and b"/Demo" in line
                    and history.name.encode("ascii") in line for line in snapshot.splitlines())
                    and visible_window(child.pid)):
                break
            time.sleep(0.1)
        else:
            raise RuntimeError("Deployed GUI did not update history in its expected settings file")
    finally:
        if child.poll() is None:
            child.terminate()
        _, diagnostics = child.communicate(timeout=10)
    for marker in (b"failed to load", b"is not installed", b"TypeError", b"ReferenceError", b"Binding loop"):
        if marker in diagnostics:
            raise RuntimeError(f"Deployed QML error: {diagnostics!r}")

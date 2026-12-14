"""Focused ASM proof of the curved Material-style UI module (GlUIFlutter.pbi):
runs tools/flutter_ui_check.pb in an invisible window (no real pointer), checking
shader init/shutdown, themes, FBO pixels (rounded corners, 4-corner radii, shadows,
circles, rings, arcs, clipped ripples, vector icons), widget interaction, overlays,
pad navigation, and frame-rate-independent animations.
Built in the repository's ignored build folder, never the system temp folder."""
from pathlib import Path
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def main():
    compiler = os.environ.get("PMF_PBC_ASM")
    if not compiler and os.name == "nt":
        compiler = str(Path(os.environ["LOCALAPPDATA"]) / "Programs/PureBasic/Compilers/pbcompiler.exe")
    if not compiler:
        raise RuntimeError("Set PMF_PBC_ASM to the ASM compiler")
    td = ROOT / "build" / "flutter_ui_check"
    td.mkdir(parents=True, exist_ok=True)
    exe = td / ("check.exe" if os.name == "nt" else "check")
    flags = ["/CONSOLE", "/EXE"] if os.name == "nt" else ["-c", "-e"]
    p = subprocess.run([compiler, str(ROOT / "tools/flutter_ui_check.pb"), *flags, str(exe)],
                       capture_output=True, text=True, timeout=120)
    assert p.returncode == 0, p.stdout + p.stderr
    subprocess.run([str(exe)], check=True, timeout=120)


if __name__ == "__main__":
    main()

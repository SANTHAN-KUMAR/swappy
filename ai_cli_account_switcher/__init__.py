"""Launcher shims for AI CLI Account Switcher (Windows)."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

__version__ = "1.1.0"


def _package_root() -> Path:
    here = Path(__file__).resolve().parent
    if (here / "src").is_dir():
        return here
    # Editable / source checkout layout: repo root is one level up.
    repo_root = here.parent
    if (repo_root / "src").is_dir():
        return repo_root
    raise FileNotFoundError(f"Could not locate PowerShell scripts directory near {here}")


def run_script(script_base: str, argv: list[str] | None = None) -> int:
    if sys.platform != "win32":
        print(
            f"{script_base}: ai-cli-account-switcher currently supports Windows 10/11 x64.",
            file=sys.stderr,
        )
        return 1

    args = sys.argv[1:] if argv is None else argv
    ps_script = _package_root() / "src" / f"{script_base}.ps1"
    cmd = [
        "powershell.exe",
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        str(ps_script),
        *args,
    ]
    completed = subprocess.run(cmd)
    return int(completed.returncode)


def main_ai_as() -> None:
    raise SystemExit(run_script("ai-as"))


def main_agy_as() -> None:
    raise SystemExit(run_script("agy-as"))


def main_codex_as() -> None:
    raise SystemExit(run_script("codex-as"))


def main_claude_as() -> None:
    raise SystemExit(run_script("claude-as"))


def main_oc_as() -> None:
    raise SystemExit(run_script("oc-as"))


def main_auto_as() -> None:
    raise SystemExit(run_script("auto-as"))

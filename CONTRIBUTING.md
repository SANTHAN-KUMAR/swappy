# Contributing to Swappy

Contributions, bug reports, and new CLI harness ideas are welcome.

## Local Setup

```powershell
git clone https://github.com/SANTHAN-KUMAR/swappy.git
cd swappy
```

Run the test suite before and after making changes:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/unit.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/failover-sim.ps1
```

## Guidelines

- Keep PowerShell scripts compatible with **Windows PowerShell 5.1+** (avoid PS 7-only operators such as `&&`, `||`, `??`, and ternary `?:`).
- Put shared helpers in `src/common.ps1` rather than duplicating code across wrapper scripts.
- Validate account and profile names with `Assert-AccountName` before touching filesystem paths.
- Restore any mutated process environment variables (`CODEX_HOME`, `CLAUDE_CONFIG_DIR`, or DPAPI env vars) inside `try ... finally` blocks.
- Keep `tests/unit.ps1` isolated using temporary directories (`$env:USERPROFILE`, `$env:APPDATA`, `$env:PATH`).

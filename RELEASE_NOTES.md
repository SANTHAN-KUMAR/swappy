## Swappy — v1.2.0

Renamed project to **Swappy** (`swappy` CLI, `swappy-ai` on npm/PyPI/Scoop, `SANTHAN-KUMAR/swappy` on GitHub).

### One-line install

```powershell
irm https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1 | iex
```

Or via `uv` / `pip` / `npm` (`swappy-ai`) / `scoop` — see [README](https://github.com/SANTHAN-KUMAR/swappy#quick-install-1-line).

### Highlights

- **Renamed CLI & packages**: `ai-as` -> `swappy`, package name `swappy-ai` (npm, PyPI, Scoop), env profile store migrated automatically from `~/.ai-as/env` to `~/.swappy/env`.
- **Clean shared core** (`src/common.ps1`): unified isolated CLI launcher (`codex-as` & `claude-as`), live streaming in `auto-as`, `NO_COLOR` support, and `--version` across all commands.
- **Real CLI failover fixes**: `codex exec resume --last`, `claude -c --allow-account-switch`, `opencode` `mcp_*` filtering (`--target` override), and `PATH`-ordered `agy-auth` lookup.
- **CI & automated releases**: GitHub Actions test suite (`smoke.ps1`, `unit.ps1`, `failover-sim.ps1`) and automated `swappy-windows-x64.zip` release builds.

## AI CLI Account Switcher — v1.1.0

Polished codebase, bug fixes, live streaming failover, unit test suite, and hassle-free one-line installation options.

### One-line install

```powershell
irm https://raw.githubusercontent.com/SANTHAN-KUMAR/ai-cli-account-switcher/main/get.ps1 | iex
```

Or via `uv` / `pip` / `npm` / `scoop` — see [README](https://github.com/SANTHAN-KUMAR/ai-cli-account-switcher#quick-install-1-line).

### What's new in v1.1.0

- **Codebase & modularity**: extracted shared `src/common.ps1` helper library, unified `codex-as` and `claude-as` via `Invoke-IsolatedCli`, added `--version` / `-v` across all CLIs, and respected `NO_COLOR`.
- **Live output streaming in `auto-as`**: prints CLI output in real time while still detecting quota/rate-limit errors.
- **Real CLI failover fixes**:
  - `codex` retries now use `codex exec resume --last` (or `codex resume --last`).
  - `claude` retries automatically pass `-c --allow-account-switch` in print mode.
  - `opencode` skips `mcp_*` OAuth credentials by default (or accepts `--target <id>`).
  - `Get-AgyAuthExe` now respects `PATH` directory order so test shims and user overrides work cleanly.
- **Safety & UX**:
  - `status` no longer creates an empty folder for nonexistent accounts.
  - Account names are validated consistently on `remove` and `env` operations.
  - Parent `CODEX_HOME` / `CLAUDE_CONFIG_DIR` / `env use` variables are always restored cleanly on exit.
  - Added `ai-as env show` (inspect key names without exposing secrets) and `ai-as update`.
  - Fixed `install.ps1` parameter bug when a CLI is not installed.
- **Packaging & CI**: added `get.ps1`, `package.json` + `bin/*.js`, `pyproject.toml` + `ai_cli_account_switcher`, Scoop manifest, GitHub Actions CI & Release workflows, and `tests/unit.ps1`.

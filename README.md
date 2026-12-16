# Swappy

[![Release](https://img.shields.io/github/v/release/SANTHAN-KUMAR/swappy?style=flat-square)](https://github.com/SANTHAN-KUMAR/swappy/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/SANTHAN-KUMAR/swappy/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/SANTHAN-KUMAR/swappy/actions)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-0078D4?style=flat-square)](https://github.com/SANTHAN-KUMAR/swappy)
[![License: MIT](https://img.shields.io/badge/license-MIT-green?style=flat-square)](LICENSE)

**One command, many accounts.** Save each login once, then launch **Antigravity (`agy`)**, **Codex**, **Claude Code**, **OpenCode**, or any API-key CLI under the account you want — with automatic quota failover when a turn hits a rate limit.

> Built for Windows 10/11 x64 (`PowerShell 5.1+`). Zero external runtime required for the PowerShell installer; optional `npm` and `pip`/`uv` packages (`swappy-ai`) also included.

---

## Quick Install (1-Line)

### PowerShell (recommended — zero dependencies)

```powershell
irm https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1 | iex
```

### Python (`uv` or `pip`)

```powershell
# Using uv (installs isolated CLI shims on PATH)
uv tool install git+https://github.com/SANTHAN-KUMAR/swappy.git

# Or using pip
pip install git+https://github.com/SANTHAN-KUMAR/swappy.git
```

### Node / npm

```powershell
npm install -g swappy-ai
# or run directly without installing:
npx swappy-ai setup
```

### Scoop

```powershell
scoop install https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/scoop/swappy-ai.json
```

### Manual Zip

1. Download **`swappy-windows-x64.zip`** from [Releases](https://github.com/SANTHAN-KUMAR/swappy/releases).
2. Unzip anywhere (e.g. `C:\Tools\swappy`) and double-click **`install.cmd`** (or run `powershell -ExecutionPolicy Bypass -File install.ps1`).
3. Open a **new** terminal.

---

## Guided Setup

```powershell
swappy setup
```

`setup` detects installed CLIs and walks through signing in once per account. Verify anytime with:

```powershell
swappy doctor     # installed CLIs, versions, and auth locations
swappy list       # every saved account across all harnesses
```

---

## Daily Use

```powershell
swappy agy personal --dangerously-skip-permissions     # Antigravity CLI, new chat
swappy agy personal -c --dangerously-skip-permissions  # resume this folder's last chat

swappy codex work                                      # Codex as "work"
swappy codex work resume --last                        # resume last Codex session

swappy claude work                                     # Claude Code as "work"
swappy claude work -c                                  # resume last Claude chat

swappy opencode opencode Personal                      # OpenCode provider account
```

Shortcut commands are installed on `PATH` too: `agy-as`, `codex-as`, `claude-as`, `oc-as`, `auto-as`.

### Command Cheat Sheet

| Command | Purpose |
|---|---|
| `swappy setup` | Interactive one-time login wizard |
| `swappy doctor` | Check installed CLIs, versions, and account stores |
| `swappy list` (`ls`) | List all saved accounts across every harness |
| `swappy update` | Update Swappy to the latest release |
| `swappy <cli> <label> [args...]` | Launch `agy`, `codex`, `claude`, or `opencode` as `<label>` |
| `swappy auto <cli> [args...]` | Run once; auto-switch accounts and resume on quota errors |
| `swappy env add\|list\|show\|use\|remove` | Manage DPAPI-encrypted API key / env var profiles |

---

## Zero-Touch Quota Failover

Start once with `auto`; it streams live output, catches quota/rate-limit errors (`429`, `resource_exhausted`, `rate limit`, `usage limit`, etc.), switches to the next account (highest remaining quota first for `agy`), and resumes **the same conversation**:

```powershell
swappy auto agy -p "finish the migration" --dangerously-skip-permissions
swappy auto codex exec "finish the migration"
swappy auto claude -p "finish the migration"
swappy auto opencode run "finish the migration"
```

- **`agy`**: sorted by remaining 5-hour / weekly quota via `agy-auth list --json`.
- **`codex`**: automatically translates retries to `codex exec resume --last` (or `codex resume --last`).
- **`claude`**: automatically passes `-c --allow-account-switch` in print mode so another account can continue the session.
- **`opencode`**: skips `mcp_*` OAuth entries by default (pass `--target <id>` to restrict to one provider).

> **Honest limitation:** automatic failover works for print/scripted turns where a failed turn can be replayed. An interactive full-screen TUI cannot be intercepted mid-turn by any wrapper — switch between turns with `swappy <cli> <label> -c`.

### Parallel Sessions

- **Codex** and **Claude Code** use isolated per-account directories (`CODEX_HOME` / `CLAUDE_CONFIG_DIR`) and restore your parent shell environment on exit. Two terminals can run different accounts simultaneously.
- **`agy`** stores one global credential swapped at launch. Run different folders/accounts one at a time and always launch via `swappy` / `agy-as`.

---

## Any Other CLI (Encrypted Env Profiles)

Generic **env profiles** cover any tool authenticated via environment variables (`gemini`, `aider`, custom scripts, API keys). Values are encrypted with **Windows DPAPI** for your user account:

```powershell
swappy env add gemini personal
swappy env list
swappy env show gemini personal                # variable names only (values hidden)
swappy env use gemini personal -- gemini -p "hello"
swappy env remove gemini personal
```

`env use` injects variables only for that child process and restores your shell afterward.

---

## How Auth Is Stored

| Harness | Auth Location | Switching Mechanism |
|---|---|---|
| `agy` | Windows Credential Manager (`gemini / antigravity`) | Bundled `agy-auth.exe` swaps credential at launch |
| Codex | `~/.codex-accounts/<name>/auth.json` | Isolated `CODEX_HOME` per account |
| Claude Code | `~/.claude-accounts/<name>/.credentials.json` | Isolated `CLAUDE_CONFIG_DIR` per account |
| OpenCode | SQLite (`~/.local/share/opencode/opencode.db`) | `opencode auth switch <target> <credential>` |
| Generic CLIs | `~/.swappy/env/<harness>/<name>.dat` | DPAPI-encrypted JSON injected per process |

| Installed Path | Contents |
|---|---|
| `%USERPROFILE%\.local\bin\` | `swappy` + 5 shortcut wrappers (`.ps1` + `.cmd`) + `common.ps1` + `agy-auth.exe` |
| `%APPDATA%\agy-auth\` | Encrypted `agy` snapshots + `encryption.key` |

> **Important:** back up `%APPDATA%\agy-auth\encryption.key` — without it, saved `agy` snapshots cannot be restored.

Nothing in this repository reads, uploads, or transmits your credentials.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `'swappy' is not recognized` | Open a new terminal (`PATH` applies to new processes). |
| PowerShell execution policy block | Use the `.cmd` shims (`install.cmd`, `swappy.cmd`), or install via `npm`/`uv`/`get.ps1`. |
| `agy` says "Please sign in" | Run `swappy agy <label>` again; a running `agy` process keeps its startup token. |
| `agy-auth` prints "update available" | Harmless upstream notice from the bundled binary. |
| OpenCode list shows duplicate labels | Use credential IDs (`swappy list`) when switching manually. |
| Account folder corrupted | `codex-as remove <name>` / `claude-as remove <name>`, then log in again. |

---

## Development & Testing

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/unit.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/failover-sim.ps1
```

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

Add `-RemoveAccounts` to also delete saved account directories and DPAPI env profiles.

## License & Credits

MIT — see [LICENSE](LICENSE). Third-party notices in [NOTICE.md](NOTICE.md).

Built around official CLIs. Not affiliated with Google, OpenAI, Anthropic, or Anomaly.

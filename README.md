<div align="center">

<img src="https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/assets/banner.svg" alt="Swappy - Multi-account switcher and automatic quota failover for AI coding CLIs on Windows" width="100%"/>

<br/><br/>

[![GitHub Release](https://img.shields.io/github/v/release/SANTHAN-KUMAR/swappy?style=for-the-badge&color=38bdf8)](https://github.com/SANTHAN-KUMAR/swappy/releases)
[![CI Status](https://img.shields.io/github/actions/workflow/status/SANTHAN-KUMAR/swappy/ci.yml?branch=main&style=for-the-badge&label=CI)](https://github.com/SANTHAN-KUMAR/swappy/actions)
[![Windows x64](https://img.shields.io/badge/Windows_10%2F11-x64-0078D4?style=for-the-badge&logo=windows)](https://github.com/SANTHAN-KUMAR/swappy/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-34d399?style=for-the-badge)](LICENSE)

<p>
  <strong>Switch accounts and auto-failover quota limits across Antigravity (<code>agy</code>), OpenAI Codex, Claude Code, and OpenCode on Windows.</strong>
</p>

<p>
  <a href="https://santhan-kumar.github.io/swappy/">Website</a> &bull;
  <a href="#install">Install</a> &bull;
  <a href="#quick-start">Quick Start</a> &bull;
  <a href="#automatic-quota-failover">Quota Failover</a> &bull;
  <a href="#how-isolation-works">How It Works</a> &bull;
  <a href="#encrypted-env-profiles">Env Profiles</a>
</p>

</div>

---

If you juggle personal, work, or team accounts across AI coding CLIs, hitting a 5-hour or weekly rate limit mid-task usually means logging out, re-authenticating in a browser, and losing your active session.

**Swappy** keeps every login saved locally and lets you launch any CLI under a named account in one command. When running scripted or print turns with `swappy auto`, it catches rate-limit errors, switches to the next account with available quota, and resumes the same conversation automatically.

## Install

Requires **Windows 10/11 (x64)** and **PowerShell 5.1+** (pre-installed on Windows).

### PowerShell (zero dependencies)

```powershell
irm https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1 | iex
```

### Scoop, uv, pip, or npm

<table>
<tr>
<th>Method</th>
<th>Command</th>
</tr>
<tr>
<td><strong>Scoop</strong></td>
<td>

```powershell
scoop install https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/scoop/swappy-ai.json
```

</td>
</tr>
<tr>
<td><strong>uv</strong></td>
<td>

```powershell
uv tool install git+https://github.com/SANTHAN-KUMAR/swappy.git
```

</td>
</tr>
<tr>
<td><strong>pip</strong></td>
<td>

```powershell
pip install git+https://github.com/SANTHAN-KUMAR/swappy.git
```

</td>
</tr>
<tr>
<td><strong>npm</strong></td>
<td>

```powershell
npm install -g git+https://github.com/SANTHAN-KUMAR/swappy.git
```

</td>
</tr>
</table>

<details>
<summary><strong>Manual zip install</strong> (no terminal needed)</summary>

1. Download `swappy-windows-x64.zip` from [Releases](https://github.com/SANTHAN-KUMAR/swappy/releases/latest).
2. Extract it anywhere, for example `C:\Tools\swappy`.
3. Double-click `install.cmd` (or run `powershell -ExecutionPolicy Bypass -File install.ps1`).
4. Open a new terminal so the updated `PATH` takes effect.

</details>

---

## Quick Start

Run guided setup once to detect your installed CLIs and sign in to each account:

```powershell
swappy setup
```

Check your environment and saved accounts anytime:

```powershell
swappy doctor
swappy list
```

Example `swappy doctor` output:

```text
  swappy doctor (v1.2.0)
  Install dir: C:\Users\kiran\.local\bin

  [+] agy        C:\Users\kiran\AppData\Local\agy\bin\agy.EXE (1.5.32)
      switcher : C:\Users\kiran\.local\bin\agy-auth.exe
      keyring  : gemini / antigravity
  [+] codex      C:\Users\kiran\AppData\Local\Programs\OpenAI\Codex\bin\codex.exe (codex-cli 0.177.4)
      homes    : C:\Users\kiran\.codex-accounts (2 saved)
  [+] claude     C:\Users\kiran\.local\bin\claude.exe (2.1.346 (Claude Code))
      homes    : C:\Users\kiran\.claude-accounts (0 saved)
  [+] opencode   C:\Users\kiran\AppData\Roaming\npm\opencode.cmd (opencode v2.0.24)
      db       : C:\Users\kiran\.local\share\opencode\opencode.db

  env profiles : C:\Users\kiran\.swappy\env (0 saved)
```

Launch any CLI under a saved label:

```powershell
swappy agy personal --dangerously-skip-permissions     # Antigravity CLI, new chat
swappy agy personal -c --dangerously-skip-permissions  # resume last chat in this folder

swappy codex work                                      # Codex using "work" home
swappy codex work resume --last                        # resume last Codex session

swappy claude work                                     # Claude Code using "work" config
swappy claude work -c                                  # resume last Claude session

swappy opencode opencode Personal                      # OpenCode provider account
```

Direct shortcuts are also placed on `PATH`: `agy-as`, `codex-as`, `claude-as`, `oc-as`, and `auto-as`.

### Command Reference

| Command | Description |
|---|---|
| `swappy setup` | Guided one-time login for detected CLIs |
| `swappy doctor` | Show installed CLI paths, versions, and account counts |
| `swappy list` (`ls`) | List all saved accounts across every harness |
| `swappy update` | Update Swappy to the latest GitHub release |
| `swappy <cli> <label> [args...]` | Launch `agy`, `codex`, `claude`, or `opencode` as `<label>` |
| `swappy auto <cli> [args...]` | Run once and auto-switch + resume on quota errors |
| `swappy env add\|list\|show\|use\|remove` | Manage DPAPI-encrypted environment variable profiles |

---

## Automatic Quota Failover

`swappy auto` streams live CLI output, watches for rate-limit or quota errors (`429`, `resource_exhausted`, `rate limit`, `usage limit`, `too many requests`), switches to the next account, and replays the turn in the same conversation:

```mermaid
flowchart LR
    A["swappy auto &lt;cli&gt; ..."] --> B["Run on account #1"]
    B --> C{"Exit 0 and no quota error?"}
    C -- Yes --> D["Done"]
    C -- "No (non-quota error)" --> E["Stop and return exit code"]
    C -- "No (quota / 429)" --> F["Switch to next account"]
    F --> G["Resume same session (-c / resume --last)"]
    G --> B
```

```powershell
swappy auto agy -p "finish the migration" --dangerously-skip-permissions
swappy auto codex exec "finish the migration"
swappy auto claude -p "finish the migration"
swappy auto opencode run "finish the migration"
```

Per-CLI behavior on failover:

| CLI | Account ordering | Retry mechanism |
|---|---|---|
| `agy` | Highest remaining 5-hour / weekly quota first (`agy-auth list --json`) | Adds `-c` if no resume flag was passed |
| `codex` | Most recently used account home first | Translates `codex exec ...` to `codex exec resume --last ...` (or `codex resume --last`) |
| `claude` | Most recently used config dir first | Adds `-c` and `--allow-account-switch` in print mode (`-p`) |
| `opencode` | Provider credentials (skips `mcp_*` OAuth entries unless `--target <id>` is given) | Adds `-c` after switching active credential |

> **Scope limit:** Automatic failover applies to non-interactive or scripted turns (`-p`, `exec`, `run`), where a failed turn can be replayed. Full-screen interactive TUI sessions cannot be intercepted mid-turn by a wrapper; in a TUI, switch manually between turns with `swappy <cli> <label> -c`.

---

## How Isolation Works

| Harness | Credential Store | Isolation Method | Parallel Terminals |
|---|---|---|---|
| Antigravity (`agy`) | Windows Credential Manager (`gemini / antigravity`) | Bundled `agy-auth.exe` swaps active keyring credential at launch | No (one global token at a time) |
| Codex | `%USERPROFILE%\.codex-accounts\<name>\auth.json` | Isolated `CODEX_HOME` per process, restored on exit | Yes |
| Claude Code | `%USERPROFILE%\.claude-accounts\<name>\.credentials.json` | Isolated `CLAUDE_CONFIG_DIR` per process, restored on exit | Yes |
| OpenCode | `%USERPROFILE%\.local\share\opencode\opencode.db` | Native `opencode auth switch <target> <cred>` | Uses shared DB |
| Any other CLI | `%USERPROFILE%\.swappy\env\<harness>\<name>.dat` | Windows DPAPI-encrypted JSON injected per child process | Yes |

Nothing in Swappy uploads, logs, or transmits credentials. Keep a backup of `%APPDATA%\agy-auth\encryption.key`; without it, saved `agy` account snapshots cannot be decrypted.

---

## Encrypted Env Profiles

For tools that authenticate via environment variables (Gemini CLI, Aider, custom scripts, or raw API keys), Swappy encrypts key-value pairs using Windows DPAPI tied to your local user account:

```powershell
swappy env add gemini personal
swappy env list
swappy env show gemini personal                 # prints variable names only
swappy env use gemini personal -- gemini -p "hello"
swappy env remove gemini personal
```

`swappy env use` sets the variables only for that child process and restores your shell environment afterward.

---

<details>
<summary><strong>Where files are stored</strong></summary>

| Path | Contents |
|---|---|
| `%USERPROFILE%\.local\bin\` | `swappy`, `agy-as`, `codex-as`, `claude-as`, `oc-as`, `auto-as` (`.ps1` + `.cmd`), `common.ps1`, and `agy-auth.exe` |
| `%APPDATA%\agy-auth\` | Encrypted `agy` account snapshots and `encryption.key` |
| `%USERPROFILE%\.codex-accounts\<name>\` | Isolated Codex home directories (`config.toml` seeded on first use) |
| `%USERPROFILE%\.claude-accounts\<name>\` | Isolated Claude Code config directories (`settings.json` seeded on first use) |
| `%USERPROFILE%\.swappy\env\<harness>\<name>.dat` | DPAPI-encrypted environment profiles |

</details>

<details>
<summary><strong>Troubleshooting</strong></summary>

| Symptom | Fix |
|---|---|
| `'swappy' is not recognized` | Open a new terminal so the updated user `PATH` is loaded. |
| PowerShell execution policy warning | Run the `.cmd` shims (`swappy.cmd`, `install.cmd`) or install via `get.ps1`. |
| `agy` still asks to sign in | Run `swappy agy <label>` again; an already-running `agy` process holds its startup token. |
| `agy-auth` prints "update available" | Upstream notice from the bundled `agy-auth.exe` binary; safe to ignore. |
| OpenCode shows duplicate account labels | Pass the credential ID shown in `swappy list` instead of the label. |
| Corrupted Codex or Claude folder | Run `codex-as remove <name>` or `claude-as remove <name>`, then log in again. |

</details>

<details>
<summary><strong>Development, tests, and uninstall</strong></summary>

Run the full local test suite:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/unit.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/failover-sim.ps1
```

Uninstall Swappy:

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

Add `-RemoveAccounts` to also delete saved Codex/Claude folders, DPAPI env profiles, and `agy-auth` snapshots.

</details>

---

## License & Credits

MIT ([LICENSE](LICENSE)). Third-party attribution for the bundled `agy-auth.exe` binary is in [NOTICE.md](NOTICE.md). Security reporting policy is in [SECURITY.md](SECURITY.md).

Built around official CLIs. Not affiliated with Google, OpenAI, Anthropic, or Anomaly.

# AI CLI Account Switcher

One installer, one command, many accounts. Save each account once, then launch
**Antigravity (`agy`)**, **Codex**, **Claude Code**, **OpenCode**, or any other CLI
under the account you choose — no re-login, no manual config edits.

> Windows 10/11 x64, PowerShell 5.1+ (built in). No Node, npm, Python or extra tooling needed.

---

## Install (30 seconds)

1. Download **`ai-cli-account-switcher-windows-x64.zip`** from
   [Releases](https://github.com/SANTHAN-KUMAR/ai-cli-account-switcher/releases).
2. Unzip anywhere, e.g. `C:\Tools\ai-switcher`.
3. Double-click **`install.cmd`**. If Windows warns: **More info → Run anyway**.
4. Say **yes** when asked to run guided setup.
5. Open a **new** terminal.

Or from a terminal:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

Re-running the installer updates the scripts (old copies become `.bak`).

---

## Guided setup

```powershell
ai-as setup
```

It detects which CLIs you have, then walks through signing in to as many accounts as you
want for each one. Sign in once per account — everything after that is a label.

Check the result:

```powershell
ai-as doctor     # what's installed and where auth lives
ai-as list       # every saved account, all harnesses
```

---

## Daily use

```powershell
ai-as agy personal --dangerously-skip-permissions   # Antigravity CLI, new chat
ai-as agy personal -c --dangerously-skip-permissions # resume this folder's last chat

ai-as codex work                                    # Codex as "work"
ai-as claude work -c                                # Claude Code, resume
ai-as opencode opencode Personal                    # OpenCode provider account
```

Shortcut commands are installed too: `agy-as`, `codex-as`, `claude-as`, `oc-as`, `auto-as`.

### Zero-touch quota failover

Start once with `auto`; it catches a quota/rate-limit error, picks the next account with the
most quota left, and re-runs **the same conversation** with `-c` / `resume`. You are never
asked anything:

```powershell
ai-as auto agy -p "finish the migration" --dangerously-skip-permissions
ai-as auto codex -p "finish the migration"
ai-as auto claude -p "finish the migration"
ai-as auto opencode -p "finish the migration"
```

The agy order comes from `agy-auth list --json` (five-hour and weekly quota remaining), so the
healthiest account is tried first. It stops when a turn succeeds, when the failure is not about
quota, or when all saved accounts are exhausted (maximum 8 attempts).

> **Honest limitation:** this works for print/scripted sessions (a failed turn can be replayed).
> No wrapper can see a quota error *inside* an interactive full-screen TUI mid-turn; there,
> switch between turns with `ai-as agy <label> -c`. `auto` is the "fire and forget" path for
> automation.

### When quota hits mid-session (manual)

```powershell
ai-as agy pro2 -c --dangerously-skip-permissions    # same conversation, different account
```

For agy, the conversation lives locally and is replayed each turn — changing the account
between turns keeps the full context. Only the failed turn has to be re-asked.

### Parallel sessions

Codex and Claude Code use a separate config directory per account: fully isolated, so two
terminals can run different accounts at the same time. agy uses one global credential that is
swapped at launch; a running agy process keeps the account it started with. Use different
folders for parallel sessions and always launch with `ai-as` (never bare `agy`).

---

## Any other CLI or provider

Generic **env profiles** cover anything that authenticates with environment variables
(gemini, cursor-agent, aider, custom scripts, API keys, etc.). Values are encrypted with
Windows DPAPI for your user account and never written as plain text:

```powershell
ai-as env add gemini personal        # enter GEMINI_API_KEY=... etc, blank line to finish
ai-as env add gemini work
ai-as env list
ai-as env use gemini work -- gemini -p "hello"
ai-as env remove gemini personal
```

`env use` applies the variables only to that child process and restores them afterwards.

OpenCode accounts are managed natively through its own credential store — the wrapper calls
`opencode auth switch` before starting it. OpenCode's `/connect` or `opencode auth login`
can add accounts.

---

## How each harness is handled

| Harness | Auth location | Switching |
|---|---|---|
| `agy` | Windows Credential Manager (`gemini / antigravity`) | `agy-auth` swaps credential at launch (bundled binary, no npm) |
| Codex | `~/.codex/auth.json` | isolated `CODEX_HOME` per account |
| Claude Code | `~/.claude/.credentials.json` | isolated `CLAUDE_CONFIG_DIR` per account |
| OpenCode | SQLite (`~/.local/share/opencode/opencode.db`) | `opencode auth switch <target> <credential>` |
| Anything else | encrypted env profiles in `~/.ai-as/env` | variables injected per process |

Nothing in this repo reads, uploads, or transmits your credentials. Each tool keeps its own
auth in its own native store.

---

## Where files go

| Path | Contents |
|---|---|
| `%USERPROFILE%\.local\bin\` | 10 wrappers + bundled `agy-auth.exe` |
| `%APPDATA%\agy-auth\` | agy account snapshots (encrypted) + `encryption.key` |
| `%USERPROFILE%\.codex-accounts\<name>\` | Codex per-account home |
| `%USERPROFILE%\.claude-accounts\<name>\` | Claude per-account config |
| `%USERPROFILE%\.ai-as\env\<harness>\<name>.dat` | DPAPI-encrypted env profiles |

**Back up `%APPDATA%\agy-auth\encryption.key`** — without it, saved agy snapshots cannot be
restored.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `'ai-as' is not recognized` | Open a new terminal; PATH is applied to new processes only. |
| Script blocked by policy | Use the `.cmd` shims (`install.cmd`, `ai-as.cmd`) — they bypass execution policy. |
| `agy` says "Please sign in" | Run `ai-as agy <label>` again; a running agy session keeps the old token. |
| `agy-auth` prints "update available" | Harmless notice; it is already bundled at the current release. |
| OpenCode list shows duplicates | Use credential IDs (`ai-as list`) rather than labels when switching. |
| Account folder got corrupted | `codex-as remove <name>` / `claude-as remove <name>`, then sign in again. |

---

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

Add `-RemoveAccounts` to delete every saved account as well. Your current CLI logins are not
modified.

---

## Licence / credits

MIT — see [LICENSE](LICENSE). Third-party notices in [NOTICE.md](NOTICE.md).

Built around official CLIs. Not affiliated with Google, OpenAI, Anthropic, or Anomaly.
No warranty; use at your own risk.

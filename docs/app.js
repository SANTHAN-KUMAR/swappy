'use strict';

(function () {
  const INSTALL_METHODS = {
    ps: {
      cmd: 'irm https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1 | iex',
      hint: 'Zero dependencies. Installs into <code>%USERPROFILE%\\.local\\bin</code> with bundled <code>agy-auth.exe</code>.'
    },
    scoop: {
      cmd: 'scoop install https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/scoop/swappy-ai.json',
      hint: 'Installs via Scoop with SHA256 verification against the v1.2.0 release archive.'
    },
    uv: {
      cmd: 'uv tool install git+https://github.com/SANTHAN-KUMAR/swappy.git',
      hint: 'Installs isolated <code>swappy</code> and shortcut executables via <code>uv</code>.'
    },
    pip: {
      cmd: 'pip install git+https://github.com/SANTHAN-KUMAR/swappy.git',
      hint: 'Installs the <code>swappy-ai</code> Python wrapper and CLI entry points.'
    },
    npm: {
      cmd: 'npm install -g git+https://github.com/SANTHAN-KUMAR/swappy.git',
      hint: 'Installs global Node shims for <code>swappy</code>, <code>agy-as</code>, <code>codex-as</code>, <code>claude-as</code>, <code>oc-as</code>, and <code>auto-as</code>.'
    }
  };

  const HARNESS_DEMOS = {
    claude: {
      iso: 'CLAUDE_CONFIG_DIR per account',
      retry: '-c --allow-account-switch',
      lines: [
        { cls: 't-cmd', text: '> swappy auto claude -p "refactor auth middleware"' },
        { cls: 't-info', text: '  [1] START as work (as requested)' },
        { cls: 't-muted', text: '  API Error: 429 rate_limit_error (5h usage limit reached)' },
        { cls: 't-warn', text: '  [!] Quota hit on work; switching to next account...' },
        { cls: 't-info', text: '  [2] RESUME as personal (same conversation)' },
        { cls: 't-muted', text: '  Updated src/auth.ts and verified 14 unit tests.' },
        { cls: 't-ok', text: '  [+] Done on personal.' }
      ]
    },
    codex: {
      iso: 'CODEX_HOME per account',
      retry: 'codex exec resume --last',
      lines: [
        { cls: 't-cmd', text: '> swappy auto codex exec "add retry backoff"' },
        { cls: 't-info', text: '  [1] START as team-a (as requested)' },
        { cls: 't-muted', text: '  Error: usage limit exceeded for workspace' },
        { cls: 't-warn', text: '  [!] Quota hit on team-a; switching to next account...' },
        { cls: 't-info', text: '  [2] RESUME as personal (same conversation)' },
        { cls: 't-muted', text: '  Applied exponential backoff in client.go.' },
        { cls: 't-ok', text: '  [+] Done on personal.' }
      ]
    },
    agy: {
      iso: 'Windows Credential Manager (agy-auth)',
      retry: '-c (sorted by remaining quota)',
      lines: [
        { cls: 't-cmd', text: '> swappy auto agy -p "finish the migration"' },
        { cls: 't-info', text: '  [1] START as pro-2 (82% 5h / 74% weekly)' },
        { cls: 't-muted', text: '  Error: 429 resource_exhausted' },
        { cls: 't-warn', text: '  [!] Quota hit on pro-2; switching to next account...' },
        { cls: 't-info', text: '  [2] RESUME as pro-1 (same conversation)' },
        { cls: 't-muted', text: '  Migration 004_users.sql generated and applied.' },
        { cls: 't-ok', text: '  [+] Done on pro-1.' }
      ]
    },
    opencode: {
      iso: 'opencode auth switch (skips mcp_*)',
      retry: '-c after credential switch',
      lines: [
        { cls: 't-cmd', text: '> swappy auto opencode run "summarize diff"' },
        { cls: 't-info', text: '  [1] START as opencode/Personal (cred_1869d7cb)' },
        { cls: 't-muted', text: '  Error: 429 too many requests' },
        { cls: 't-warn', text: '  [!] Quota hit on opencode/Personal (cred_1869d7cb); switching...' },
        { cls: 't-info', text: '  [2] RESUME as opencode/Personal (cred_1869b7f7)' },
        { cls: 't-muted', text: '  3 files changed across billing and webhooks.' },
        { cls: 't-ok', text: '  [+] Done on opencode/Personal (cred_1869b7f7).' }
      ]
    },
    env: {
      iso: 'DPAPI-encrypted ~/.swappy/env',
      retry: 'restores shell env on child exit',
      lines: [
        { cls: 't-cmd', text: '> swappy env show gemini work' },
        { cls: 't-info', text: '  [*] gemini/work variables (values hidden):' },
        { cls: 't-muted', text: '      GEMINI_API_KEY' },
        { cls: 't-cmd', text: '> swappy env use gemini work -- gemini -p "check logs"' },
        { cls: 't-muted', text: '  All 3 worker logs clean; 0 errors in last hour.' },
        { cls: 't-ok', text: '  (parent GEMINI_API_KEY restored after exit)' }
      ]
    }
  };

  const installCmdEl = document.getElementById('install-cmd');
  const installHintEl = document.getElementById('install-hint');
  const copyBtn = document.getElementById('copy-install');
  const tabBtns = document.querySelectorAll('.tab-btn');

  tabBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.getAttribute('data-install');
      const spec = INSTALL_METHODS[key];
      if (!spec) return;
      tabBtns.forEach((b) => {
        const active = b === btn;
        b.classList.toggle('is-active', active);
        b.setAttribute('aria-selected', String(active));
      });
      installCmdEl.textContent = spec.cmd;
      installHintEl.innerHTML = spec.hint;
      copyBtn.textContent = 'Copy';
    });
  });

  copyBtn.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(installCmdEl.textContent || '');
      copyBtn.textContent = 'Copied';
      setTimeout(() => { copyBtn.textContent = 'Copy'; }, 1600);
    }
    catch {
      copyBtn.textContent = 'Select & Ctrl+C';
    }
  });

  const screen = document.getElementById('console-screen');
  const metaIso = document.getElementById('meta-iso');
  const metaRetry = document.getElementById('meta-retry');
  const harnessBtns = document.querySelectorAll('.harness-btn');
  const replayBtn = document.getElementById('replay-btn');

  let activeHarness = 'claude';
  let timerIds = [];

  function clearTimers() {
    timerIds.forEach((id) => clearTimeout(id));
    timerIds = [];
  }

  function renderHarness(name, animate) {
    clearTimers();
    activeHarness = name;
    const data = HARNESS_DEMOS[name];
    if (!data) return;

    metaIso.textContent = data.iso;
    metaRetry.textContent = data.retry;
    screen.innerHTML = '';

    if (!animate) {
      data.lines.forEach((line) => {
        const span = document.createElement('span');
        span.className = line.cls;
        span.textContent = line.text + '\n';
        screen.appendChild(span);
      });
      return;
    }

    data.lines.forEach((line, idx) => {
      const id = setTimeout(() => {
        const span = document.createElement('span');
        span.className = line.cls;
        span.textContent = line.text + '\n';
        screen.appendChild(span);
      }, idx * 240);
      timerIds.push(id);
    });
  }

  harnessBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      const name = btn.getAttribute('data-harness');
      harnessBtns.forEach((b) => {
        const active = b === btn;
        b.classList.toggle('is-active', active);
        b.setAttribute('aria-selected', String(active));
      });
      renderHarness(name, true);
    });
  });

  replayBtn.addEventListener('click', () => renderHarness(activeHarness, true));

  renderHarness('claude', true);
})();

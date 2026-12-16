'use strict';

const { spawnSync } = require('child_process');
const path = require('path');

function runWrapper(scriptBaseName) {
  if (process.platform !== 'win32') {
    console.error(`${scriptBaseName}: ai-cli-account-switcher currently supports Windows 10/11 x64.`);
    process.exit(1);
  }

  const psScript = path.resolve(__dirname, '..', 'src', `${scriptBaseName}.ps1`);
  const args = [
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    psScript,
    ...process.argv.slice(2),
  ];

  const result = spawnSync('powershell.exe', args, { stdio: 'inherit' });
  if (result.error) {
    console.error(`${scriptBaseName}: failed to launch powershell.exe: ${result.error.message}`);
    process.exit(1);
  }
  process.exit(typeof result.status === 'number' ? result.status : 1);
}

module.exports = { runWrapper };

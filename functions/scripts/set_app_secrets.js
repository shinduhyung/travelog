// Copies the two keys lookupFlight and tripLogAi need from the repo-root .env
// into Firebase secrets, without printing them. Run: node functions/scripts/set_app_secrets.js
const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const root = path.join(__dirname, '..', '..');
const env = fs.readFileSync(path.join(root, '.env'), 'utf8');

for (const name of ['AERODATABOX_API_KEY', 'DEEPSEEK_API_KEY']) {
  const value = env.match(new RegExp(`^${name}=(.*)$`, 'm'))?.[1].trim().replace(/^["']|["']$/g, '');
  if (!value) {
    console.error(`${name} is missing from .env`);
    process.exit(1);
  }
  const run = spawnSync(`firebase functions:secrets:set ${name} --data-file -`, {
    cwd: root, shell: true, input: value, stdio: ['pipe', 'inherit', 'inherit'],
  });
  if (run.status !== 0) process.exit(run.status ?? 1);
}

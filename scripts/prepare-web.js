const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const output = path.join(root, 'www');
const required = [
  'index.html',
  'manifest.webmanifest',
  'service-worker.js',
  'connect-liberia-icon.svg'
];

for (const file of required) {
  const source = path.join(root, file);
  if (!fs.existsSync(source)) {
    throw new Error('Required Connect Liberia app file is missing: ' + file);
  }
}

fs.rmSync(output, { recursive: true, force: true });
fs.mkdirSync(output, { recursive: true });

for (const file of required) {
  fs.copyFileSync(path.join(root, file), path.join(output, file));
}

console.log('Prepared the shared Connect Liberia website for Android.');

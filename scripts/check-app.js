const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const htmlPath = path.join(root, 'index.html');
const html = fs.readFileSync(htmlPath, 'utf8');
const inlineScripts = [...html.matchAll(/<script\\b([^>]*)>([\\s\\S]*?)<\\/script\\s*>/gi)]
  .filter((match) => !/\\bsrc\\s*=/.test(match[1]))
  .map((match) => match[2])
  .filter((source) => source.trim());

if (!inlineScripts.length) {
  throw new Error('No inline application JavaScript was found in index.html.');
}

inlineScripts.forEach((source, index) => {
  new vm.Script(source, { filename: 'index.html:inline-script-' + (index + 1) });
});

JSON.parse(fs.readFileSync(path.join(root, 'manifest.webmanifest'), 'utf8'));

for (const file of ['service-worker.js', 'connect-liberia-icon.svg']) {
  if (!fs.existsSync(path.join(root, file))) {
    throw new Error('Required app asset is missing: ' + file);
  }
}

console.log('Passed: ' + inlineScripts.length + ' inline JavaScript block(s), app manifest JSON, and required app assets.');

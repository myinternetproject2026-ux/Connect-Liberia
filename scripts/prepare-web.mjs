import { mkdir, copyFile, cp } from 'node:fs/promises';
await mkdir('www', { recursive: true });
for (const file of ['index.html','manifest.webmanifest','sw.js','app-icon.svg','calls.js','creator-studio.js','group-calls.js','phone.js','offline.html']) await copyFile(file, 'www/' + file);
try { await cp('assets','www/assets',{recursive:true}); } catch {}

const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const htmlPath = path.join(root, 'index.html');
const html = fs.readFileSync(htmlPath, 'utf8');
const inlineScripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\s*>/gi)]
  .filter((match) => !/\bsrc\s*=/.test(match[1]))
  .map((match) => match[2])
  .filter((source) => source.trim());

function assert(condition, message) {
  if (!condition) throw new Error(message);
}

if (!inlineScripts.length) {
  throw new Error('No inline application JavaScript was found in index.html.');
}

inlineScripts.forEach((source, index) => {
  new vm.Script(source, { filename: 'index.html:inline-script-' + (index + 1) });
});

JSON.parse(fs.readFileSync(path.join(root, 'manifest.webmanifest'), 'utf8'));

// Validate the Cloudflare Worker entrypoint before deployment.
const workerSource = fs.readFileSync(path.join(root, 'worker.js'), 'utf8');
// Cloudflare Workers use ES modules; normalize the default export for Node's
// classic vm.Script parser while still validating the complete entrypoint syntax.
new vm.Script(workerSource.replace(/^\s*export\s+default\s+/, 'const worker = '), { filename: 'worker.js' });
JSON.parse(fs.readFileSync(path.join(root, 'wrangler.jsonc'), 'utf8'));
JSON.parse(fs.readFileSync(path.join(root, 'wrangler.preview.jsonc'), 'utf8'));

for (const file of ['service-worker.js', 'connect-liberia-icon.svg']) {
  if (!fs.existsSync(path.join(root, file))) {
    throw new Error('Required app asset is missing: ' + file);
  }
}

// Cloudflare may deploy directly without running a separate build command.
// Keep a committed www/ fallback and verify it matches the source website files.
for (const file of ['index.html', 'manifest.webmanifest', 'service-worker.js', 'connect-liberia-icon.svg']) {
  const source = fs.readFileSync(path.join(root, file));
  const deployed = path.join(root, 'www', file);
  assert(fs.existsSync(deployed), 'Cloudflare website asset is missing: www/' + file);
  assert(fs.readFileSync(deployed).equals(source), 'Cloudflare website asset is out of date: www/' + file);
}

const capacitor = JSON.parse(fs.readFileSync(path.join(root, 'capacitor.config.json'), 'utf8'));
assert(capacitor.appId === 'com.connectliberia.app', 'Unexpected Capacitor app ID.');
assert(capacitor.appName === 'Connect Liberia', 'Unexpected Capacitor app name.');
assert(capacitor.webDir === 'www', 'Capacitor webDir must be www.');

const requiredFeatures = [
  ['Liberia red/white/blue theme', '--green:#0038a8'],
  ['Liberia national flag branding', '🇱🇷'],
  ['County selector and flag mapping', 'countyFlagFiles'],
  ['Profile photo upload', 'uploadAvatarBtn'],
  ['Identity verification navigation', 'id="identityNav"'],
  ['Private identity document upload', 'identity-verification-documents'],
  ['Administrator identity review', 'renderIdentityAdmin'],
  ['Identity verification gate', 'Please complete identity verification before using Connect Liberia.'],
  ['Messenger', 'openConversation'],
  ['Daily habits profile feature', 'profile_habits'],
  ['Public role/personality profile feature', 'profile_personalities'],
  ['Member public profile view', 'renderMemberProfile'],
  ['Marketplace business contact email', 'contact_email'],
  ['Password recovery', 'PASSWORD_RECOVERY'],
  ['Email change confirmation', 'Send email-change confirmation'],
  ['Free Basic access information', 'Connect Liberia Free Basic'],
  ['Persistent Data Saver control', 'connectLiberiaDataSaver'],
  ['Data Saver media opt-in', 'data-load-post-media'],
  ['In-feed repost action', 'data-act="repost"'],
  ['Repost original-post reference', 'shared_post_id'],
  ['Repost handler', 'repostPost'],
  ['WebRTC voice-call control', 'startVoiceCall'],
  ['WebRTC video-call control', 'startVideoCall'],
  ['WebRTC peer connection', 'RTCPeerConnection'],
  ['Private Realtime call signaling', "call:'+ [currentUser.id,other].sort().join(':')"]
];

for (const [label, marker] of requiredFeatures) {
  assert(html.includes(marker), 'Missing expected feature marker: ' + label);
}

const repostSql = fs.readFileSync(path.join(root, 'post-sharing-setup.sql'), 'utf8');
assert(/add column if not exists shared_post_id/i.test(repostSql), 'Repost database setup is missing the shared_post_id migration.');
assert(/references public\.posts\(id\)/i.test(repostSql), 'Repost database setup must reference the original post.');

// Prevent accidental publication of privileged Supabase credentials in browser code.
// The anon/publishable key is expected here; service-role and secret keys are not.
assert(!/service_role|sb_secret_[A-Za-z0-9_-]+/i.test(html), 'A privileged Supabase key marker was found in browser HTML.');

// Features that are not implemented must not be presented as working controls.
assert(!html.includes('likeDemo('), 'Remove the demo-only like control before release.');
assert(!html.includes('shareDemo('), 'Remove the demo-only share control before release.');
assert(!html.includes('Friend connections will be connected'), 'A fake Add Friend control remains.');
assert(!html.includes('Comments will be connected in the next stage'), 'A fake comment control remains.');
assert(html.includes('normal mobile data charges may still apply'), 'The carrier zero-rating limitation must be clear to members.');


const callSql = fs.readFileSync(path.join(root, 'realtime-call-signaling-setup.sql'), 'utf8').toLowerCase();
assert(callSql.includes('on realtime.messages'), 'Call signaling SQL must apply policies to Supabase Realtime messages.');
assert((callSql.match(/realtime\.messages\.extension = 'broadcast'/g) || []).length === 2, 'Call signaling policies must be limited to broadcast messages.');
assert(callSql.includes('for select') && callSql.includes('for insert'), 'Call signaling SQL must authorize both receiving and sending.');
assert(callSql.includes('auth.uid()::text'), 'Call signaling policies must restrict access to authenticated participants.');
assert(html.includes('TURN relay'), 'The call UI must disclose that TURN is needed for reliable connectivity.');
assert(html.includes('window.__connectLiberiaAttachCallControls=attach'), 'Call controls must be exposed for the actual Messenger conversation renderer.');
assert(html.includes("await window.__connectLiberiaAttachCallControls(person)"), 'Messenger must attach call handlers after rendering a conversation.');
assert(html.includes('channelReady=false'), 'Call signaling must recover cleanly after a failed channel subscription.');


const countyMap = html.match(/const countyFlagFiles=\{([^}]+)\}/);
assert(countyMap, 'County flag mapping is missing.');
const countyCount = (countyMap[1].match(/'[^']+'\s*:/g) || []).length;
assert(countyCount === 15, 'Expected 15 Liberian county flag entries; found ' + countyCount + '.');

console.log('Checking initial WebRTC call controls and private signaling migration.');

console.log(
  'Passed: ' + inlineScripts.length + ' inline JavaScript block(s), manifest, Capacitor configuration, required feature markers, browser-key safety check, 15 county flags, and placeholder-control checks.'
);

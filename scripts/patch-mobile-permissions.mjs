import { readFile, writeFile } from 'node:fs/promises';

async function patchAndroid() {
  const path = 'android/app/src/main/AndroidManifest.xml';
  try {
    let xml = await readFile(path, 'utf8');
    const permissions = [
      'android.permission.CAMERA',
      'android.permission.RECORD_AUDIO',
      'android.permission.MODIFY_AUDIO_SETTINGS'
    ];
    for (const permission of permissions) {
      const tag = `<uses-permission android:name="${permission}" />`;
      if (!xml.includes(permission)) {
        xml = xml.replace('<application', `    ${tag}\n    <application`);
      }
    }
    await writeFile(path, xml);
    console.log('Android camera and microphone permissions configured.');
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    console.log('Android project not present; skipping Android permissions.');
  }
}

async function patchIos() {
  const path = 'ios/App/App/Info.plist';
  try {
    let xml = await readFile(path, 'utf8');
    const entries = [
      ['NSCameraUsageDescription', 'ConnectLR uses the camera for free video calls.'],
      ['NSMicrophoneUsageDescription', 'ConnectLR uses the microphone for free voice and video calls.']
    ];
    for (const [key, value] of entries) {
      if (!xml.includes(`<key>${key}</key>`)) {
        xml = xml.replace('</dict>', `  <key>${key}</key>\n  <string>${value}</string>\n</dict>`);
      }
    }
    await writeFile(path, xml);
    console.log('iOS camera and microphone usage descriptions configured.');
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    console.log('iOS project not present; skipping iOS permissions.');
  }
}

await patchAndroid();
await patchIos();

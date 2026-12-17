#!/usr/bin/env node
// Release gate: is every key that signs LocalApex for Android registered in
// Firebase? Exits non-zero, and so stops tool/release.sh, if not.
//
// Why: phone and Google sign-in on Android only work when Firebase knows the
// certificate the installed app was signed with. Copies installed from Google
// Play are re-signed with Play's own app signing key, not the upload key used
// here, so a build can sign in fine when installed from this Mac and fail for
// every customer. That must be caught before a release, not after.
//
// Checks:
//   1. Play's app signing key is still the pinned one (asks Google Play, when
//      PLAY_SERVICE_ACCOUNT_JSON points at the Play service account's key file;
//      otherwise it says it is using the pinned value only).
//   2. Firebase has Play's SHA-1 and SHA-256 and the upload key's SHA-1 and
//      SHA-256 (read live with the Firebase CLI).
//   3. The google-services.json built into the app has OAuth clients for both
//      keys' SHA-1, which is what Google sign-in matches.
//   4. With an AAB given, it is signed with the pinned upload key.
//
//   node tool/check_signing.js [path/to/app-release.aab]
//
// SKIP_SIGNING_CHECK=1 skips it, for an emergency only.

const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const PKG = 'in.mavericinfotech.localapex';
const FIREBASE_PROJECT = 'localapex-f6926';
const FIREBASE_APP = '1:1074506745592:android:17d7cd6d404e7b83111d0d';

// Play's app signing key does not change between releases. If Google Play ever
// reports a different one (a key upgrade), this check fails and these values,
// and Firebase, must be updated together.
const PLAY_KEY = {
  sha1: '4374b06e499dec0bc6772f4474b18eefcbb7dd55',
  sha256: '31cc2268a3d65e02f2936d2ab8b20a0bde88040e8e98a89f1acd9f35397408d7',
};
// The upload key in android/key.properties (CN=Maveric InfoTech).
const UPLOAD_KEY = {
  sha1: '9b542c642abfad0b7982637d393df1c54f2270e2',
  sha256: 'abad5a98b9113d65ba3246c74f6180058714df15e507a7eec3dca5a96a1d2f78',
};

const norm = (h) => h.replace(/:/g, '').toLowerCase();
const problems = [];
const ok = (msg) => console.log('  ok    ' + msg);
const bad = (msg) => { problems.push(msg); console.log('  FAIL  ' + msg); };

async function playSigningSha256() {
  const keyFile = process.env.PLAY_SERVICE_ACCOUNT_JSON;
  if (!keyFile) return null;
  const k = JSON.parse(fs.readFileSync(keyFile, 'utf8'));
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const unsigned = b64({ alg: 'RS256', typ: 'JWT' }) + '.' + b64({
    iss: k.client_email, scope: 'https://www.googleapis.com/auth/androidpublisher',
    aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 600,
  });
  const jwt = unsigned + '.' + crypto.sign('RSA-SHA256', Buffer.from(unsigned), k.private_key).toString('base64url');
  const tok = await (await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }),
  })).json();
  if (!tok.access_token) throw new Error('Play sign-in failed');
  const H = { Authorization: 'Bearer ' + tok.access_token };
  const B = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PKG}`;

  // The newest version code on any track; Play has signed that one.
  const edit = await (await fetch(B + '/edits', { method: 'POST', headers: H })).json();
  if (!edit.id) throw new Error('Play API: ' + (edit.error && edit.error.status));
  try {
    const tracks = await (await fetch(`${B}/edits/${edit.id}/tracks`, { headers: H })).json();
    const codes = (tracks.tracks || []).flatMap((t) => (t.releases || []).flatMap((r) => r.versionCodes || [])).map(Number);
    if (!codes.length) throw new Error('no releases on Play yet');
    const g = await (await fetch(`${B}/generatedApks/${Math.max(...codes)}`, { headers: H })).json();
    const shas = [...new Set((g.generatedApks || []).map((a) => norm(a.certificateSha256Hash)))];
    if (shas.length !== 1) throw new Error('Play returned ' + shas.length + ' signing keys');
    return shas[0];
  } finally {
    await fetch(`${B}/edits/${edit.id}`, { method: 'DELETE', headers: H });
  }
}

function firebaseShas() {
  const out = execFileSync('firebase', ['apps:android:sha:list', FIREBASE_APP, '--project', FIREBASE_PROJECT], {
    encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
  });
  return new Set([...out.matchAll(/\b([0-9a-f]{40}|[0-9a-f]{64})\b/g)].map((m) => m[1]));
}

function aabUploadKey(aab) {
  const out = execFileSync('keytool', ['-printcert', '-jarfile', aab], { encoding: 'utf8' });
  const sha1 = out.match(/SHA1:\s*([0-9A-F:]+)/);
  const sha256 = out.match(/SHA256:\s*([0-9A-F:]+)/);
  return sha1 && sha256 ? { sha1: norm(sha1[1]), sha256: norm(sha256[1]) } : null;
}

(async () => {
  if (process.env.SKIP_SIGNING_CHECK === '1') {
    console.log('Signing check SKIPPED (SKIP_SIGNING_CHECK=1).');
    return;
  }
  console.log('Android signing check');

  // 1. Play's key
  try {
    const live = await playSigningSha256();
    if (live === null) {
      console.log('  note  PLAY_SERVICE_ACCOUNT_JSON not set: using the pinned Play key without asking Play');
    } else if (live === PLAY_KEY.sha256) {
      ok('Google Play still signs with the pinned key');
    } else {
      bad(`Google Play now signs with ${live}, not the pinned key. Add its SHA-1 and SHA-256 to Firebase and update PLAY_KEY here.`);
    }
  } catch (e) {
    bad('could not ask Google Play for its signing key: ' + e.message);
  }

  // 2. Firebase
  let registered;
  try {
    registered = firebaseShas();
  } catch (e) {
    bad('could not read Firebase fingerprints (is the Firebase CLI signed in?)');
  }
  if (registered) {
    for (const [name, key] of [['Play signing', PLAY_KEY], ['upload', UPLOAD_KEY]]) {
      for (const kind of ['sha1', 'sha256']) {
        registered.has(key[kind])
          ? ok(`Firebase has the ${name} key's ${kind.toUpperCase()}`)
          : bad(`Firebase is missing the ${name} key's ${kind.toUpperCase()} ${key[kind]}`);
      }
    }
  }

  // 3. The config built into the app
  const gs = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'android', 'app', 'google-services.json'), 'utf8'));
  const bundled = new Set(gs.client.flatMap((c) => (c.oauth_client || [])
    .filter((o) => o.client_type === 1 && o.android_info && o.android_info.package_name === PKG)
    .map((o) => o.android_info.certificate_hash.toLowerCase())));
  for (const [name, key] of [['Play signing', PLAY_KEY], ['upload', UPLOAD_KEY]]) {
    bundled.has(key.sha1)
      ? ok(`google-services.json has the ${name} key (Google sign-in)`)
      : bad(`google-services.json has no OAuth client for the ${name} key; download it again from Firebase`);
  }

  // 4. The AAB
  const aab = process.argv[2];
  if (aab) {
    const k = aabUploadKey(aab);
    k && k.sha256 === UPLOAD_KEY.sha256
      ? ok('the AAB is signed with the upload key')
      : bad(`the AAB is not signed with the pinned upload key (${k ? k.sha256 : 'unsigned'})`);
  }

  if (problems.length) {
    console.log(`\nSigning check FAILED (${problems.length}). Sign-in would break for Play installs; not releasing.`);
    process.exit(1);
  }
  console.log('Signing check passed.');
})();

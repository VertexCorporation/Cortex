// Print configuration for review. Never modify signing profiles or host files.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const [domain,...fingerprints]=process.argv.slice(2);
if(!/^(?:[a-z0-9-]+\.)+[a-z]{2,}$/.test(domain||'')||fingerprints.length===0||
   !fingerprints.every(s=>/^(?:[a-f0-9]{2}:){31}[a-f0-9]{2}$/i.test(s))){
  console.error('Usage: node scripts/security_domains.mjs <RP hostname> <Play SHA-256 fingerprint> [additional fingerprint]');
  process.exit(2);
}
const origins=fingerprints.map(s=>'android:apk-key-hash:'+Buffer.from(s.replaceAll(':',''),'hex').toString('base64url'));
const current=readFileSync(fileURLToPath(new URL('../ios/Runner/Runner.entitlements',import.meta.url)),'utf8');
if(current.includes('com.apple.developer.associated-domains'))throw Error('Merge webcredentials into existing domains manually.');
console.log(JSON.stringify({
  server:{CORTEX_PASSKEY_RP_ID:domain,CORTEX_PASSKEY_ANDROID_ORIGINS:origins.join(',')},
  '/.well-known/assetlinks.json':[{relation:['delegate_permission/common.get_login_creds'],
    target:{namespace:'android_app',package_name:'com.vertex.cortex',sha256_cert_fingerprints:fingerprints.map(s=>s.toUpperCase())}}],
  '/.well-known/apple-app-site-association':{webcredentials:{apps:['ZTGTV53AJ7.com.vertex.cortex']}},
  'Runner.entitlements':current.replace('</dict>',`  <key>com.apple.developer.associated-domains</key>
  <array><string>webcredentials:${domain}</string></array>
</dict>`)
},null,2));

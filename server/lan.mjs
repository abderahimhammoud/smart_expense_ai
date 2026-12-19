import {execFileSync} from 'node:child_process';
import {X509Certificate} from 'node:crypto';
import {existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {networkInterfaces} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {coachServer} from './coach.mjs';

const host = process.argv[2];
const addresses = Object.values(networkInterfaces()).flat().map(i => i.address);
if (!addresses.includes(host) || !/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host)) {
  throw Error('Specify the private IPv4 address of this computer.');
}
const dir = fileURLToPath(new URL('./.lan/', import.meta.url));
mkdirSync(dir, {recursive:true, mode:0o700});
const key = join(dir,host+'.key');
const cert = join(dir,host+'.pem');
if (!existsSync(cert) || !existsSync(key) ||
    Date.parse(new X509Certificate(readFileSync(cert)).validTo) <= Date.now()) {
  const gitSSL = join(process.env.ProgramFiles || '', 'Git','usr','bin','openssl.exe');
  const config = join(dir,'openssl.cnf');
  writeFileSync(config, '[req]\ndistinguished_name=dn\n[dn]\n');
  execFileSync(existsSync(gitSSL) ? gitSSL : 'openssl', [
    'req','-config',config,'-x509','-newkey','rsa:2048','-nodes','-days','365',
    '-subj','/CN=FinFloussi LAN','-addext','subjectAltName=IP:'+host,
    '-addext','basicConstraints=critical,CA:TRUE','-keyout',key,'-out',cert
  ], {stdio:['ignore','ignore','pipe']});
}
const tls = {key:readFileSync(key),cert:readFileSync(cert)};
const url = 'https://'+host+':8787';
writeFileSync(join(dir,'app.json'), JSON.stringify({
  COACH_URL:url+'/coach', LAN_CERT:tls.cert.toString('base64')
}));
if (process.argv[3] === '--prepare') {
  console.log('Flutter configuration ready for '+url);
} else {
  const demoPayments = process.argv.includes('--demo-payments');
  if(demoPayments) console.log('DEMO: signed-in users can simulate a payment and unlock Premium.');
  coachServer({tls,demoPayments,key:process.env.OPENAI_API_KEY?.trim()}).listen(8787, host, () => {
    console.log('FinFloussi LAN '+url+' — Ctrl+C to stop');
  });
}

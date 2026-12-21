import {execFile} from 'node:child_process';
import {existsSync} from 'node:fs';
import {join} from 'node:path';
import {promisify} from 'node:util';

const sdk = process.env.ANDROID_HOME || process.env.ANDROID_SDK_ROOT ||
  join(process.env.LOCALAPPDATA || '', 'Android', 'Sdk');
const binary = join(sdk, 'platform-tools', 'adb.exe');
const run = promisify(execFile);
const adb = async (...args) => (await run(existsSync(binary) ? binary : 'adb',
  args, {windowsHide:true, timeout:8000})).stdout.trim();
const port = 'tcp:8787';
const target = 'tcp:' + Number(process.argv[2] || 8080);
let serial, status, timer, owned = false, stopped = false;

function report(message) {
  if (message !== status) console.log(message);
  status = message;
}

async function connect() {
  try {
    // Select one physical USB device and stay with it across reconnections.
    serial ||= await adb('-d', 'get-serialno');
    if (!serial || serial === 'unknown') {
      serial = undefined;
      throw new Error('No USB device');
    }
    const mappings = await adb('-s', serial, 'reverse', '--list');
    if (stopped) return;
    if (!mappings.split(/\r?\n/).some(line => line.endsWith(' ' + port + ' ' + target))) {
      owned = false;
      await adb('-s', serial, 'reverse', '--no-rebind', port, target);
      owned = true;
    }
    report('Phone connected. Open FinFloussi.');
  } catch (error) {
    report(error.code === 'ENOENT' ? 'Install Android SDK platform-tools.' :
      'Waiting for one authorized USB phone. Check USB debugging and port 8787.');
  } finally {
    if (!stopped) timer = setTimeout(connect, 4000);
  }
}

connect();
async function stop() {
  if (stopped) return;
  stopped = true;
  clearTimeout(timer);
  if (serial && owned) {
    const mappings = await adb('-s', serial, 'reverse', '--list').catch(() => '');
    if (mappings.split(/\r?\n/).some(line => line.endsWith(' ' + port + ' ' + target))) {
      await adb('-s', serial, 'reverse', '--remove', port).catch(() => {});
    }
  }
}
process.once('SIGINT', stop);
process.once('disconnect', stop);

import {pathToFileURL} from 'node:url';
import {once} from 'node:events';
import {fork} from 'node:child_process';
import {isAbsolute} from 'node:path';
import {Cloud} from './cloud.mjs';
import {coachServer} from './coach.mjs';

export async function startApi({
  host = '127.0.0.1', port = 8080, database, key, log = console.log
} = {}) {
  if (!Number.isInteger(port) || port < 0 || port > 65535) {
    throw new Error('Invalid API port');
  }
  const cloud = new Cloud(database);
  const server = coachServer({cloud, key});
  server.once('close', () => cloud.db.close());
  server.prependListener('request', (req, res) => {
    // Never log credentials, tokens, user-supplied paths or request bodies.
    const route = /^\/(health|login|register|profile|logout|sync|coach|voice|receipt|demo-payment)$/.test(req.url)
      ? req.url : '/unknown';
    res.once('finish', () => log(req.method, route, res.statusCode));
  });
  try {
    server.listen(port, host);
    await once(server, 'listening');
  } catch (error) {
    cloud.db.close();
    throw error;
  }
  return server;
}

export function apiOptions(env) {
  const render = env.RENDER === 'true';
  if (render && !isAbsolute(env.CLOUD_DB || '')) {
    throw new Error('Set CLOUD_DB to an absolute file path on the Render persistent disk.');
  }
  return {
    host: render ? '0.0.0.0' : env.API_HOST || '127.0.0.1',
    port: Number(env.PORT || (render ? 10000 : 8080)),
    database: env.CLOUD_DB || undefined,
    key: env.OPENAI_API_KEY?.trim()
  };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const options = apiOptions(process.env);
  const server = await startApi(options);
  const {address, port} = server.address();
  console.log('FinFloussi API listening on', address, port);
  console.log(options.key ? 'AI key configured' : 'AI disabled. Set OPENAI_API_KEY to enable AI.');
  if (process.env.RENDER !== 'true' && process.argv.includes('--usb')) {
    const env = {...process.env};
    delete env.OPENAI_API_KEY;
    delete env.CLOUD_PASSWORD;
    const bridge = fork(new URL('./local.mjs', import.meta.url), [String(port)], {env});
    bridge.on('error', () => console.warn('USB helper unavailable. API still running.'));
    server.once('close', () => {
      if (bridge.connected) bridge.disconnect();
    });
  }
  for (const signal of ['SIGINT', 'SIGTERM']) {
    process.once(signal, () => server.close());
  }
}

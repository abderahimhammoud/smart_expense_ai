import test from 'node:test';
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {apiOptions, startApi} from './api.mjs';
import {mkdtemp, rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';

test('Render uses the assigned port and requires an explicit database path', () => {
  assert.equal(apiOptions({}).host, '127.0.0.1');
  assert.throws(() => apiOptions({RENDER:'true'}), /CLOUD_DB/);
  const config = apiOptions({RENDER:'true', PORT:'13579', CLOUD_DB:'/var/data/finfloussi.sqlite'});
  assert.equal(config.host, '0.0.0.0');
  assert.equal(config.port, 13579);
  assert.equal(config.database, '/var/data/finfloussi.sqlite');
});

test('health and account recovery after reopening the persistent database', async t => {
  const dir = await mkdtemp(join(tmpdir(), 'finfloussi-test-'));
  const database = join(dir, 'test.sqlite');
  t.after(() => rm(dir, {recursive:true, force:true}));
  const credentials = {email:'restart@example.org',password:'temporary-fixture'};
  let id;
  for (const route of ['/register','/login']) {
    const server = await startApi({port:0, database, log:()=>{}});
    try {
      const base = 'http://127.0.0.1:' + server.address().port;
      assert.deepEqual(await (await fetch(base + '/health')).json(), {ok:true});
      const result = await fetch(base + route, {
        method:'POST', headers:{'Content-Type':'application/json'},
        body:JSON.stringify(credentials)
      });
      assert.equal(result.status, 200);
      const account = await result.json();
      assert.ok(account.id);
      if (id) assert.equal(account.id, id);
      id = account.id;
    } finally {
      await new Promise(resolve => server.close(resolve));
    }
  }
});

test('standalone API registration, login, profile and logout', async t => {
  const logs = [];
  const server = await startApi({
    port:0, database:':memory:', log:(...args) => logs.push(args.join(' '))
  });
  t.after(async () => {
    server.close();
    await once(server, 'close');
  });
  const base = 'http://127.0.0.1:' + server.address().port;
  const post = (route, body, token) => fetch(base + route, {
    method:'POST',
    headers:{'Content-Type':'application/json', Authorization:'Bearer ' + token},
    body:JSON.stringify(body)
  });
  const credentials = {email:'fixture@example.org', password:'fixture-password'};
  assert.equal((await post('/register', credentials)).status, 200);
  const result = await post('/login', credentials);
  assert.equal(result.status, 200);
  const {token} = await result.json();
  const profile = await post('/profile', {}, token);
  assert.equal((await profile.json()).email, credentials.email);
  assert.equal((await post('/logout', {}, token)).status, 200);
  assert.equal((await post('/profile', {}, token)).status, 401);
  assert.deepEqual(logs, ['POST /register 200','POST /login 200',
    'POST /profile 200','POST /logout 200','POST /profile 401']);
});

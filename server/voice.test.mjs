import test from 'node:test';
import assert from 'node:assert/strict';
import {coachServer} from './coach.mjs';

test('voice uses the Coach key and restricts bounded recordings to Premium', async t => {
  let calls = 0;
  const cloud = {authorize: token => token && {id: 'demo', premium: Number(token[0])}};
  const server = coachServer({key: 'coach-key', cloud, send: async (url, options) => {
    calls++;
    assert.equal(url, 'https://api.openai.com/v1/audio/transcriptions');
    assert.equal(options.headers.Authorization, 'Bearer coach-key');
    const form = options.body;
    assert.equal(form.get('model'), 'gpt-transcribe');
    assert.deepEqual(form.getAll('languages[]'), ['fr']);
    const wav = Buffer.from(await form.get('file').arrayBuffer());
    assert.equal(wav.toString('ascii', 0, 4), 'RIFF');
    assert.equal(wav.readUInt32LE(24), 16000);
    assert.equal(wav.readUInt32LE(40), wav.length - 44);
    assert.deepEqual(wav.subarray(44), Buffer.alloc(32000, 9));
    return calls === 1 ? Response.json({text:' Taxi 25 dirhams '})
        : new Response('private upstream error', {status: 500});
  }});
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const ask = (plan, audio = Buffer.alloc(32000, 9).toString('base64'), language = 'fr') =>
    fetch('http://127.0.0.1:' + server.address().port + '/voice', {
      method: 'POST',
      headers: {'Content-Type': 'application/json', Authorization: 'Bearer ' + plan.repeat(64)},
      body: JSON.stringify({audio, language}),
    });
  assert.equal((await ask('')).status, 401);
  assert.equal((await ask('0')).status, 403);
  assert.equal((await ask('1', 'abc')).status, 400);
  assert.equal((await ask('1', undefined, 'xx')).status, 400);
  assert.equal((await ask('1', 'a'.repeat(855000))).status, 413);
  assert.equal(calls, 0);
  assert.deepEqual(await (await ask('1')).json(), {text:'Taxi 25 dirhams'});
  const failure = await ask('1');
  assert.equal(failure.status, 502);
  assert.deepEqual(await failure.json(), {});
});

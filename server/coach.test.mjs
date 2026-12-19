const token = '1'.repeat(64);
const cloud = {authorize: value=>value===token ? {id:'test',premium:1} : null};
import test from 'node:test';
import assert from 'node:assert/strict';
import {coachServer} from './coach.mjs';

test('coach checks pairing, limits data and reads Responses output',async t => {
  let calls = 0;
  const server = coachServer({cloud,key:'mock',send:async (url,options)=>{
    calls++;
    assert.equal(url,'https://api.openai.com/v1/responses');
    const payload = JSON.parse(options.body);
    assert.equal(payload.store,false);
    assert.equal(JSON.parse(payload.input).budget.spent,100);
    assert.ok(!payload.input.includes('private'));
    if(calls===2) return Response.json({status:'incomplete'});
    return Response.json({status:'completed',output:[{type:'reasoning'},{type:'message',
      content:[{type:'output_text',text:'Résumé du mois'}]}]});
  }});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  t.after(()=>server.close());
  const ask = (code,question) => fetch('http://127.0.0.1:'+server.address().port+'/coach',{
    method:'POST',headers:{Authorization:'Bearer '+code,'Content-Type':'application/json'},
    body:JSON.stringify({question,budget:{monthLimit:null,spent:100,spentToday:20,
      fixedRemaining:0,remaining:null,leftToday:null,daysLeft:2,projection:150,
      categories:{Transport:100},description:'private'}})});
  assert.equal((await ask('bad','Bonjour')).status,401);
  assert.equal((await ask(token,'')).status,400);
  assert.equal(calls,0);
  assert.deepEqual(await (await ask(token,'Mes dépenses ?')).json(),{answer:'Résumé du mois'});
  assert.equal((await ask(token,'Encore')).status,502);
});

async function fixture(t, respond) {
  const requests = [], logs = [];
  const server = coachServer({
    key:'mock', cloud, warn:(...args)=>logs.push(args.join(' ')),
    send:async (_, options)=>{
      const payload = JSON.parse(options.body);
      requests.push(payload);
      return respond(payload);
    }
  });
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  t.after(()=>server.close());
  const ask = () => fetch('http://127.0.0.1:'+server.address().port+'/coach',{
    method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({question:'private',budget:{monthLimit:null,spent:100,spentToday:20,
      fixedRemaining:0,remaining:null,leftToday:null,daysLeft:2,projection:150,categories:{}}})});
  return {requests,logs,ask};
}

const missing = () => Response.json({error:{code:'model_not_found',message:'private'}},
  {status:404,headers:{'x-request-id':'req_123'}});

test('model 404 switches models and remembers the working model', async t=>{
  const {ask,requests,logs} = await fixture(t, ({model})=>model==='gpt-5-mini' ? missing() :
    Response.json({status:'completed',output:[{type:'message',content:[{type:'output_text',text:'OK'}]}]}));
  assert.deepEqual(await (await ask()).json(),{answer:'OK'});
  assert.equal((await ask()).status,200);
  assert.deepEqual(requests.map(x=>x.model),['gpt-5-mini','gpt-5.4-nano','gpt-5.4-nano']);
  assert.equal(requests[1].reasoning.effort,'none');
  assert.match(logs[0],/model_not_found req_123/);
  assert.ok(!logs.join('').includes('private'));
});

test('stops when all three models are unavailable', async t=>{
  const {ask,requests} = await fixture(t,missing);
  assert.equal((await ask()).status,502);
  assert.equal(new Set(requests.map(x=>x.model)).size,3);
  assert.equal(requests.length,3);
});

for (const status of [401,403,404,429,500]) {
  test('no model retry for generic HTTP '+status, async t=>{
    const {ask,requests,logs} = await fixture(t,()=>new Response('private',{status}));
    assert.equal((await ask()).status,502);
    assert.equal(requests.length,1);
    assert.ok(!logs.join('').includes('private'));
  });
}

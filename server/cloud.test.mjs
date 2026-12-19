import {Cloud} from './cloud.mjs';
import {coachServer} from './coach.mjs';
import test from 'node:test';
import assert from 'node:assert/strict';

test('premium sessions, isolation, restore, tombstones and revocation',async t=>{
  const cloud=new Cloud(':memory:');
  const password='fixture-password';
  for(const email of ['a@example.org','b@example.org']) cloud.provision(email,password,true);
  cloud.provision('free@example.org',password);
  const server=coachServer({cloud});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  t.after(()=>{server.close();cloud.db.close();});
  const post=(path,body,token)=>fetch('http://127.0.0.1:'+server.address().port+'/'+path,{
    method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify(body)});
  const login=async email=>(await post('login',{email,password})).json();
  assert.equal((await post('profile',{})).status,401);
  const free=await login('free@example.org');
  assert.equal(free.premium,false);
  assert.ok(free.token);
  assert.deepEqual(await (await post('profile',{},free.token)).json(),
    {id:free.id,email:'free@example.org',premium:false});
  for(const path of ['sync','coach']) assert.equal((await post(path,{premium:true},free.token)).status,403);
  cloud.db.prepare('UPDATE accounts SET premium=1 WHERE id=?').run(free.id);
  assert.equal((await (await post('profile',{},free.token)).json()).premium,true);
  assert.equal((await post('sync',{changes:[]},free.token)).status,200);
  const {token}=await login('a@example.org');
  assert.equal((await post('sync',{})).status,401);
  const row={kind:'budgets',a:'2026-10',b:'',time:1,deleted:false,data:{limit_mad:50}};
  const sync=async (key,...changes)=>(await (await post('sync',{changes},key)).json()).records;
  assert.deepEqual(await sync(token,row),[row]);
  assert.deepEqual(await sync((await login('b@example.org')).token),[]);
  assert.deepEqual(await sync((await login('a@example.org')).token),[row]);
  await sync(token,{...row,time:2,data:null,deleted:true});
  assert.equal((await sync(token,row))[0].deleted,true);
  cloud.db.exec('UPDATE accounts SET premium=0');
  assert.equal((await (await post('profile',{},token)).json()).premium,false);
  assert.ok((await login('a@example.org')).token);
  for(const path of ['sync','coach']) assert.equal((await post(path,{},token)).status,403);
  await post('logout',{},token);
  assert.equal((await post('sync',{},token)).status,401);
});


test('registration, simulated upgrade, repeat confirmation and password reset', async t=>{
  const cloud=new Cloud(':memory:');
  const servers=[];
  t.after(()=>{for(const server of servers) server.close(); cloud.db.close();});
  async function start(demoPayments){
    const server=coachServer({cloud,demoPayments});
    servers.push(server);
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
    return (path,body,token)=>fetch('http://127.0.0.1:'+server.address().port+'/'+path,{
      method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify(body)});
  }
  const post=await start(true);
  const normal=await start(false);
  const credentials={email:' Demo@Example.Org ',password:'example-password'};
  const registered=await (await post('register',{...credentials,premium:true})).json();
  assert.equal(registered.premium,false);
  assert.equal((await post('register',credentials)).status,409);
  const {token,id}=registered;
  const payment={amountMad:29,confirm:true,method:'demo-card'};
  assert.equal((await normal('demo-payment',payment,token)).status,404);
  assert.equal((await post('demo-payment',payment)).status,401);
  assert.equal((await post('demo-payment',{...payment,confirm:false},token)).status,400);
  assert.equal((await post('sync',{changes:[]},token)).status,403);
  assert.deepEqual(await (await post('demo-payment',payment,token)).json(),
    {id,premium:true,simulated:true,changed:true});
  assert.equal((await (await post('demo-payment',payment,token)).json()).changed,false);
  assert.equal((await post('sync',{changes:[]},token)).status,200);
  cloud.resetPassword(credentials.email,'new-example-password');
  assert.equal((await post('profile',{},token)).status,401);
  assert.equal((await post('login',credentials)).status,401);
  const next=await (await post('login',{email:'demo@example.org',password:'new-example-password'})).json();
  assert.equal(next.id,id);
  assert.equal(next.premium,true);
});

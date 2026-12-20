import test from 'node:test';
import assert from 'node:assert/strict';
import {coachServer} from './coach.mjs';

test('only premium can submit receipt images, malformed output fails closed',async t=>{
  let calls=0;
  const cloud={authorize:token=>token && {id:'user',premium:Number(token[0])}};
  const row={description:'Café',category:'Alimentation',cents:1200,date:null};
  const receipt={currency:'MAD',totalCents:2400,items:[row,row]};
  const server=coachServer({cloud,key:'mock',send:async (_,options)=>{
    calls++;
    const body=JSON.parse(options.body);
    assert.equal(body.store,false);
    assert.equal(body.text.format.strict,true);
    assert.equal(body.input[0].content[0].type,'input_image');
    return Response.json({status:'completed',output:[{type:'message',content:[
      {type:'output_text',text:JSON.stringify(receipt)}
    ]}]});
  }});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  t.after(()=>server.close());
  const ask=(plan,image='/9j/2Q==')=>fetch('http://127.0.0.1:'+server.address().port+'/receipt',{
    method:'POST',headers:{Authorization:'Bearer '+plan.repeat(64),'Content-Type':'application/json'},
    body:JSON.stringify({image})});
  assert.equal((await ask('0')).status,403);
  assert.equal((await ask('1','bad')).status,400);
  assert.equal(calls,0);
  assert.deepEqual(await (await ask('1')).json(),receipt);
  row.cents=-100;
  assert.equal((await ask('1')).status,502);
});

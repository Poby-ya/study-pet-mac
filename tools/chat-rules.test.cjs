const assert = require('node:assert/strict');
const { test } = require('node:test');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { ref, set, get, update, serverTimestamp } = require('firebase/database');
const fs = require('node:fs');
test('two exclusive seats, 20 daily admissions and private expiring chat delivery', async () => {
  const env = await initializeTestEnvironment({projectId:'demo-study-pet',database:{
    host:'127.0.0.1',port:+(process.env.FIREBASE_DATABASE_EMULATOR_HOST||':19000').split(':').pop(),rules:fs.readFileSync('../firebase-rules.json','utf8')}});
  const room = 'chatclassroom000000001', day = new Date(Date.now() + 9 * 3600000).toISOString().slice(0,10);
  const db = who => env.authenticatedContext(who).database();
  const clock = serverTimestamp;
  const write = async (who, patch) => { try { await update(ref(db(who)),patch); } catch (err) { throw Object.assign(new Error(Object.keys(patch).join(',')+' '+err.message),{code:err.code}); } };
  const admin = patch => env.withSecurityRulesDisabled(c => update(ref(c.database()),patch));
  const people = ['aa','bb','cc','dd','ee','ff'];
  const invite = (host,guest,sid) => write(host,{[`rooms/${room}/chatInvites/${guest}`]:{host,sid,at:clock()}});
  const accept = (host,guest,sid,slot,count) => write(guest,{
    ['chatSlots/'+slot]:{meta:{host,guest,room,sid,start:clock()}},
    chatUse:{sid,slot,day,count,at:clock()},
    [`rooms/${room}/chatInvites/${guest}/slot`]:slot});
  const post = (id, text = '잠깐 쉬자') => write('aa',{['chatSlots/0/mail/aa/'+id]:{text,sid:'a'.repeat(20),at:clock()},
    'chatSlots/0/sent/aa':{id,at:clock()}});
  try {
    await env.clearDatabase();
    await admin({'chatBudget/status':{date:day,closed:false,validUntil:Date.now()+3600000},
      ['rooms/'+room+'/approved']:Object.fromEntries(people.map(who=>[who,true]))});
    const a='a'.repeat(20), b='b'.repeat(20), c='c'.repeat(20), d='d'.repeat(20);
    await assertSucceeds(invite('ee','ff',d));
    await admin({['rooms/'+room+'/chatInvites/ff/at']:Date.now()-31000});
    await assertFails(accept('ee','ff',d,'0',1));
    await assertSucceeds(invite('ee','ff',d));
    await assertSucceeds(write('ff',{['rooms/'+room+'/chatInvites/ff/cancel']:d}));
    await assertFails(accept('ee','ff',d,'0',1));
    await assertSucceeds(invite('aa','bb',a)); await assertSucceeds(accept('aa','bb',a,'0',1));
    await assertSucceeds(invite('aa','dd',d)); await assertFails(accept('aa','dd',d,'1',2));
    await assertSucceeds(invite('cc','ee',b)); await assertSucceeds(accept('cc','ee',b,'1',2));
    await assertFails(get(ref(db('cc'),'chatSlots/0'))); await assertSucceeds(get(ref(db('bb'),'chatSlots/0')));
    await assertSucceeds(invite('dd','ff',c));
    await Promise.all(['0','1','2'].map(slot => assertFails(accept('dd','ff',c,slot,3))));
    await assertFails(post(d, '가'.repeat(81)));
    await assertSucceeds(post(c, '가'.repeat(80))); await assertFails(post(d));
    await assertSucceeds(set(ref(db('bb'),'chatSlots/0/mail/aa/'+c),null));
    await assertSucceeds(write('aa',{'chatSlots/0/closed':a,'chatSlots/0/mail':null}));
    await assertFails(post(d));
    const {cleanChatSlots} = await import('./chat-budget.mjs');
    const endpoint = 'http://'+(process.env.FIREBASE_DATABASE_EMULATOR_HOST||'127.0.0.1:19000');
    // The same silent ETag read and conditional removal as the hourly runner.
    const local = (url, options) => { const u = new URL(url); u.searchParams.set('ns','demo-study-pet'); return fetch(u, options); };
    await admin({'chatSlots/0/meta/start':Date.now()-181000});
    await cleanChatSlots(endpoint, {Authorization:'Bearer owner'}, Date.now(), local);
    await env.withSecurityRulesDisabled(async ctx => {
      const snapshot = await get(ref(ctx.database(),'chatSlots'));
      assert.equal(snapshot.child('0').exists(),false); assert.equal(snapshot.child('1').exists(),true);
    });
    await admin({'chatBudget/status/validUntil':Date.now()-1}); await assertFails(invite('dd','aa',c));
    await admin({'chatBudget/status/validUntil':Date.now()+3600000});
    await admin({'chatUse/count':20});
    await assertFails(accept('dd','ff',c,'0',21));
    await admin({'chatBudget/status/closed':true}); await assertFails(invite('dd','aa',d));
    await admin({'chatSlots/1/meta/start':Date.now()-181000}); await assertFails(get(ref(db('cc'),'chatSlots/1')));
    // Three distinct pairs answer at once, retrying the two seats with the clients' admission algorithm.
    await admin({chatSlots:null,chatUse:null,['rooms/'+room+'/chatInvites']:null,'chatBudget/status/closed':false});
    const pairs = [['aa','bb',a],['cc','dd',b],['ee','ff',c]];
    await Promise.all(pairs.map(([host,guest,sid]) => invite(host,guest,sid)));
    async function reserve([host,guest,sid]) {
      for (let round = 0; round < 2; round++) for (const slot of ['0','1']) {
        const usage = (await get(ref(db(guest),'chatUse'))).val();
        try { await accept(host,guest,sid,slot,(usage?.count ?? 0) + 1); return true; }
        catch (error) { if (error.code !== 'PERMISSION_DENIED') throw error; }
      }
      return false;
    }
    const accepted = await Promise.all(pairs.map(reserve));
    assert.equal(accepted.filter(Boolean).length, 2);
    assert.equal((await get(ref(db('aa'),'chatUse/count'))).val(), 2);
  } finally { await env.cleanup(); }
});

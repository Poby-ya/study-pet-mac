const { test } = require('node:test');
const assert = require('node:assert/strict');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { ref, get, set, update, serverTimestamp } = require('firebase/database');

test('viewing signals belong to the signed-in room member and are independent across devices', async () => {
  const room = 'viewingtest000000001';
  const env = await initializeTestEnvironment({ projectId:'demo-study-pet', database:{
    rules:require('node:fs').readFileSync(require('node:path').join(__dirname,'../firebase-rules.json'),'utf8'),
  }});
  try {
    await env.withSecurityRulesDisabled(async context => {
      await update(ref(context.database()),{
        ['rooms/'+room+'/approved/pc']:true,
        ['rooms/'+room+'/approved/friend']:true,
        'deviceAccounts/phone':{account:'pc'},
      });
    });
    const pc = env.authenticatedContext('pc').database(), phone = env.authenticatedContext('phone').database();
    const friend = env.authenticatedContext('friend').database(), outsider = env.authenticatedContext('outsider').database();
    const path = 'rooms/'+room+'/viewing/pc/';
    const pcSignal = path+'pc/desktop', phoneSignal = path+'phone/'+'a'.repeat(32);
    await assertSucceeds(set(ref(pc,pcSignal),serverTimestamp()));
    await assertSucceeds(set(ref(phone,phoneSignal),serverTimestamp()));
    await assertFails(set(ref(pc,pcSignal),1));
    await assertFails(set(ref(pc,path+'pc/invalid'),serverTimestamp()));
    await assertFails(set(ref(friend,pcSignal),serverTimestamp()));
    await assertFails(set(ref(phone,pcSignal),null));
    await assertFails(set(ref(outsider,'rooms/'+room+'/viewing/outsider/outsider/desktop'),serverTimestamp()));
    await assertFails(get(ref(outsider,pcSignal)));
    await assertSucceeds(set(ref(phone,phoneSignal),null));
    assert.equal((await assertSucceeds(get(ref(friend,pcSignal)))).exists(),true);
    assert.equal((await assertSucceeds(get(ref(friend,phoneSignal)))).exists(),false);
    await env.withSecurityRulesDisabled(context => set(ref(context.database(),'rooms/'+room+'/approved/pc'),null));
    await assertFails(set(ref(pc,pcSignal),serverTimestamp()));
    await assertSucceeds(set(ref(pc,pcSignal),null));
  } finally { await env.cleanup(); }
});
const fs = require('node:fs');

test('multi-room access, shared presence, private approvals and owner boundaries', async () => {
  const env = await initializeTestEnvironment({ projectId: 'demo-study-pet', database: {
    host: '127.0.0.1', port:+(process.env.FIREBASE_DATABASE_EMULATOR_HOST||':19000').split(':').pop(), rules: fs.readFileSync('../firebase-rules.json', 'utf8') } });
  const db = uid => env.authenticatedContext(uid).database();
  const host = db('host'), guest = db('guest'), other = db('other'), outsider = db('outsider');
  const first = 'firstroom0000000001', second = 'secondroom000000001', foreign = 'foreignroom00000001';
  const create = (uid, room, name, sit = false) => ({
    [`rooms/${room}/owner`]: uid, [`rooms/${room}/name`]: name,
    [`rooms/${room}/approved/${uid}`]: true, [`owned/${uid}/${room}`]: serverTimestamp(), [`access/${uid}/${room}`]: true,
    ...(sit ? { [`seats/${uid}`]: room } : {})
  });
  try {
    await env.clearDatabase();
    await assertSucceeds(update(ref(host), create('host', first, '첫 방', true)));
    await assertSucceeds(update(ref(host), create('host', second, '2반')));
    await assertSucceeds(update(ref(other), create('other', foreign, '다른 방', true)));
    await assertFails(get(ref(outsider, `rooms/${first}`)));
    await assertFails(set(ref(guest, `rooms/${first}/name`), '무단 변경'));
    await assertSucceeds(set(ref(guest, `requests/${first}/guest`), {
      name: '친구', realName: '테스트 이름', referrer: '방장', look: 'boy', at: serverTimestamp()
    }));
    const approve = {
      [`rooms/${first}/approved/guest`]: true, [`rooms/${first}/names/guest`]: '친구',
      'seats/guest': first, [`access/guest/${first}`]: true, [`requests/${first}/guest`]: null
    };
    await assertFails(update(ref(host), { ...approve, [`rooms/${first}/names/guest`]: '가'.repeat(13) }));
    assert.equal((await get(ref(guest, `requests/${first}/guest`))).exists(), true);
    assert.equal((await get(ref(guest, 'seats/guest'))).exists(), false);
    await assertSucceeds(update(ref(host), approve));
    assert.equal((await get(ref(guest, `requests/${first}/guest`))).exists(), false);
    await assertFails(get(ref(guest, `rooms/${second}`)));
    const grant = { [`rooms/${second}/approved/guest`]: true, [`rooms/${second}/names/guest`]: '친구', [`access/guest/${second}`]: true };
    await assertFails(update(ref(host), { ...grant, [`rooms/${second}/name`]: '가'.repeat(21) }));
    assert.equal((await get(ref(guest, `access/guest/${second}`))).exists(), false);
    await assertSucceeds(update(ref(host), grant));
    assert.deepEqual((await get(ref(guest, 'access/guest'))).val(), { [first]: true, [second]: true });
    await assertSucceeds(get(ref(guest, `rooms/${first}`)));
    await assertSucceeds(get(ref(guest, `rooms/${second}`)));
    const status = { name: '친구', look: 'girl', style: 'g213402', state: 'studying', subject: '수학', minutes: 3, updated: serverTimestamp() };
    await assertSucceeds(update(ref(guest), { [`rooms/${first}/members/guest`]: status, [`rooms/${second}/members/guest`]: status }));
    assert.equal((await get(ref(host, `rooms/${first}/members/guest/minutes`))).val(), 3);
    await assertSucceeds(set(ref(guest, `rooms/${first}/wardrobe/guest`), '1323133'));
    await assertFails(set(ref(guest, `rooms/${first}/wardrobe/host`), '1323133'));
    await assertFails(set(ref(guest, `rooms/${first}/wardrobe/guest`), '9999999'));
    const custom={version:1,slots:{hat:{enabled:true,value:12},documentSticker:{enabled:false,value:4},deskStickers:{enabled:true,value:1}}};
    const customPath='rooms/'+first+'/customization/guest';
    await assertSucceeds(set(ref(guest,customPath),custom));
    await assertFails(set(ref(outsider,customPath),custom));
    await assertFails(set(ref(host,customPath),custom));
    const designs = require('../Shared/customization.json').slots;
    const highest = key => Math.max(...designs.find(s=>s.key===key).variants.map(v=>v.id));
    await assertFails(set(ref(guest,customPath+'/slots/hat/value'),highest('hat')+1));
    await assertSucceeds(set(ref(guest,customPath+'/slots/hat/value'),highest('hat')));
    await assertFails(set(ref(guest,customPath+'/slots/hat/value'),1.5));
    await assertFails(set(ref(guest,customPath+'/slots/hat/enabled'),'yes'));
    await assertFails(set(ref(guest,customPath+'/slots/floor'),{enabled:true,value:1}));
    await assertFails(set(ref(guest,customPath+'/slots/hat/locked'),true));
    await assertFails(set(ref(guest,customPath+'/version'),2));
    for (const key of ['desk', 'cup']) {
        await assertSucceeds(set(ref(guest,customPath+'/slots/'+key),{enabled:true,value:highest(key)}));
        await assertFails(set(ref(guest,customPath+'/slots/'+key),{enabled:true,value:highest(key)+1}));
    }
    assert.equal((await get(ref(host,customPath+'/slots/hat/value'))).val(),highest('hat'));

    await assertSucceeds(set(ref(guest, `rooms/${first}/versions/guest`), '0.5.1'));
    await assertFails(set(ref(guest, `rooms/${first}/versions/host`), '0.5.1'));
    await assertFails(set(ref(outsider, `rooms/${first}/versions/outsider`), '0.5.1'));
    await assertFails(set(ref(guest, `rooms/${first}/versions/guest`), 'https://example.com'));
    await assertFails(set(ref(guest, `rooms/${first}/versions/guest`), '1'.repeat(40) + '.0.0'));

    // Gifts are private and all-or-nothing. Linked devices must use the latest purchase revision.
    const box = 'a'.repeat(20);
    const gift = (key, to='host', from='guest') => ({
      [`giftBoxes/${from}/sent/${to}/${key}`]:box,
      [`giftBoxes/${to}/received/${key}`]:{from,room:first,name:status.name,box}
    });
    const revision = 'giftBoxes/guest/revision';
    const pair = {...gift('top1'),...gift('hat50'),[revision]:1};
    await assertFails(update(ref(outsider),pair));
    await assertFails(update(ref(host),pair));
    await assertFails(update(ref(guest),{...gift('top1','guest'),[revision]:1}));
    await assertFails(update(ref(guest),{...gift('top1','outsider'),[revision]:1}));
    await assertFails(update(ref(guest),{...gift('top999'),[revision]:1}));
    await assertFails(set(ref(guest,'giftBoxes/host/received/top1'),pair['giftBoxes/host/received/top1']));
    await assertFails(set(ref(guest,'giftBoxes/guest/sent/host/top1'),box));
    await assertFails(update(ref(guest),gift('top1')));
    await assertSucceeds(update(ref(guest),pair));
    await assertFails(update(ref(guest),{...gift('top2'),[revision]:1}));
    await assertFails(update(ref(guest),{...pair,[revision]:2}));
    await assertFails(get(ref(guest,'giftBoxes/host')));
    await assertFails(get(ref(host,'giftBoxes/guest')));
    await assertFails(set(ref(guest,'giftBoxes/guest/sent/host/top1'),null));
    await assertSucceeds(set(ref(host,'giftBoxes/host/owned/shoes1'),true));
    for (const k of ['pet_hat58','pet_rug8','pet_terrace5','view18','outer12','charm8','corner3','garden1','fx9'])
        await assertSucceeds(set(ref(host,'giftBoxes/host/owned/'+k),true));
    for (const k of ['pet_hat59','pet_rug9','view19','hair9','desk7','fx10'])
        await assertFails(set(ref(host,'giftBoxes/host/owned/'+k),true));
    await assertFails(update(ref(guest),{...gift('top2'),...gift('shoes1'),[revision]:2}));
    assert.deepEqual((await get(ref(guest,'giftBoxes/guest/sent/host'))).val(),{top1:box,hat50:box});
    assert.equal((await get(ref(host,'giftBoxes/host/received/top1'))).val().name,status.name);
    await assertFails(set(ref(guest,revision),null));
    await env.withSecurityRulesDisabled(context => set(ref(context.database(),'deviceAccounts/guestPhone'),{account:'guest'}));
    const phone = db('guestPhone');
    await assertSucceeds(get(ref(phone,'giftBoxes/guest')));
    const racing = await Promise.allSettled([guest,phone].map((device,i)=>update(ref(device),{...gift('hat'+(i+1)),[revision]:2})));
    assert.equal(racing.filter(r=>r.status==='fulfilled').length,1);
    assert.equal((await get(ref(guest,revision))).val(),2);
    const classroom = 'rooms/'+first+'/classrooms/guest';
    const bg = {scene:18,frame:3,...Object.fromEntries(designs.filter(s=>s.group==='classroom').map(s=>[s.key,highest(s.key)]))};
    await assertSucceeds(set(ref(guest,classroom),bg));
    await assertFails(set(ref(host,classroom),bg));
    await assertFails(set(ref(guest,classroom+'/scene'),19));
    await assertFails(set(ref(guest,classroom+'/theme'),highest('theme')+1));
    await assertFails(set(ref(guest,classroom+'/locks'),true));
    await assertFails(get(ref(outsider,classroom)));
    // v0.16: how I feel today, a number beside the members, and the new clothes.
    const feelingPath = `rooms/${first}/feelings/guest`, feelings = require('../Shared/customization.json').feelings;
    await assertSucceeds(set(ref(guest, feelingPath), Math.max(...feelings.map(f => f.id))));
    assert.ok((await get(ref(host, feelingPath))).val() > 0);
    for (const bad of [0, 1.5, 61, '신나요']) await assertFails(set(ref(guest, feelingPath), bad));
    await assertFails(set(ref(host, feelingPath), 1));
    await assertFails(set(ref(outsider, `rooms/${first}/feelings/outsider`), 1));
    await assertFails(get(ref(outsider, feelingPath)));
    await assertFails(set(ref(guest, `rooms/${first}/members/guest`), { ...status, feeling: 1 }));
    await assertSucceeds(set(ref(guest, feelingPath), null));
    for (const key of ['bottom', 'bottomDye', 'shoes', 'aura', 'bubble', 'fabric']) {
        await assertSucceeds(set(ref(guest,customPath+'/slots/'+key),{enabled:true,value:highest(key)}));
        await assertFails(set(ref(guest,customPath+'/slots/'+key),{enabled:true,value:61}));
    }

    // Desk pets (v0.9): mine only, what this version draws, never fed in the future; turning it off deletes it.
    const petPath = `rooms/${first}/pets/guest`, nowSec = Math.floor(Date.now() / 1000);
    const pet = { v: 1, kind: 1, design: 2, name: '뽀삐', fedAt: nowSec - 60, wear: { hat: 3, neck: 1, bed: 0, bowl: 2 }, desk: { hat: 0, neck: 1, bed: 0, bowl: 0 } };
    await assertSucceeds(set(ref(guest, petPath), pet));
    await assertFails(set(ref(host, petPath), pet));
    await assertFails(set(ref(outsider, `rooms/${first}/pets/outsider`), pet));
    await assertFails(set(ref(guest, petPath), { ...pet, name: '아주아주긴이름이에요' }));
    await assertFails(set(ref(guest, petPath), { ...pet, fedAt: nowSec + 3600 }));
    await assertFails(set(ref(guest, petPath), { ...pet, wear: { ...pet.wear, cape: 1 } }));
    await assertSucceeds(set(ref(guest, petPath), { ...pet, wear: { ...pet.wear, house: 3 } })); // v0.10: a house, up close only
    await assertFails(set(ref(guest, petPath), { ...pet, desk: { ...pet.desk, house: 3 } }));
    await assertFails(set(ref(guest, petPath), { ...pet, wear: { ...pet.wear, house: 100 } }));
    await assertFails(set(ref(guest, petPath), { ...pet, v: 2 }));
    await assertFails(set(ref(guest, petPath), { ...pet, kind: 1.5 }));
    await assertSucceeds(set(ref(guest, petPath), { v: 1, kind: 0, design: 0, name: '', fedAt: nowSec, wear: { hat: 0, neck: 0, bed: 0, bowl: 0 } })); // the desk outfit is optional
    assert.equal((await get(ref(host, petPath + '/kind'))).val(), 0);
    await assertSucceeds(set(ref(guest, petPath), null));
    await assertFails(set(ref(outsider, 'releaseChannel/stable'), 'v9.0.0'));
    await assertSucceeds(get(ref(env.unauthenticatedContext().database(), 'releaseChannel/stable')));
    const channelRule = JSON.parse(fs.readFileSync('../firebase-rules.json', 'utf8')).rules.releaseChannel.stable['.write'];
    const publisherUid = channelRule.match(/auth.uid == '([^']+)'/)[1];
    const publisher = db(publisherUid);
    await assertSucceeds(set(ref(publisher, 'releaseChannel/stable'), 'v0.5.0'));
    await assertFails(set(ref(publisher, 'releaseChannel/stable'), 'not-a-version'));
    await assertFails(get(ref(publisher, `rooms/${first}`)));

    assert.equal((await get(ref(host, `rooms/${second}/members/guest/minutes`))).val(), 3);
    await assertSucceeds(update(ref(host), { [`rooms/${first}/members/host`]: { ...status, name: '방장' }, [`rooms/${second}/members/host`]: { ...status, name: '방장' } }));
    await assertFails(update(ref(other), { [`rooms/${foreign}/approved/guest`]: true, [`access/guest/${foreign}`]: true }));
    await assertFails(set(ref(guest, 'seats/guest'), second));
    await assertFails(set(ref(guest, `access/guest/${foreign}`), true));
    await assertFails(get(ref(outsider, 'access/guest')));
    await assertFails(set(ref(host, `rooms/${first}/approved/host`), null));
    await assertFails(set(ref(guest, `rooms/${second}/members/host`), status));
    // The desk (drink + 10 for a laptop): my own, a small number, and never as part of members/.
    await assertSucceeds(set(ref(guest, `rooms/${first}/desks/guest`), 15));
    assert.equal((await get(ref(host, `rooms/${first}/desks/guest`))).val(), 15);
    await assertFails(set(ref(guest, `rooms/${first}/desks/host`), 1));
    await assertFails(set(ref(guest, `rooms/${first}/desks/guest`), 'beer'));
    await assertFails(set(ref(guest, `rooms/${first}/desks/guest`), 100));
    await assertFails(set(ref(outsider, `rooms/${first}/desks/outsider`), 1));
    await assertFails(set(ref(guest, `rooms/${first}/members/guest`), { ...status, desk: 1 }));
    const poke = { from: 'guest', name: '친구', look: 'girl', message: '같이 공부하자 !', at: serverTimestamp() };
    await assertSucceeds(set(ref(guest, `rooms/${second}/pokes/host`), poke));
    const device = 'deaf001234567890', receipt = `giftBoxes/guest/deliveries/${device}`, target = `rooms/${second}/pokes/host`;
    const delivery = (kind,total) => ({...poke,paid:{kind,device,total}});
    await assertFails(set(ref(guest,target),delivery('c1',50)));
    await assertSucceeds(update(ref(guest),{[target]:delivery('c1',50),[receipt]:50}));
    await assertFails(update(ref(guest),{[target]:delivery('c1',50),[receipt]:50}));
    await assertFails(update(ref(guest),{[target]:delivery('f5',60),[receipt]:60}));
    await assertFails(update(ref(guest),{[`rooms/${second}/pokes/outsider`]:delivery('f3',60),[receipt]:60}));
    assert.equal((await get(ref(guest,receipt))).val(),50);
    await assertSucceeds(update(ref(guest),{[target]:delivery('f4',60),[receipt]:60}));
    await assertFails(set(ref(host,receipt),70));
    await assertFails(set(ref(guest, `rooms/${second}/pokes/outsider`), poke));
    await assertFails(set(ref(guest, `rooms/${second}/pokes/host`), null));
    await assertSucceeds(set(ref(host, `rooms/${second}/pokes/host`), null));
    // Notes: each its own entry from me to someone in the room, never overwritten; the receiver or the sender takes it away.
    const note = { from: 'guest', name: '친구', look: 'girl', style: 'g213402', message: '쪽지: 내일 봐 !', at: serverTimestamp() };
    const notes = `rooms/${first}/notes/host/`;
    await assertSucceeds(set(ref(guest, notes + 'note000000000000001'), note));
    await assertSucceeds(set(ref(guest, notes + 'note000000000000002'), note));
    await assertFails(set(ref(guest, notes + 'note000000000000001'), note));
    await assertFails(set(ref(guest, notes + 'note000000000000003'), { ...note, from: 'host' }));
    await assertFails(set(ref(guest, `rooms/${first}/notes/outsider/note000000000000003`), note));
    await assertFails(set(ref(outsider, notes + 'note000000000000003'), { ...note, from: 'outsider' }));
    await assertFails(set(ref(guest, notes + 'note000000000000003'), { ...note, message: '가'.repeat(21) }));
    await assertFails(set(ref(guest, notes + 'NOTE!'), note));
    await assertFails(set(ref(guest, notes + 'note000000000000003'), { ...note, extra: 1 }));
    assert.equal(Object.keys((await get(ref(host, `rooms/${first}/notes/host`))).val()).length, 2);
    await assertFails(set(ref(other, notes + 'note000000000000001'), null));
    await assertSucceeds(set(ref(host, notes + 'note000000000000001'), null));
    await assertSucceeds(set(ref(guest, notes + 'note000000000000002'), null));
    // The owner's record (v0.7.7): any member adds what they sent, as themselves, at the server's time; only the owner reads or deletes.
    const line = { from: 'guest', name: '친구', to: 'host', toName: '방장', message: '쪽지: 내일 봐 !', typed: true, at: serverTimestamp() };
    const logs = `roomLogs/${first}/`;
    await assertSucceeds(set(ref(guest, logs + 'line000000000000001'), line));
    await assertSucceeds(set(ref(host, logs + 'line000000000000002'), { ...line, from: 'host', name: '방장', to: 'guest', toName: '친구', typed: false }));
    await assertFails(set(ref(guest, logs + 'line000000000000001'), line));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, from: 'host' }));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, at: 1000 }));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, to: 'outsider' }));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, message: '가'.repeat(21) }));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, typed: 'yes' }));
    await assertFails(set(ref(guest, logs + 'line000000000000003'), { ...line, extra: 1 }));
    await assertFails(set(ref(guest, logs + 'NOTE!'), line));
    await assertFails(set(ref(outsider, logs + 'line000000000000003'), { ...line, from: 'outsider' }));
    await assertFails(set(ref(other, logs + 'line000000000000003'), { ...line, from: 'other' })); // another room's owner, not in this one
    await assertFails(get(ref(guest, `roomLogs/${first}`)));
    await assertFails(get(ref(outsider, `roomLogs/${first}`)));
    await assertFails(get(ref(other, `roomLogs/${first}`)));
    assert.equal(Object.keys((await get(ref(host, `roomLogs/${first}`))).val()).length, 2);
    await assertFails(set(ref(guest, logs + 'line000000000000001'), null));
    await assertSucceeds(update(ref(host), { [logs + 'line000000000000001']: null, [logs + 'line000000000000002']: null }));
    // The room's D-day: the owner's, in the board's own "name|yyyy-MM-dd".
    await assertSucceeds(set(ref(host, `rooms/${first}/dday`), '기말|2026-12-23'));
    assert.equal((await get(ref(guest, `rooms/${first}/dday`))).val(), '기말|2026-12-23');
    await assertFails(set(ref(guest, `rooms/${first}/dday`), '기말|2026-12-23'));
    await assertFails(set(ref(host, `rooms/${first}/dday`), '기말 12/23'));
    await assertFails(set(ref(host, `rooms/${first}/dday`), '아주아주긴이름입니다|2026-12-23'));
    await assertSucceeds(set(ref(host, `rooms/${first}/dday`), null));
    await assertFails(set(ref(guest, `rooms/${first}/entry`), second));
    await assertFails(set(ref(host, `rooms/${first}/entry`), foreign));
    await assertSucceeds(set(ref(host, `rooms/${first}/entry`), second));
    await assertSucceeds(set(ref(host, `rooms/${first}/name`), '이름 바꾼 첫 방'));
    const seatPath = 'seats/guest';
    await assertFails(get(ref(other, seatPath)));
    await assertFails(get(ref(host, 'seats/other')));
    await assertFails(get(ref(host, 'seats')));
    const removalOf = room => ({ [`rooms/${room}/approved/guest`]: null, [`rooms/${room}/names/guest`]: null,
      [`rooms/${room}/members/guest`]: null, [`access/guest/${room}`]: null });
    const removeFromRoom = async (room, keep) => {
      const seat = (await assertSucceeds(get(ref(host, seatPath)))).val();
      const removal = removalOf(room);
      if (seat === room) removal[seatPath] = keep;
      await assertSucceeds(update(ref(host), removal));
    };
    await removeFromRoom(second, first);
    await assertFails(get(ref(guest, `rooms/${second}`)));
    await assertFails(set(ref(guest, `rooms/${second}/members/guest`), status));
    await assertSucceeds(get(ref(guest, `rooms/${first}`)));
    assert.equal((await get(ref(guest, seatPath))).val(), first);
    assert.deepEqual((await get(ref(guest, 'access/guest'))).val(), { [first]: true });

    await assertSucceeds(update(ref(host), grant));
    await assertSucceeds(set(ref(guest, `rooms/${second}/members/guest`), status));
    await removeFromRoom(first, second);
    await assertFails(get(ref(guest, `rooms/${first}`)));
    // A removal prepared before the seat moved must not leave it pointing at a revoked room.
    await assertFails(update(ref(host), removalOf(second)));
    assert.equal((await get(ref(host, `rooms/${first}/members/guest`))).exists(), false);
    assert.equal((await get(ref(guest, `rooms/${second}/members/guest/minutes`))).val(), 3);
    assert.equal((await get(ref(guest, seatPath))).val(), second);
    assert.deepEqual((await get(ref(guest, 'access/guest'))).val(), { [second]: true });
    await assertFails(set(ref(outsider, `requests/${first}/guest`), { name: '사칭' }));
  } finally { await env.cleanup(); }
});

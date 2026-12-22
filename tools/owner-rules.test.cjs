// 방장 권한과 기기 연결 해제: 화면이 아니라 서버 규칙이 막는지 봅니다. (화면 쪽은 Sources/OwnerSelfTest.cs)
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { ref, get, set, update, serverTimestamp } = require('firebase/database');
const fs = require('node:fs');

const mine = 'ownedroom0000000001', theirs = 'otherroom0000000001', entry = 'logentry00000000001';
test('only the account that owns a room reads its messages and requests, whatever the nickname, and loses it with the link', async () => {
  const env = await initializeTestEnvironment({ projectId: 'demo-study-pet', database: { host: '127.0.0.1', port: +(process.env.FIREBASE_DATABASE_EMULATOR_HOST || ':19000').split(':').pop(), rules: fs.readFileSync('../firebase-rules.json', 'utf8') } });
  const db = uid => env.authenticatedContext(uid).database();
  const pc = db('own-pc'), phone = db('own-phone'), waiting = db('own-waiting'), host = db('own-host'), same = db('own-same');
  try {
    await env.clearDatabase();
    const line = { from: 'own-same', name: '민지', to: 'own-pc', toName: '민지', message: '쪽지: 가상', typed: true, at: 1 };
    await env.withSecurityRulesDisabled(c => update(ref(c.database()), {
      'deviceAccounts/own-phone': { account: 'own-pc', pair: 'OWNPAIR234' },
      'pairings/WAIT234567': { issuer: 'own-pc', account: 'own-pc', created: Date.now(), candidate: 'own-waiting' },
      [`rooms/${mine}`]: { owner: 'own-pc', name: '내 방', approved: { 'own-pc': true, 'own-same': true }, names: { 'own-pc': '민지', 'own-same': '민지' } },
      [`rooms/${theirs}`]: { owner: 'own-host', name: '남의 방', approved: { 'own-host': true, 'own-pc': true } },
      [`owned/own-pc/${mine}`]: 1, [`owned/own-host/${theirs}`]: 1, 'seats/own-same': mine,
      [`roomLogs/${mine}/${entry}`]: line, [`roomLogs/${theirs}/${entry}`]: line,
      [`requests/${mine}/own-new`]: { name: '새 친구', realName: '가상', referrer: '가상', look: 'boy', at: 1 },
      'users/own-pc': { schema: 1, revision: 1 },
    }));
    // The owner's account on either device: its own room, and nothing of the room it only sits in.
    for (const me of [pc, phone]) {
      assert.equal((await get(ref(me, `roomLogs/${mine}`))).size, 1);
      await assertSucceeds(get(ref(me, `requests/${mine}`)));
      await assertSucceeds(get(ref(me, 'owned/own-pc')));
      await assertFails(get(ref(me, `roomLogs/${theirs}`)));
      await assertFails(get(ref(me, `requests/${theirs}`)));
      await assertFails(set(ref(me, `rooms/${theirs}/name`), '바꿈'));
      await assertFails(update(ref(me), { [`rooms/${theirs}/approved/own-new`]: true, [`access/own-new/${theirs}`]: true }));
    }
    // A member of the same nickname, another room's owner, and a device still waiting for approval.
    for (const them of [same, host, waiting]) {
      await assertFails(get(ref(them, `roomLogs/${mine}`)));
      await assertFails(get(ref(them, `roomLogs/${mine}/${entry}`)));
      await assertFails(get(ref(them, `requests/${mine}`)));
      await assertFails(get(ref(them, 'owned/own-pc')));
      await assertFails(set(ref(them, `rooms/${mine}/name`), '바꿈'));
      await assertFails(set(ref(them, `rooms/${mine}/owner`), 'own-same'));
      await assertFails(update(ref(them), { [`rooms/${mine}/approved/own-same`]: null }));
      await assertFails(set(ref(them, `roomLogs/${mine}/${entry}`), null));
    }
    // Two devices approve the same request at the same moment: the first decides, the second is refused and changes nothing.
    const approve = me => update(ref(me), { [`rooms/${mine}/approved/own-new`]: true, [`rooms/${mine}/names/own-new`]: '새 친구', [`access/own-new/${mine}`]: true, 'seats/own-new': mine, [`requests/${mine}/own-new`]: null });
    const both = await Promise.allSettled([approve(pc), approve(phone)]);
    assert.equal(both.filter(r => r.status === 'fulfilled').length, 1);
    // Turned down on one device, approved a moment later on the other from its old list: still turned down.
    await assertSucceeds(set(ref(db('own-late'), `requests/${mine}/own-late`), { name: '늦은 친구', realName: '가상', referrer: '가상', look: 'girl', at: serverTimestamp() }));
    await assertSucceeds(set(ref(phone, `requests/${mine}/own-late`), null));
    await assertFails(update(ref(pc), { [`rooms/${mine}/approved/own-late`]: true, [`rooms/${mine}/names/own-late`]: '늦은 친구', [`access/own-late/${mine}`]: true, 'seats/own-late': mine, [`requests/${mine}/own-late`]: null }));
    assert.equal((await get(ref(pc, `rooms/${mine}/approved/own-late`))).exists(), false);
    assert.equal((await get(ref(pc, `requests/${mine}`))).exists(), false);
    // A move in one write: in at the new room, out of the old one, index and seat with it.
    const second = 'ownedroom0000000002';
    await assertSucceeds(update(ref(phone), { [`rooms/${second}/owner`]: 'own-pc', [`rooms/${second}/approved/own-pc`]: true, [`rooms/${second}/name`]: '둘째 방', [`owned/own-pc/${second}`]: serverTimestamp(), [`access/own-pc/${second}`]: true }));
    await assertSucceeds(update(ref(phone), { [`rooms/${second}/approved/own-new`]: true, [`rooms/${second}/names/own-new`]: '새 친구', [`access/own-new/${second}`]: true, 'seats/own-new': second,
      [`rooms/${mine}/approved/own-new`]: null, [`rooms/${mine}/names/own-new`]: null, [`rooms/${mine}/members/own-new`]: null, [`access/own-new/${mine}`]: null }));
    await assertFails(get(ref(db('own-new'), `rooms/${mine}`)));
    await assertSucceeds(get(ref(db('own-new'), `rooms/${second}`)));
    // The list of devices is the account's own business; each device writes only its own line.
    const here = { kind: 'Android', seen: serverTimestamp() };
    await assertSucceeds(set(ref(phone, 'accountDevices/own-pc/own-phone'), here));
    await assertSucceeds(set(ref(pc, 'accountDevices/own-pc/own-pc'), { ...here, kind: 'Windows' }));
    await assertFails(set(ref(pc, 'accountDevices/own-pc/own-phone'), here));
    await assertFails(set(ref(waiting, 'accountDevices/own-pc/own-waiting'), here));
    await assertFails(set(ref(phone, 'accountDevices/own-pc/own-phone'), { ...here, name: '몰래' }));
    await assertFails(get(ref(same, 'accountDevices/own-pc')));
    assert.equal((await get(ref(pc, 'accountDevices/own-pc'))).size, 2);
    // Unlinked: a stranger can't do it, the account can, and the phone is then nobody here.
    await assertFails(set(ref(same, 'deviceAccounts/own-phone'), null));
    await assertSucceeds(update(ref(pc), { 'deviceAccounts/own-phone': null, 'accountDevices/own-pc/own-phone': null }));
    for (const path of [`roomLogs/${mine}`, `requests/${mine}`, `rooms/${mine}`, 'owned/own-pc', 'users/own-pc', 'accountDevices/own-pc']) await assertFails(get(ref(phone, path)));
    await assertFails(update(ref(phone), { [`rooms/${mine}/approved/own-same`]: null }));
    await assertFails(set(ref(phone, 'users/own-pc'), { schema: 1, revision: 2 }));
    assert.equal((await get(ref(phone, 'deviceAccounts/own-phone'))).exists(), false);
    // It may ask again with a new code, and is let in only when approved.
    await assertSucceeds(set(ref(pc, 'pairings/AGAIN23456'), { issuer: 'own-pc', account: 'own-pc', created: serverTimestamp() }));
    await assertSucceeds(set(ref(phone, 'pairings/AGAIN23456/candidate'), 'own-phone'));
    await assertFails(get(ref(phone, `roomLogs/${mine}`)));
    await assertSucceeds(update(ref(pc), { 'deviceAccounts/own-phone': { account: 'own-pc', pair: 'AGAIN23456' }, 'pairings/AGAIN23456/accepted': true }));
    await assertSucceeds(get(ref(phone, `roomLogs/${mine}`)));
  } finally { await env.cleanup(); }
});

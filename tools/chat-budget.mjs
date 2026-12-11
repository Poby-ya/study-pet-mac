import { pathToFileURL } from 'node:url';

const hour = 3_600_000, day = 24 * hour;
const koreaDay = t => new Date(t + 9 * hour).toISOString().slice(0, 10);
const billingMonth = t => new Intl.DateTimeFormat('en-US', {
  timeZone: 'America/Los_Angeles', year: 'numeric', month: '2-digit'
}).format(t);

// Called by the scheduled runner. The two apps only read the resulting status on demand.
export function decideBudget({ now, usage, limit, observed, previousDays, previous }) {
  if (![now, observed, usage, limit, ...previousDays].every(Number.isFinite) ||
      previousDays.length !== 7 || previousDays.some(n => n < 0) || usage < 0 || limit <= 0 ||
      observed > now || now - observed >= 3 * hour || billingMonth(now) !== billingMonth(observed))
    throw new Error('Incomplete or stale usage sample');
  const [month, year] = billingMonth(observed).split('/').map(Number);
  const monthEnd = Date.UTC(year, month, 1, 8); // conservative by one hour during Pacific daylight saving time
  const average = xs => xs.reduce((total, n) => total + n, 0) / xs.length;
  const perDay = Math.max(average(previousDays.slice(-3)), average(previousDays));
  const projected = Math.ceil(usage + perDay * (monthEnd - observed) / day);
  const date = koreaDay(now);
  const closed = Math.max(usage, projected) >= 0.8 * limit || (previous?.date === date && previous.closed === true);
  const validUntil = Math.min(observed + 3 * hour, Date.parse(date + 'T00:00:00+09:00') + day);
  return { date, closed, checkedAt: now, validUntil, usage, projected, limit };
}

// Compare the slot's ETag so a new conversation taking this seat is never removed.
// The silent read requests only its ETag. No chat text goes to the runner.
export async function cleanChatSlots(database, headers, now, request = fetch) {
  for (const seat of ['0', '1']) {
    const url = new URL('/chatSlots/' + seat + '.json', database);
    const tag = await request(url + '?print=silent', {headers: {...headers, 'X-Firebase-ETag':'true'}});
    if (!tag.ok || !tag.headers.get('etag')) throw new Error('Unable to read chat seat version');
    const version = tag.headers.get('etag');
    if (version === 'null_etag') continue;
    const meta = await request(new URL('/chatSlots/' + seat + '/meta/start.json', database), {headers});
    if (!meta.ok) throw new Error('Unable to check chat expiry');
    const start = await meta.json();
    if (typeof start !== 'number' || start + 180000 > now) continue;
    const removed = await request(url, {method:'DELETE', headers:{...headers,'if-match':version}});
    if (!removed.ok && removed.status !== 412) throw new Error('Unable to clear expired chat HTTP ' + removed.status);
    await removed.body?.cancel();
  }
}

export function isNoteCopy(message) {
  return typeof message === 'string' && (message.includes('쪽지: ') || message.startsWith('반응: ') ||
    ['오늘도 수고했어 !','내일은 같이 하자 !','먼저 갈게, 파이팅 !','기다리고 있을게 !','내일 봐 !'].some(text => message.includes(text)));
}

async function cleanNotes(database, headers, now) {
  async function get(path, query = {}) {
    const url = new URL(path + '.json', database); url.search = new URLSearchParams(query);
    const response = await fetch(url, {headers});
    if (!response.ok) throw new Error('Note retention lookup HTTP ' + response.status);
    return await response.json();
  }
  const cutoff = now - 7 * day;
  const mark = await get('/chatMaintenance/notesThrough');
  if (typeof mark === 'number' && cutoff - mark < day) return;
  async function sweep(path, copy) {
    const query = {orderBy: JSON.stringify('at'), endAt: String(cutoff)};
    if (copy && typeof mark === 'number') query.startAt = String(mark);
    const entries = await get(path, query);
    for (const [id, row] of Object.entries(entries ?? {})) {
      if (typeof row?.at !== 'number' || row.at > cutoff || (copy && !isNoteCopy(row.message))) continue;
      const url = new URL(path + '/' + encodeURIComponent(id) + '.json', database);
      const current = await fetch(url,{headers:{...headers,'X-Firebase-ETag':'true'}});
      if (!current.ok || !current.headers.get('etag')) throw new Error('Cannot check note version');
      const item = await current.json();
      if (!item || item.at !== row.at || (copy && !isNoteCopy(item.message))) continue;
      const remove = await fetch(url,{method:'DELETE',headers:{...headers,'if-match':current.headers.get('etag')}});
      if (!remove.ok && remove.status !== 412) throw new Error('Cannot remove expired note');
      await remove.body?.cancel();
    }
  }
  for (const room of Object.keys(await get('/rooms', {shallow:'true'}) ?? {})) {
    const path = '/rooms/' + encodeURIComponent(room) + '/notes';
    for (const uid of Object.keys(await get(path, {shallow:'true'}) ?? {})) await sweep(path + '/' + encodeURIComponent(uid), false);
    await sweep('/roomLogs/' + encodeURIComponent(room), true);
  }
  const res = await fetch(new URL('/chatMaintenance/notesThrough.json',database), {method:'PUT', headers:{...headers,
    'Content-Type':'application/json'},body:JSON.stringify(cutoff)});
  if (!res.ok) throw new Error('Cannot record retention check');
}

export async function run({token, project, database, mode = 'all'}) {
  if (!token || !project || !database || !['all','measure','retention'].includes(mode))
    throw new Error('Missing runner configuration');
  const now = Date.now();
  const until = Math.floor((now - 2 * hour) / day) * day;
  const headers = { Authorization: 'Bearer ' + token };
  async function series(metric, start, end, daily = false) {
    const q = new URLSearchParams({
      filter: 'metric.type = "firebasedatabase.googleapis.com/' + metric + '"',
      'interval.startTime': new Date(start).toISOString(), 'interval.endTime': new Date(end).toISOString(),
      pageSize: '1000'
    });
    if (daily) {
      q.set('aggregation.alignmentPeriod', '86400s');
      q.set('aggregation.perSeriesAligner', 'ALIGN_SUM');
    }
    const points = [];
    do {
      const res = await fetch('https://monitoring.googleapis.com/v3/projects/' + encodeURIComponent(project) + '/timeSeries?' + q,
        {headers, signal:AbortSignal.timeout(20_000)});
      if (!res.ok) {
        const error = (await res.json().catch(() => ({}))).error;
        const reason = error?.message?.includes('requires billing') ? 'billing required' :
          error?.details?.find(detail => detail.reason)?.reason ?? error?.status;
        throw new Error('Monitoring ' + metric + ' HTTP ' + res.status + (reason ? ' (' + reason + ')' : ''));
      }
      const body = await res.json();
      for (const ts of body.timeSeries || []) for (const pt of ts.points) {
        points.push({time: Date.parse(pt.interval.endTime), value: Number(pt.value.int64Value)});
      }
      if (!body.nextPageToken) break;
      q.set('pageToken', body.nextPageToken);
    } while (true);
    return points.sort((a,b) => a.time - b.time);
  }
  async function updateBudget() {
    const url = new URL('/chatBudget/status.json', database);
    const [usage, limit, daily, stored] = await Promise.all([
      series('network/monthly_sent', now - 6 * hour, now),
      series('network/monthly_sent_limit', now - 6 * hour, now),
      series('network/sent_bytes_count', until - 7 * day, until, true),
      fetch(url, {headers: {...headers, 'X-Firebase-ETag':'true'}, signal:AbortSignal.timeout(20_000)})
    ]);
    if (!stored.ok) throw new Error('Reading budget HTTP ' + stored.status);
    const totals = new Map();
    for (const sample of daily) totals.set(sample.time, (totals.get(sample.time) ?? 0) + sample.value);
    const previousDays = Array.from({length: 7}, (_, i) => totals.get(until - (6 - i) * day));
    const result = decideBudget({ now, usage:usage.at(-1)?.value, observed:usage.at(-1)?.time, limit:limit.at(-1)?.value,
      previousDays, previous:await stored.json() });
    const response = await fetch(url, {method:'PUT', headers:{...headers, 'Content-Type':'application/json',
      'if-match':stored.headers.get('etag')}, body:JSON.stringify(result), signal:AbortSignal.timeout(20_000)});
    if (!response.ok) throw new Error('Writing budget HTTP ' + response.status);
    return result;
  }
  // Expiration still runs when Monitoring is delayed or a budget write loses its ETag race.
  const tasks = [];
  if (mode !== 'retention') tasks.push(updateBudget());
  if (mode !== 'measure') tasks.push(cleanChatSlots(database, headers, now), cleanNotes(database, headers, now));
  const jobs = await Promise.allSettled(tasks);
  const errors = jobs.filter(job => job.status === 'rejected').map(job => job.reason.message);
  if (errors.length) throw new Error(errors.join(' / '));
  if (mode !== 'retention') return jobs[0].value;
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { GOOGLE_ACCESS_TOKEN: token, FIREBASE_PROJECT: project, DATABASE_URL: database, CHAT_BUDGET_MODE: mode } = process.env;
  run({token, project, database, mode}).then(result => {
    if (result) console.log(JSON.stringify(result));
  }).catch(error => {console.error(error.message); process.exitCode = 1;});
}

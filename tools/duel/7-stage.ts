// 그림 효과는 규칙의 틱·부호 있는 정수만 사용합니다. 되감기 중에는 난수를 뽑지 않습니다.
function scenery(data: int[], top: int, scroll: int): void {
  let x = 0;
  let y = top;
  let k = 0;
  while (k < data.length) {
    const w = data[k] * 4;
    const left = (x + W - scroll % W) % W;
    rect(left, y, w, 4, data[k + 1]);
    if (left + w > W) { rect(0, y, left + w - W, 4, data[k + 1]); }
    x += w;
    if (x === W) { x = 0; y += 4; }
    k += 2;
  }
}
function wave(at: int, span: int, height: int): int {
  const t = (at % span + span) % span;
  return div(4 * height * t * (span - t), span * span);
}
function drift(at: int, span: int, height: int): int {
  return wave(at, span * 2, height * 2) - height;
}
function ageOf(at: int): int { return at <= 0 || at > tick ? 9999 : tick - at; }
function spark(x: int, y: int, r: int, c: int): void {
  if (r > 0 && y - r > 20 && y + r < H) {
    rect(x - r, y, r * 2 + 1, 1, c);
    rect(x, y - r, 1, r * 2 + 1, c);
    rect(x, y, 1, 1, WHITE);
  }
}
function spray(x: int, y: int, age: int, color: int, size: int): void {
  if (age < 0 || age >= 12) { return; }
  for (let j = 0; j < 6; j++) {
    const xx = x + div((j * 2 - 5) * (3 + age) * size, 10);
    const yy = y - div((j % 3 + 2) * age * size, 3) + div(age * age * size, 10);
    if (yy >= 21) { rect(xx, yy, age < 8 ? 3 : 1, 2, j % 2 === 0 ? color : WHITE); }
  }
}
function plank(x: int, y: int, w: int, h: int): void {
  rect(x, y, w, h, 0xdfb482);
  rect(x, y, w, 1, 0xf3d09b);
  rect(x, y + h - 2, w, 2, 0xb17b54);
  for (let i = 0; i < div(w, 16); i++) {
    const xx = x + i * 16;
    rect(xx, y + 2 + (i * 7) % max(1, h - 5), 5 + i % 9, 1, 0xd4a377);
    if (i % 6 === 0) { rect(xx, y, 1, h - 1, 0xc28e61); }
  }
}
const LEAFSPRITE: int[] = art('...ggg', '..ggqg', '.ggqq.', 'ggqg..', '.q....');
const SPRIG: int[] = art('...gg.', 'gg.gq.', '.gqg..', '..tg..', 'kkkkkk', '.koonk', '.knnk.');
const DAISY: int[] = art('..ww..', '.wwww.', 'wwyyww', '.wwww.', '..ww..', '.gtgg.', '..t...');
const SEALART: int[] = art('.rr.rr.', 'rwwrrrc', 'rrrrrrr', '.rrrrr.', '..rrr..', '...r...');
const SCREW: int[] = art('.ddd.', 'dlwwd', 'dwdld', 'dwlld', '.ddd.');
const SNOW: int[] = art('..w..', 'w.w.w', '.wew.', 'w.w.w', '..w..');
const BUNT: int[] = art('kkkkkkk', 'kyyyyo.', '.kyyo..', '..ko...', '...k...');
const KITE: int[] = art('..r..', '.rrw.', 'rrkww', '.yky.', '..y..', '..k..', '.k...', '..k..');
const BIRD: int[] = art('ww....ww', '.ww..ww.', '...ww...');
const LAMP: int[] = art('...k...', '...k...', '..bbb..', '.beebb.', 'bbbbbbb', '..yyy..');
const SHELL: int[] = art('..ppp..', '.wcccp.', 'wcpwpcp', 'pwcpcwp', '.ppppp.');
const RIBBON: int[] = art('r...r', 'rr.rr', '.ryr.', '.r.r.', 'r...r');
const QUILL: int[] = art('....gg', '...gqg', '..ggq.', '.ggq..', '..q...', '.q....', 'q.....');
const KEYCAP: int[] = art('.kkkk.', 'kwwllk', 'kwlllk', '.kddk.', '..kk..');
function pennants(y: int, offset: int): void {
  for (let j = 0; j < 12; j++) {
    const x = j * 30 - offset % 30;
    const sag = wave(j * 7 + div(tick, 6), 31, 3);
    line(x, y + sag, x + 30, y + wave(j * 7 + 7 + div(tick, 6), 31, 3), 1, 0x8a6752);
    pic(BUNT, x, y + sag, 1, div(tick + j * 2, 14) % 2 === 1);
  }
}
function stems(x: int, y: int, seed: int): void {
  for (let i = 0; i < 3; i++) {
    const dx = drift(tick + seed + i * 8, 33, 3);
    const tx = x + (i - 1) * 6 + dx;
    const ty = y - 13 - i % 2 * 8;
    line(x, y, tx, ty, 2, 0x468f80);
    pic(LEAFSPRITE, tx - 3, ty - 3, 1, i === 0);
  }
}
function flier(x: int, y: int, up: int, right: boolean): void {
  // 코와 날개를 따로 그려 양력에 따라 접힌 면의 기울기가 달라집니다.
  const sign = right ? 1 : -1;
  const pitch = clamp(up, -6, 6);
  const tip = x + 12 * sign;
  const tail = x - 11 * sign;
  const hinge = y + 1;
  for (let i = 0; i < 23; i++) {
    const h = div((23 - i) * 7, 23);
    const pos = tail + i * sign;
    const mid = hinge + div(pitch * (i - 11), 12);
    rect(pos, mid - h, 1, h + 1, WHITE);
    rect(pos, mid, 1, h + 1, 0xabc7d8);
  }
  line(tail, hinge - pitch - 7, tip, hinge + pitch, 1, INK);
  line(tail, hinge - pitch, tip, hinge + pitch, 1, INK);
  line(tail, hinge - pitch + 7, tip, hinge + pitch, 1, INK);
  line(tail, hinge - pitch - 7, tail + 6 * sign, hinge - div(pitch, 2), 1, INK);
  line(tail, hinge - pitch + 7, tail + 6 * sign, hinge - div(pitch, 2), 1, INK);
}
function shadowAt(x: int, y: int, width: int, c: int): void {
  rect(x - width, y, width * 2, 2, c);
  rect(x - width + 3, y - 1, width * 2 - 6, 4, c);
}
function cloudBank(at: int, y: int, color: int): void {
  const x = (at % 390 + 390) % 390 - 55;
  rect(x, y, 50, 5, color);
  rect(x + 7, y - 4, 35, 4, color);
  rect(x + 14, y - 9, 17, 5, color);
}
function flowerBed(at: int): void {
  for (let i = 0; i < 9; i++) {
    const x = 8 + (i * 137 + at * 11) % 304;
    const y = 62 + i * 29 % 112;
    pic(i % 3 === 0 ? DAISY : LEAFSPRITE, x, y, 1, i % 2 === 0);
  }
}

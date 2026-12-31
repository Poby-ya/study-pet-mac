
// ---- 그림 도구 ------------------------------------------------------------------------------------------------
// 320 × 224 칸의 색 배열(px)에 직접 그립니다. 위 180줄이 경기장이고 아래 44줄은 조작법을 적는 안내판입니다. 글자는 text*에 모아 두고 플랫폼이 그 위에 씁니다.
//#region native
function blank(n: int): string[] { return new Array(n).fill(''); }
//#endregion
const DEEP: int = 224;
let px: int[] = [];
/** 여기부터 아래에는 그리지 않습니다. 안내판을 그릴 때만 맨 아래까지 엽니다. */
let floorY: int = 180;
/** 지금 틱에서 다음 틱까지 온 만큼(%). 화면은 1초에 60번, 규칙은 30번 돕니다. */
let part: int = 100;
/** 두 사람의 책상 펫: 사람 2 × 자세 5(앉기·걷기·걷기·기쁨·엎드림) × 19줄 × 21칸, 빈칸은 -1. 펫은 17×12이고 모자가 나올 자리를 위로 7줄, 양옆으로 2칸 둡니다. */
const PETW: int = 21;
const PETH: int = 19;
const PETDX: int = 2;
const PETDY: int = 7;
let petPx: int[] = [];
let names: string[] = [];
let textCount: int = 0;
let textX: int[] = [];
let textY: int[] = [];
let textColor: int[] = [];
let textAlign: int[] = []; // 0 왼쪽, 1 가운데, 2 오른쪽
let textBig: int[] = [];
let textWhat: string[] = [];

const INK: int = 0x4a3426;
const PAPER: int = 0xf6ebd3;
const CARD: int = 0xfff9ec;
const WHITE: int = 0xfffdf5;
const GOLD: int = 0xffd34d;
const REDC: int = 0xd9534f;
const BLUE: int = 0x4a7fb5;
const GREEN: int = 0x5a9a5f;
const CHALK: int = 0x2f5d50;
const WOOD: int = 0xc99668;
const DARKWOOD: int = 0xa8744a;
const MINE: int = 0xffd34d; // 내 색은 노랑, 상대는 하늘색
const THEIRS: int = 0x8fc3ea;

const NOTEART: int[] = art('.kkkkkkk.', 'kwwwwwwwk', 'kwkkwkkwk', 'kwwwwwwwk', 'kwkkkkwwk', 'kwwwwwwwk', '.kkkkkkk.');
const BALLART: int[] = art('...kkkk...', '.kkwwwlkk.', '.kwwlwwwk.', 'kwwwwlwwlk', 'kwlwwwwlwk', 'kwwwlwwwwk', 'klwwwwlwwk', '.kwwlwwlk.', '.kklwwwkk.', '...kkkk...');
const CASEART: int[] = art('..kkkkkkkkkkkkkkkk..', '.kbbbbbbbbbbbbbbbbk.', 'kbbeeeeeeeeeeeebbbbk', 'kbbbbbbbbbbbbbbbbbbk', 'kyyyyyyyyyyyyyyyyyyk', 'kbbbbbbbbbbbbbbbbbbk', 'kbbbbbbwwwwwwbbbbbbk', 'kbbbbbbwkkkkwbbbbbbk', 'kbbbbbbwwwwwwbbbbbbk', 'kbbbbbbbbbbbbbbbbbbk', '.kbbbbbbbbbbbbbbbbk.', '..kkkkkkkkkkkkkkkk..');
const MAGNETART: int[] = art('kkkkk....kkkkk', 'klllk....klllk', 'klllk....klllk', 'krrrk....krrrk', 'krrrk....krrrk', 'krrrk....krrrk', 'krrrrkkkkrrrrk', 'krrrrrrrrrrrrk', '.krrrrrrrrrrk.', '..kkrrrrrrkk..', '....kkkkkk....');
const CROWNART: int[] = art('k....k....k', 'kk..kyk..kk', 'kyk.kyk.kyk', 'kyykyyykyyk', 'kyyyyyyyyyk', 'kyryybyyryk', 'kyyyyyyyyyk', 'kkkkkkkkkkk');
const CLIPART: int[] = art('.kkkk.', 'kbbbbk', 'kbwwbk', 'kbwwbk', 'kbkwbk', 'kbkwbk', 'kbkwbk', 'kbbbbk', '.kkkk.');
const CLAMPART: int[] = art('...kkkkkk...', '..kyykkyyk..', '..kyk..kyk..', '..kyykkyyk..', '.kkkkkkkkkk.', 'kyyyyyyyyyyk', 'kywyyyyyyyyk', 'kyyyyyyyyyok', 'kooooooooook', '.kkkkkkkkkk.');
const COMICART: int[] = art('kkkkkkkkkkkkkkk', 'krrwwwwkwwwwrrk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwwwwkwwwwwwk', '.kkkkkkkkkkkkk.');
const DUSTART: int[] = art('......kkkk......', '...kkkddddkk....', '..kddlddddldk...', '.kdddddlddddkkk.', 'kdlddddddddldddk', 'kddddlddddddddlk', 'kdddddddldddddk.', '.kkkkkkkkkkkkk..');
const BROOMART: int[] = art('.......kk', '......knk', '.....knk.', '....knk..', '...knk...', '.kknk....', 'kyyyk....', 'kyoyyk...', 'kyoyoyk..', '.kkkkkk..');
const TEACHFRONT: int[] = art('....hhhhhhhhhh....', '...hhhhhhhhhhhh...', '..hhhhhhhhhhhhhh..', '..hhhffffffffhhh..', '..hhffffffffffhh..', '..hfkkkffffkkkfh..', '..hfffkkffkkfffh..', '..hfkkkkffkkkkfh..', '..hfkwrkkkkrwkfh..', '..hfkkkkffkkkkfh..', '...fcffffffffcf...', '...ffffkkkkffff...', '....ffkrrrrkff....', '.....ffkkkkff.....', '.......ffff.......', '....iiiiwwiiii....', '...iiiiiwwiiiiii..', '..iiiiiiwwiiiiii..', '..iijiiiwwiiijii..', '..iijiiiiiiiijii..', '..iijiiiyyiiijii..', '..iijiiiiiiiijii..', '..ffjiiiiiiiijff..', '....jjjjjjjjjj....', '....jjjjjjjjjj....', '....jjjjjjjjjj....');
const TEACHBACK: int[] = art('....hhhhhhhhhh....', '...hhhhhhhhhhhh...', '..hhhhhHHHHhhhhh..', '..hhhhHHHHHHhhhh..', '..hhhhHHHHHHhhhh..', '..hhhhhHHHHhhhhh..', '..hhhhhhhhhhhhhh..', '..fhhhhhhhhhhhhf..', '..fhhhhhhhhhhhhf..', '..fhhhhhhhhhhhhf..', '...hhhhhhhhhhhh...', '...fhhhhhhhhhhf...', '....fhhhhhhhhf....', '.....ffffffff.....', '.......ffff.......', '....iiiiiiiiii....', '...iiiiiiiiiiiii..', '..iiiiiiiiiiiiii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..ffjiiiiiiiijff..', '....jjjjjjjjjj....', '....jjjjjjjjjj....', '....jjjjjjjjjj....');
const FISHART: int[] = art('....kkkkkk......', '..kkccccbbkk..kk', '.kcccccbbbbbkkbk', 'kcwkcccbbbbbbbbk', 'kckkcccbbbbbbbbk', 'kccccccbbbbbbbbk', '.kcccccbbbbbkkbk', '..kkccccbbkk..kk', '....kkkkkk......');
const TACKART: int[] = art('...kkk...', '..krrrk..', '..krwrk..', '..krrrk..', '.krrrrrk.', '.kkkkkkk.', '....l....', '....l....', '....k....');
const PLANEART: int[] = art('kk...........', 'kwkkk........', '.kwwwkkk.....', '.kwwwwwwkkk..', '..kkkkkkkkkkk', '..kllllkkk...', '..klkkk......', '..kk.........');
const ERASERART: int[] = art('.kkkkkkkk.', 'kccccbbbbk', 'kccccbbbbk', 'kccccbbbbk', '.kkkkkkkk.');
const PENCILART: int[] = art('.........kk.', '........kcck', '.......klck.', '......kylk..', '.....kyyk...', '....kyyk....', '...kyyk.....', '..kyyk......', '.kwyk.......', '.kwk........', '.kk.........', '............');
const RULERART: int[] = art('............', '............', 'kkkkkkkkkkkk', 'keekekeekeek', 'keekekeekeek', 'keeeeeeeeeek', 'keeeeeeeeeek', 'kkkkkkkkkkkk', '............', '............', '............', '............');
const SCISSORSART: int[] = art('k.........k.', 'kl.......lk.', '.kl.....lk..', '..kl...lk...', '...kl.lk....', '....klk.....', '...kklkk....', '.kkk...kkk..', 'krrk...krrk.', 'kr.rk.kr.rk.', 'krrk...krrk.', '.kk.....kk..');
const GLUEART: int[] = art('....kkkk....', '....krrk....', '....krrk....', '...kkkkkk...', '...kwwwwk...', '...kwwwwk...', '...kggggk...', '...kggggk...', '...kggggk...', '...kwwwwk...', '...kwwwwk...', '...kkkkkk...');
const TAPEART: int[] = art('............', '...kkkkkk...', '..kyyyyyyk..', '.kyywwwwyyk.', '.kyw....wyk.', '.kyw....wyk.', '.kyw....wykk', '.kyywwwwyyyk', '..kyyyyyyyyk', '...kkkkkkkk.', '............', '............');
const CUPART: int[] = art('............', '..kkkkkkk...', '.kwwwwwwwk..', '.kkkkkkkkkk.', '.kccccccck.k', '.kccccccck.k', '.kccrcrcck.k', '.kcccrccckk.', '.kccccccck..', '..kccccck...', '...kkkkk....', '............');
const STAPLERART: int[] = art('............', '........kkk.', '.....kkkvvk.', '..kkkvvvvvk.', '.kvvvvvvvk..', '.kkkkkkkk...', '.kllllk.....', '.kkkkkkkkkk.', '.kddddddddk.', '.kkkkkkkkkk.', '............', '............');

function clear(c: int): void {
  if (px.length === 0) { px = zeros(W * DEEP); }
  floorY = H;
  rect(0, 0, W, H, c);
  textCount = 0;
  if (textX.length === 0) {
    textX = zeros(80);
    textY = zeros(80);
    textColor = zeros(80);
    textAlign = zeros(80);
    textBig = zeros(80);
    textWhat = blank(80);
  }
}
function rect(x: int, y: int, w: int, h: int, c: int): void {
  const x0 = max(0, x);
  const x1 = min(W, x + w);
  const y0 = max(0, y);
  const y1 = min(floorY, y + h);
  let j = y0;
  while (j < y1) {
    let i = x0 + j * W;
    const end = x1 + j * W;
    while (i < end) { px[i] = c; i += 1; }
    j += 1;
  }
}
function box(x: int, y: int, w: int, h: int, c: int, edge: int): void {
  rect(x, y, w, h, edge);
  rect(x + 1, y + 1, w - 2, h - 2, c);
}
function pic(a: int[], x: int, y: int, scale: int, flip: boolean): void {
  const w = a[0];
  for (let j = 0; j < a[1]; j++) {
    for (let i = 0; i < w; i++) {
      const c = a[2 + j * w + (flip ? w - 1 - i : i)];
      if (c >= 0) { rect(x + i * scale, y + j * scale, scale, scale, c); }
    }
  }
}
/** 펫의 가운데 아래를 (x, y)에 놓습니다. frame: 0 앉기, 1·2 걷기, 3 기쁨, 4 엎드림. 걷는 그림은 원래 왼쪽을 봅니다. */
function pet(p: int, frame: int, x: int, y: int, scale: int, right: boolean): void {
  if (petPx.length < PETW * PETH * 10) { rect(x - 6 * scale, y - 9 * scale, 12 * scale, 9 * scale, p === me ? GOLD : BLUE); return; }
  const a = STATE[game] + p;
  let pose = frame;
  let hop = 0;
  let neck = 0;
  let stride = 0;
  // 발은 고정하고 허리에서만 늘이고 줄입니다. 얼굴과 모자는 함께 옮깁니다.
  const facing = right ? 1 : -1;
  const phase = tick * 100 + part + p * 700;
  const arc = 250 - abs(phase % 500 - 250);
  let lift = frame === 0 ? (phase % 3200 < 1250 ? 1 : 0) : frame === 4 ? 0 : div(arc, 100);
  let lean = frame === 1 || frame === 2 ? facing : 0;
  if (scale === 1 || game === 15) {
    // 격자와 목도리의 위치를 지킵니다.
    lift = 0;
    lean = 0;
  } else if (game === 0) {
    const arm = s[DARM + p];
    lift = frame === 4 ? -clamp(s[DHIT + p] - 13, 0, 3) : div(arm * (8 - arm), 4);
    if (arm > 0) { lean = arm > 5 ? -3 : arm; neck = arm > 5 ? 1 : -1; }
    if (s[a + 2] > 0 && frame === 0) { pose = s[a + 2] > 2 ? 1 : 2; hop = wave(5 - s[a + 2], 5, 4); }
    if (frame === 4) { lean = drift(s[DHIT + p], 3, 2); }
  } else if (game === 1) {
    const load = min(3, div(s[VHOLD + p] + 1, 3));
    const swing = s[VSWING + p];
    lift = swing > 0 ? div(swing * (7 - swing), 3) : lift - load;
    lean = facing * (div(swing, 2) - load);
    if (s[a + 2] > 0) {
      const dt = 10 - s[a + 2];
      pose = 3;
      hop = wave(dt, 10, 6);
      lean = facing * div((10 - dt) * 4, 10);
      neck = -facing;
      lift = dt > 7 ? -2 : 2;
    }
  } else if (game === 2 && frame === 3) {
    lean = -facing * (2 + div(s[HEAT + p], 70));
    neck = facing * div(arc, 120);
    lift = -div(arc, 100);
  } else if (game === 2) {
    if (s[COLD + p] > 0) { lean = drift(s[COLD + p], 4, 2); lift = -2; }
    if (s[a] > 0) { lean = facing * div(s[a], 3); lift = wave(10 - s[a], 10, 3); }
  } else if (game === 3) {
    lean = s[FACEX + p] * min(4, s[DASH + p]);
    lift = -min(2, div(s[DASH + p], 2));
    neck = -s[FACEX + p] * min(2, div(s[DASH + p], 2));
    if (ageOf(s[a + 2]) < 6) { lean = -s[FACEX + p] * (6 - ageOf(s[a + 2])); lift = -2; }
    if (s[STUN + p] > 0) { lean = drift(s[STUN + p], 3, 3); }
    if (s[CROWNED] === p + 1 && s[GUARD] > 24) { hop = wave(s[GUARD] - 24, 12, 3); }
  } else if (game === 4) {
    lean = frame === 4 ? 0 : s[RUSH + p] > 0 ? 4 : 2;
    if (s[LEAPS + p] > 0) { lift = clamp(div(s[RISING + p], 110), -3, 3); }
    if (s[a + 2] > 0 && s[LEAPS + p] === 0) { lift = -div(s[a + 2], 2); neck = 1; }
    if (s[SLIDE + p] > 0) { lean = -3; lift = -2; }
    if (s[TRIP + p] > 0) { hop = wave(min(s[TRIP + p], 10), 10, 4); }
  } else if (game === 6) {
    if (s[PROW + p] === 0) { lift = min(3, div(s[PDY + p], 180)); lean = facing * on(held(p, LEFT) || held(p, RIGHT)) * 2; }
    if (s[a + 2] > 0 && s[PROW + p] > 0) { lift = -div(s[a + 2], 2); }
  } else if (game === 7) {
    lean = s[FMODE + p] === 0 ? div(s[SWING + p] - 220, 85) : s[FMODE + p] === 1 ? facing * 3 : -facing * 3;
    if (s[LOAD + p] > 0) { lift = -2; neck = facing; }
    if (s[GOTAT + p] > 16 && s[GOT + p] > 0) { hop = wave(30 - s[GOTAT + p], 14, 5); pose = 3; }
  } else if (game === 9) {
    if (s[BKFLASH + p] > 0) { hop = wave(s[BKFLASH + p], 9, 6); }
    if (ageOf(s[BKROSE + p]) < 8) { pose = 4; lift = -3; }
    if (s[BKFULL + p] > 0) { pose = 4; }
  } else if (game === 10) {
    if (frame === 3) { lean = facing * (2 + comicSpeed(p)); neck = -facing; lift = -wave(s[RUN + p], 16, 3); }
    if (frame === 4) { hop = wave(max(0, s[CAUGHT + p] - 40), 11, 6); lean = -facing * 3; }
    if (frame === 0 && s[TMODE] === 2) { lift = 3; neck = facing; }
  } else if (game === 11) {
    if (frame === 3) { hop = wave(tick + p * 5, 19, 4); lean = facing * drift(tick, 6, 3); }
    if (frame === 4) { lift = -2; lean = -facing * 2; }
  } else if (game === 13) {
    const age = tick % FLIGHTS - THROW;
    if (age >= -12 && age < 12) {
      lean = age < 0 ? -div(age + 12, 3) : div(12 - age, 3);
      lift = age < 0 ? lean : div(age * (12 - age), 9);
      neck = age < 0 ? 1 : -1;
    }
    if (age > 0 && s[FLY + me] === 1) { lean = 2; lift = s[ADY + me] < 0 ? 2 : 0; }
    if (age > 0 && s[FLY + me] === 2 && s[OFF + me] <= BULL) { pose = 3; hop = wave(age, 18, 5); }
  } else if (game === 16) {
    if (s[ETURN] === p && s[ECHARGE] > 0) { lean = -facing * div(gauge(s[ECHARGE]), 24); lift = -div(gauge(s[ECHARGE]), 30); }
    if (s[ETURN] === p && s[EMOVE] > 0 && s[EMOVE] < 10) { pose = 3; lean = facing * 3; hop = wave(s[EMOVE], 10, 5); }
    if (s[OVER] === 2 - p) { pose = 4; }
  }
  if (scale === 1 && (game === 5 || game === 8)) {
    const turnAge = ageOf(s[a]);
    if (turnAge < 4) { lean = DX4[min(3, s[DIR + p])] * (turnAge < 2 ? 2 : 1); }
    if (game === 8 && s[LGAINAT + p] > 20) { hop = wave(s[LGAINAT + p] - 20, 10, 3); }
    if (frame === 4) { lean = 0; }
  }
  if (pose === 1 || pose === 2) { stride = (pose === 1 ? 1 : -1) * on(scale > 1 && game !== 15); }
  const from = (p * 5 + pose) * PETW * PETH;
  const root = y - hop;
  for (let j = 0; j < PETH; j++) {
    const weight = min(6, PETH - j);
    const dx = div(lean * (weight - 1), 5) + div(neck * clamp(PETH - j - 3, 0, 4), 4);
    const top = root + (j - PETH) * scale - div(lift * weight, 6);
    const bottom = root + (j + 1 - PETH) * scale - div(lift * min(6, PETH - j - 1), 6);
    for (let i = 0; i < PETW; i++) {
      const c = petPx[from + j * PETW + (right ? PETW - 1 - i : i)];
      if (c >= 0) {
        const paw = j >= PETH - 2 ? (i < 10 ? -stride : stride) : 0;
        rect(x + dx + paw + (i - 10) * scale, top, scale, bottom - top, c);
      }
    }
  }
}
function line(x0: int, y0: int, x1: int, y1: int, size: int, c: int): void {
  const n = max(1, max(abs(x1 - x0), abs(y1 - y0)));
  for (let i = 0; i <= n; i++) { rect(x0 + div((x1 - x0) * i, n) - div(size, 2), y0 + div((y1 - y0) * i, n) - div(size, 2), size, size, c); }
}
function text(what: string, x: int, y: int, c: int, align: int, big: int): void {
  if (textCount >= 80) { return; }
  textWhat[textCount] = what;
  textX[textCount] = x;
  textY[textCount] = y;
  textColor[textCount] = c;
  textAlign[textCount] = align;
  textBig[textCount] = big;
  textCount += 1;
}
/** 지금까지 그린 것을 좌우로 뒤집습니다. 글자는 자리만 옮깁니다. */
function mirror(): void {
  for (let j = 0; j < H; j++) {
    for (let i = 0; i < 160; i++) {
      const a = px[j * W + i];
      px[j * W + i] = px[j * W + W - 1 - i];
      px[j * W + W - 1 - i] = a;
    }
  }
  for (let i = 0; i < textCount; i++) {
    textX[i] = W - textX[i];
    textAlign[i] = 2 - textAlign[i];
  }
}
/** 한 틱 사이를 매끄럽게 이은 상태 값. 멀리 건너뛴 것(새 자리)은 잇지 않습니다. */
function glide(k: int): int {
  const d = s[k] - was[k];
  return abs(d) > 4000 ? s[k] : was[k] + div(d * part, 100);
}
function tint(p: int): int { return p === me ? MINE : THEIRS; }
function gait(moving: boolean): int { return moving ? 1 + div(tick, 5) % 2 : 0; }

// ---- 한 장면 --------------------------------------------------------------------------------------------------
function draw(now: int): void {
  clear(PAPER);
  // 점수판을 먼저 그려야 맨 위로 올라간 펫의 머리와 모자가 가려지지 않습니다. 책갈피는 판이 점수판 밑으로 사라지므로 나중에 그립니다.
  if (game !== 6) { hudBar(now); }
  if (game === 0) { dodgeDraw(); }
  if (game === 1) { volleyDraw(); }
  if (game === 2) { magnetDraw(); }
  if (game === 3) { crownDraw(); }
  if (game === 4) { raceDraw(); }
  if (game === 5) { chalkDraw(); }
  if (game === 6) { pageDraw(); }
  if (game === 7) { fishDraw(); }
  if (game === 8) { landDraw(); }
  if (game === 9) { booksDraw(); }
  if (game === 10) { comicDraw(); }
  if (game === 11) { cleanDraw(now); }
  if (game === 12) { memoryDraw(now); }
  if (game === 13) { planeDraw(now); }
  if (game === 14) { posterDraw(); }
  if (game === 15) { rollDraw(now); }
  if (game === 16) { rubberDraw(); }
  if (MIRROR[game] === 1 && me === 1) { mirror(); }
  if (game === 6) { hudBar(now); }
  hud(now);
  board();
  guide(now);
}
function secondsLeft(now: int): int { return shownKeys >= 0 ? 99 : clamp(div(duration - now + TPS - 1, TPS), 0, SECONDS[game]); }
function hudBar(now: int): void {
  rect(0, 0, W, 19, CHALK);
  rect(0, 19, W, 2, DARKWOOD);
  box(145, 2, 30, 15, secondsLeft(now) <= 5 ? REDC : CARD, INK);
}
function hud(now: int): void {
  const span = shownKeys >= 0 ? div(W * (lessonStep + 1), STEPS) : div(W * clamp(duration - now, 0, duration), max(1, duration));
  rect(0, 19, span, 2, secondsLeft(now) <= 5 ? 0xff886e : 0x83dbbb);
  rect(4, 4, 4, 11, MINE);
  rect(W - 8, 4, 4, 11, THEIRS);
  if (names.length > 1) {
    text(names[0], 11, 3, WHITE, 0, 0);
    text(names[1], W - 11, 3, WHITE, 2, 0);
  }
  const points = game === 0 || game === 1 || game === 5;
  text(points ? str(firm(me, now)) : scoreText(me), 132, 3, MINE, 2, 1);
  text(points ? str(firm(1 - me, now)) : scoreText(1 - me), 188, 3, THEIRS, 0, 1);
  const left = secondsLeft(now);
  if (shownKeys >= 0) { text(str(lessonStep + 1) + '/' + str(STEPS), 160, 3, INK, 1, 1); return; }
  text(str(left), 160, 3, left <= 5 ? WHITE : INK, 1, 1);
}

// ---- 안내판 ---------------------------------------------------------------------------------------------------
// 경기장 아래에 늘 이 종목의 키를 보여 줍니다. 누른 키에는 불이 들어옵니다.
const KEYROW: int[] = [3, 16, 0, 3, 16, 0, 16, 0, 0, 15, 16, 0, 4, 8, 16, 15, 0, 0, 3, 8, 16, 16, 0, 0, 15, 16, 0, 3, 4, 16, 16, 0, 0, 3, 12, 16, 15, 16, 0, 12, 3, 16, 15, 16, 0, 12, 3, 16, 3, 12, 16];
const KEYSAY: string[] = ['옮기기', '던지기', '', '옮기기', '눌렀다 떼서 치기', '', '누르면 당기기, 떼면 식히기', '', '', '움직이기', '돌진', '', '뛰기', '미끄러지기', '질주', '방향 꺾기', '', '', '걷기', '하강', '감속', '내리기·회수', '', '', '선 긋기', '귀환 정지', '', '옮기기', '돌리기', '꽂기', '누르는 동안 읽기', '', '', '펫', '구역', '합치기·분리', '칸 고르기', '놓기, 집기', '', '각도', '힘', '초기화', '움직이기', '누르는 동안 붙이기', '', '하나씩', '다섯씩', '결정', '방향', '고르기', '눌렀다 떼기'];
/** 위 글의 너비(칸). duel.test.mjs가 글자 수와 견줍니다. */
const KEYLONG: int[] = [30, 30, 0, 30, 78, 0, 126, 0, 0, 40, 20, 0, 20, 50, 20, 44, 0, 0, 20, 20, 20, 54, 0, 0, 34, 44, 0, 30, 30, 20, 78, 0, 0, 10, 20, 54, 44, 48, 0, 20, 10, 30, 40, 88, 0, 30, 30, 20, 20, 30, 54];
const TIPS: string[] = ['종이가 코앞까지 왔을 때 던지면 되받아쳐요', '오래 누르면 강타, ↓와 함께 떼면 짧은 공', '게이지가 끝까지 차면 2초 동안 못 당겨요', '왕관을 쓴 쪽은 조금 느려요. 부딪히기만 하면 뺏어요', '빨간 것은 ↑, 파란 것은 ↓, 높은 책탑은 ↑ 두 번', '선이나 벽에 닿으면 상대 점수! 앞을 막아 보세요', '노란 금 간 책갈피는 ↓로 내려가고, 붉은 압정은 피해요', '클립 1점, 금색 집게 3점, 물고기 5점, 압정은 -2점', '내 땅 밖으로 선을 긋고 돌아오면 그 안이 내 땅이 돼요', '한 번에 여러 줄을 채우면 상대 책장이 밀려 올라가요', '분필이 멈추면 선생님이 곧 돌아봐요. 얼른 떼세요!', '한곳에 더 많이 보낸 쪽이 그곳의 먼지를 다 가져가요', '다 놓았으면 맨 아래의 이렇게 제출하기를 누르세요', '시간이 다 되면 저절로 날아가요. 바람을 보고 겨누세요', '찢어진 선을 따라 붙이되 글자는 가리지 마세요', '위에 나온 목도리만 세요. 딱 맞히면 2점, 하나 차이는 1점', '상대 지우개를 책상 밖으로! 너무 세면 나도 떨어져요'];
/** 이 기기에서 누르고 있는 키. 튜토리얼에서는 시범을 보이는 키입니다. */
let shownKeys: int = -1;
function keyMask(): int {
  if (shownKeys >= 0) { return shownKeys; }
  // 둘째 사람의 화면이 뒤집히는 종목은 눌린 키도 뒤집어 저장됩니다.
  const mask = u[UMASK];
  if (me === 0 || (MIRROR[game] === 0 && game !== 0)) { return mask; }
  return (mask & 28) + (mask & LEFT) * 2 + div(mask & RIGHT, 2);
}
/** 자판 한 개. 누르면 불이 들어오고 한 칸 내려갑니다. */
function cap(key: int, x: int, y: int, lit: boolean): void {
  const w = key === SPACE ? 46 : 14;
  const down = lit ? 1 : 0;
  rect(x, y + 1, w, 14, INK);
  rect(x + 1, y + 2 + down, w - 2, 11 - down, lit ? GOLD : WHITE);
  if (!lit) { rect(x + 1, y + 12, w - 2, 2, 0xcdbf9f); }
  text(key === SPACE ? '스페이스' : key === LEFT ? '←' : key === RIGHT ? '→' : key === UP ? '↑' : '↓', x + div(w, 2), y + 2 + down, INK, 1, 0);
}
/** 자판 묶음을 그리고 너비를 돌려줍니다. */
function caps(keys: int, x: int, y: int, pressedKeys: int): int {
  let wide = 0;
  for (let k = 0; k < 5; k++) {
    // 화면에서는 ← ↓ ↑ → 스페이스 차례입니다.
    const key = k === 0 ? LEFT : k === 1 ? DOWN : k === 2 ? UP : k === 3 ? RIGHT : SPACE;
    if ((keys & key) !== 0) {
      if (y >= 0) { cap(key, x + wide, y, (pressedKeys & key) !== 0); }
      wide += key === SPACE ? 48 : 15;
    }
  }
  return wide;
}
function board(): void {
  floorY = DEEP;
  rect(0, H, W, DEEP - H, CARD);
  rect(0, H, W, 2, DARKWOOD);
  floorY = H;
}
function guide(now: int): void {
  if (shownKeys >= 0) { return; }
  floorY = DEEP;
  const mask = keyMask();
  let whole = -14;
  for (let i = 0; i < 3; i++) {
    const keys = KEYROW[game * 3 + i];
    if (keys > 0) { whole += caps(keys, 0, -1, 0) + 3 + KEYLONG[game * 3 + i] + 14; }
  }
  let x = 160 - div(whole, 2);
  for (let i = 0; i < 3; i++) {
    const keys = KEYROW[game * 3 + i];
    if (keys > 0) {
      x += caps(keys, x, 185, mask) + 3;
      text(KEYSAY[game * 3 + i], x, 187, INK, 0, 0);
      x += KEYLONG[game * 3 + i] + 14;
    }
  }
  rect(8, 203, W - 16, 1, 0xe6d4b5);
  coach(now);
  floorY = H;
}
// 상대가 막 받아친 입력이 늦게 오면 점수가 났다가 되돌아갑니다. 점수판에는 0.2초 동안 그대로인 점수만 올립니다.
let firmScore: int[] = [0, 0];
let firmTick: int[] = [0, 0];
let firmGame: int = -1;
let firmLast: int = 0;
function firm(p: int, now: int): int {
  if (game !== firmGame || now < firmLast || s[OVER] !== 0) { firmGame = game; firmScore[0] = s[0]; firmScore[1] = s[1]; firmTick[0] = now; firmTick[1] = now; }
  firmLast = now;
  if (s[p] === firmScore[p]) { firmTick[p] = now; } else if (now - firmTick[p] >= 6) { firmScore[p] = s[p]; }
  return firmScore[p];
}
function scoreText(p: int): string {
  if (game === 2) { return str(clamp(50 + div((p === 0 ? -s[ROPE] : s[ROPE]) * 50, LINE), 0, 100)) + '%'; }
  if (game === 3) { return str(div(s[p], 30)) + '초'; }
  if (game === 4) { return str(s[p]) + '%'; }
  if (game === 6) { return '♥' + str(max(0, HEARTS - s[p])); }
  if (game === 8) { return str(s[p]) + '칸'; }
  if (game === 9) { return str(s[p]) + '줄'; }
  if (game === 10) { return str(div(s[p], PAGES)) + '쪽'; }
  if (game === 14) { return str(div(s[p], 10)) + '점'; }
  if (game === 15) { return str(s[p]) + '점'; }
  if (game === 16) { return str(s[p]) + '개'; }
  return str(s[p]);
}
/** 결과 화면에 적는 이 경기의 점수. */
function finalText(p: int): string {
  // 한 틱 차이로 갈린 승부도 같은 수로 보이지 않게 잘게 적습니다.
  if (game === 3 || game === 10) {
    const one = game === 3 ? 30 : PAGES;
    const rest = div(s[p] % one * 100, one);
    return str(div(s[p], one)) + (rest < 10 ? '.0' : '.') + str(rest) + (game === 3 ? '초' : '쪽');
  }
  if (game === 4) { const far = min(10000, div(s[DIST + p], div(COURSE, 100))); return str(div(far, 100)) + '.' + str(div(far % 100, 10)) + str(far % 10) + '%'; }
  if (s[0] === s[1] && tick >= duration) {
    if (game === 1) { return str(s[p]) + '점 · 중앙 ' + str(tieRecord(p)); }
    if (game === 5) { return str(s[p]) + '점 · 우세 ' + str(tieRecord(p)) + '틱'; }
    if (game === 13) { return str(s[p]) + '점 · 오차 ' + str(tieRecord(p)); }
    if (game === 6 && tieRecord(0) === tieRecord(1)) { return '중앙 ' + str(tieRecord(p)) + ' · 정밀 ' + str(finesse(p)); }
    if (game === 9 && tieRecord(0) === tieRecord(1) && s[BKFULL] + s[BKFULL + 1] === 0) {
      return str(s[p]) + '줄 · ' + str(div(finesse(p), 10)) + '.' + str(finesse(p) % 10) + '초';
    }
    if (game === 6) { return str(s[p]) + '실수 · 중앙 ' + str(tieRecord(p)); }
    if (game === 8) { return str(s[p]) + '칸 · 우세 ' + str(tieRecord(p)) + '틱'; }
    if (game === 9 && s[BKFULL] + s[BKFULL + 1] === 0) { return str(s[p]) + '줄 · ' + str(tieRecord(p)) + '연속'; }
  }
  if (game === 6) { return '놓침 ' + str(s[p]) + '번'; }
  if (game === 14) { return str(div(s[p], 10)) + '.' + str(s[p] % 10) + '점'; }
  if (game === 12 || game === 15) {
    // 같은 수로 갈렸으면 걸린 시간도 적습니다.
    const spent = game === 15 ? s[USED + p] : s[HANDED + p] > 0 ? s[HANDED + p] - VIEW : PLACE;
    const count = str(s[p]) + (game === 15 ? '점' : '개');
    return s[0] === s[1] ? count + ' · ' + str(div(spent, 30)) + '.' + str(div(spent % 30, 3)) + '초' : count;
  }
  if (game === 2) {
    const pull = p === 0 ? -s[ROPE] : s[ROPE];
    const away = min(500, div(max(pull, -pull) * 500 + LINE - 1, LINE));
    const shown = pull < 0 ? 500 - away : 500 + away;
    return str(div(shown, 10)) + '.' + str(shown % 10) + '%';
  }
  if (game === 9 && s[BKFULL + p] > 0) { return str(s[p]) + '줄 · 책장 넘침'; }
  return scoreText(p);
}

function dodgeX(lane: int): int { return 160 + (me === 0 ? lane - 1 : 1 - lane) * 84; }
function dodgeBody(p: int, floor: int): void {
  const a = STATE[0] + p;
  const target = dodgeX(s[DLANE + p]);
  const old = dodgeX(s[a + 6]);
  const left = s[a + 2];
  const x = target + div((old - target) * left * left, 36);
  shadowAt(target, floor - 1, 14, 0xbb895f);
  if (left > 0) { spray(old, floor - 2, 5 - left, 0xd09f74, 2); }
  if (s[DHIT + p] > 6) { spray(target, floor - 11, 18 - s[DHIT + p], 0xf29e58, 3); }
  pet(p, s[DHIT + p] > 0 ? 4 : s[DARM + p] > 0 ? 3 : 0, x, floor, 2, left > 0 && old < target);
  const age = ageOf(s[a + 8]);
  if (s[RECOVER + p] > 1) {
    const fold = s[RECOVER + p];
    line(x + 10, floor - 4, x + 13 + fold, floor - 3 - fold, 2, DARKWOOD);
    rect(x + 13 + fold, floor - 5 - fold, 3, 4, REDC);
  }
  if (age < 9) {
    for (let j = -1; j < 2; j++) { spark(target + j * (8 + age), floor - 23 + abs(j) * 5 - age, 4 - div(age, 2), GOLD); }
  }
}
function dodgeDraw(): void {
  rect(0, 21, W, 159, 0xe9d3ab);
  for (let i = 0; i < 8; i++) { plank(0, 21 + i * 20, W, 20); }
  for (let i = 0; i < 2; i++) {
    const x = 6 + i * 290;
    rect(x, 26, 19, 146, 0xd2a16e);
    for (let j = 0; j < 7; j++) { pic(CLIPART, x + 5, 32 + j * 21, 1, j % 2 === 1); }
    pic(SPRIG, x + 3, 144, 2, i === 0);
  }
  for (let i = 0; i < 8; i++) { rect(0, 40 + i * 20, W, 1, 0xdcc190); }
  for (let i = 0; i < 3; i++) {
    const x = 160 + (i - 1) * 84;
    rect(x - 34, 21, 68, 159, 0xf1dfbd);
    for (let j = 0; j < 14; j++) { rect(x - 33, 32 + j * 10, 66, 1, 0xe7d5b4); }
    rect(x - 27, 21, 1, 159, 0xe8b199);
    for (let j = 0; j < 6; j++) { rect(x - 31, 45 + j * 21, 2, 3, 0xc19e79); }
    rect(x - 34, 100, 68, 2, 0xd9bd8b);
    box(x - 30, 160, 60, 14, WOOD, INK);
    box(x - 30, 27, 60, 12, WOOD, INK);
    const eta = noteTime(me === 0 ? i : 2 - i);
    if (eta < 99) { rect(x - 28, 171, div(56 * eta, 40), 2, eta <= CATCH && s[RECOVER + me] <= 1 ? CHALK : REDC); }
    if (x === dodgeX(s[DLANE + me])) {
      for (let j = 0; j < 4; j++) { rect(x - j, 164 + j, j * 2 + 1, 1, MINE); }
    }
  }
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[RECOVER + me] <= 1 && s[n] === 2 - me && s[n + 2] <= CATCH) { box(dodgeX(s[n + 1]) - 30, 160, 60, 14, s[n + 1] === s[DLANE + me] ? GOLD : WOOD, INK); }
  }
  const them = 1 - me;
  dodgeBody(them, 60);
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] !== 0) {
      const mine = s[n] === me + 1;
      const gone = max(0, (s[n + 3] - s[n + 2]) * 100 - 100 + part);
      const y = mine ? 142 - div(gone * 90, s[n + 3] * 100) : 52 + div(gone * 92, s[n + 3] * 100);
      const phase = div(gone, 100);
      const altitude = wave(phase, s[n + 3], 9);
      const x = dodgeX(s[n + 1]) + drift(phase, 7, 2);
      if (s[RALLY + i] >= 2) {
        const tail = mine ? 1 : -1;
        for (let j = 0; j < 3; j++) { rect(x - 7 + j * 6, y + tail * (9 + (phase + j) % 5), 3, 3, j === 1 ? REDC : GOLD); }
      }
      if (s[n + 3] < dodgeFlight() - 6) {
        for (let j = 0; j < 2; j++) { rect(x - 5 + j * 9, y + (mine ? 8 : -16), 2, 6, WHITE); }
      }
      shadowAt(x, y + 8 + altitude, 10 - div(altitude, 2), 0xd2b584);
      if (phase % 11 === 5 || phase % 11 === 6) {
        box(x - 9, y - 2, 18, 5, WHITE, INK);
      } else {
        pic(NOTEART, x - 9, y - 6, 2, div(phase, 6) % 2 === 0);
        if (s[n + 3] < FLIGHT) { pic(SEALART, x - 3, y - 3, 1, false); }
      }
      rect(x - 9, y - 9, 18, 2, mine ? MINE : THEIRS);
    }
  }
  dodgeBody(me, 162);
  for (let p = 0; p < 2; p++) {
    if (s[DHIT + p] > 0) { text('맞았다!', dodgeX(s[DLANE + p]), p === me ? 122 : 64, REDC, 1, 1); }
    if (s[DSAFE + p] > 0) {
      const x = dodgeX(s[DLANE + p]);
      const y = p === me ? 160 : 58;
      rect(x - 22, y - 17, 2, 17, WHITE);
      rect(x + 20, y - 17, 2, 17, WHITE);
    }
  }
}
function campus(rows: int): void {
  let x = 0;
  let row = 0;
  let i = 0;
  while (row < rows && i < CAMPUS.length) {
    const width = CAMPUS[i] * 2;
    rect(x, 21 + row * 2, width, 2, CAMPUS[i + 1]);
    x += width;
    if (x === W) { row += 1; x = 0; }
    i += 2;
  }
}
function volleyDraw(): void {
  campus(53);
  rect(0, 21, W, 8, 0xe4d2ad);
  for (let i = 0; i < 6; i++) {
    rect(i * 63, 29, 5, 98, 0x92b4b6);
    rect(i * 63, 29, 3, 98, 0xfff6df);
  }
  rect(0, 126, W, 32, 0xb3d5ca);
  rect(0, 126, W, 4, 0xfff6df);
  rect(0, 130, W, 2, 0x83aba6);
  pennants(29, 0);
  for (let j = 0; j < 5; j++) {
    const x = 7 + j * 63;
    rect(x, 32, 53, 1, WHITE);
    for (let k = 0; k < 4; k++) { line(x + 18 + k, 42, x + k, 70, 1, 0xd6ecf4); }
    rect(x, 134, 52, 2, 0x97bfb3);
    rect(x + 9, 147, 34, 3, 0xa1cabe);
  }
  rect(0, 158, W, 22, WOOD);
  rect(0, 158, W, 2, INK);
  rect(0, 166, W, 1, DARKWOOD);
  plank(0, 167, W, 13);
  rect(26, 161, 2, 18, WHITE);
  rect(292, 161, 2, 18, WHITE);
  rect(159, 162, 2, 17, WHITE);
  for (let j = 0; j < 5; j++) {
    rect(149, 132 + j * 5, 22, 1, WHITE);
    rect(149 + j * 5, 132, 1, 24, WHITE);
  }
  box(157, 128, 6, 31, 0xd9534f, INK);
  rect(158, 134, 4, 2, WHITE);
  rect(158, 144, 4, 2, WHITE);
  for (let i = 0; i < 2; i++) {
    const x = i === 0 ? 0 : 313;
    rect(x, 89, 7, 3, CHALK);
    rect(x, 90, 7, 1, GOLD);
  }
  if (s[VWAIT] === 0) {
    // 내 쪽으로 오는 공은 떨어질 자리를 바닥에 보여 줍니다.
    let x = s[BX];
    let y = s[BY];
    let v = s[BDY];
    while (y < FLOOR) { v += FALL; y += v; x += s[BDX]; }
    if (s[VSIDE] === me) {
      const land = div(x, 100);
      rect(land - 12, 159, 24, 3, GOLD);
      rect(land - 12, 155, 2, 5, INK);
      rect(land + 10, 155, 2, 5, INK);
    }
  }
  for (let p = 0; p < 2; p++) {
    const x = div(glide(VX + p), 100);
    const moving = held(p, LEFT) || held(p, RIGHT);
    const swingAge = s[STATE[1] + p + 2];
    shadowAt(x, 158, 15 - div(swingAge, 3), 0x956848);
    if (moving) { spray(x + (held(p, RIGHT) ? -14 : 14), 156, tick % 10, 0xffdea4, 1); }
    if (swingAge > 0) {
      const tx = div(s[STATE[1] + 6], 100);
      const ty = div(s[STATE[1] + 7], 100) - 6;
      spray(tx, ty, 10 - swingAge, s[VHARD + p] === 1 ? 0xe67a48 : THEIRS, 3);
      spark(tx, ty, swingAge, GOLD);
    }
    rect(x - 13, 155, 26, 3, tint(p));
    pet(p, s[VSWING + p] > 0 ? 3 : gait(moving), x, 159, 2, moving ? held(p, RIGHT) : p === 0);
    if (s[VHOLD + p] > 0) {
      box(x - 14, 113, 28, 5, CARD, INK);
      rect(x - 13, 114, div(min(8, s[VHOLD + p]) * 26, 8), 3, s[VHOLD + p] >= 8 ? REDC : GOLD);
    }
  }
  const bx = div(glide(BX), 100);
  const ballY = div(glide(BY), 100);
  const radius = clamp(div(ballY, 18), 3, 8);
  const saveTime = s[STATE[1] + 10 + s[VSIDE]];
  if (saveTime > 0) {
    const spread = 13 - saveTime;
    line(bx - spread, 154, bx + spread, 154, 2, WHITE);
    spray(bx, 152, spread, GOLD, 2);
  }
  rect(bx - radius, 156, radius * 2, 2, 0x866453);
  if (s[VWAIT] === 0 && s[VRALLY] > 0) {
    for (let i = 1; i < 4; i++) {
      const tx = bx - div(i * s[BDX], 100);
      const ty = ballY - 10 - div(i * s[BDY] - div(i * (i - 1) * FALL, 2), 100);
      if (ty > 24 && ty < 150) { rect(tx - 2, ty - 2, 6 - i, 6 - i, WHITE); }
    }
  }
  const server = 1 - s[VSIDE];
  const spin = s[VHARD + server] === 1 ? 3 : 6;
  if (s[VWAIT] === 0 && s[VRALLY] > 0 && spin === 3) {
    for (let i = 1; i <= 3; i++) {
      const dx = div(s[BDX] * i, 100);
      const dy = div(s[BDY] * i, 100);
      rect(bx - dx - 2, ballY - dy - 12, 7 - i, 3, i === 1 ? 0xff944b : GOLD);
    }
  }
  const bob = s[VWAIT] > 0 ? wave(s[VWAIT], 20, 4) : 0;
  pic(BALLART, bx - 10, ballY - 18 - bob, 2, div(tick, spin) % 2 === 0);
  rect(bx - 6 + tick % 5, ballY - 14 - bob, 3, 2, WHITE);
  if (s[VWAIT] > 28 && s[VLAST] > 0) { spray(div(s[STATE[1] + 8], 100), 157, 40 - s[VWAIT], tint(s[VLAST] - 1), 5); }
  if (s[VWAIT] > 0) {
    rect(bx - 12, ballY - 24, 24, 3, CHALK);
    rect(bx - 12, ballY - 24, div(24 * s[VWAIT], 40), 2, GOLD);
  } else if (s[VSIDE] === me && s[BY] >= 9000 && s[BDY] > 0 && abs(s[BX] - s[VX + me]) <= volleyRadius()) {
    for (let j = 0; j < 2; j++) {
      const x = bx - 14 + j * 26;
      rect(x, ballY - 14, 2, 12, CHALK);
      rect(x - j * 2, ballY - 14, 4, 2, CHALK);
      rect(x - j * 2, ballY - 4, 4, 2, CHALK);
    }
  }
  if (s[VWAIT] > 8 && s[0] + s[1] > 0) { text(s[VLAST] === me + 1 ? '내 점수!' : '상대 점수', 160, 82, s[VLAST] === me + 1 ? BLUE : REDC, 1, 1); }
}
function magnetDraw(): void {
  rect(0, 21, W, 159, 0xe7d8bd);
  for (let j = 0; j < 12; j++) { rect(9 + j * 28, 23, 1, 65, 0xdcd1bb); }
  for (let j = 0; j < 5; j++) { rect(0, 24 + j * 14, W, 1, 0xdcd1bb); }
  box(100, 35, 120, 29, 0x31574f, DARKWOOD);
  for (let i = 0; i < 106; i++) {
    const strength = 2 + div(abs(s[PULL]), 6);
    const y = 49 + drift(i + tick, 12, strength);
    rect(107 + i, y, 1, 2, 0xa3ead9);
  }
  plank(0, 91, W, 54);
  for (let i = 0; i < 4; i++) { pic(SCREW, 5 + i % 2 * 305, 96 + div(i, 2) * 40, 1, false); }
  rect(60, 130, 200, 4, 0x8b624e);
  for (let i = 0; i < 18; i++) { rect(63 + i * 11, 130, 5, 2, 0xfce1ad); }
  box(12, 92, 296, 50, WOOD, INK);
  rect(13, 93, 294, 4, 0xe0b98f);
  rect(159, 86, 2, 60, INK);
  for (let p = 0; p < 2; p++) {
    const goal = p === 0 ? 90 : 230;
    line(goal, 94, goal, 138, 2, tint(p));
    for (let j = 0; j < 3; j++) { rect(goal + (p === 0 ? 5 : -5) * j, 137, 2, j === 0 ? 6 : 3, INK); }
    const x = p === 0 ? 34 : 286;
    pet(p, s[COLD + p] > 0 ? 4 : held(p, SPACE) ? 3 : 0, x, 90, 2, p === 0);
    const mx = p === 0 ? 40 : 252;
    const powered = held(p, SPACE) && s[COLD + p] === 0;
    const pulse = powered ? wave(tick, 8, 3) : 0;
    shadowAt(mx + 14, 130, 16, DARKWOOD);
    pic(MAGNETART, mx, 106 - pulse, 2, false);
    if (powered) {
      for (let j = 0; j < 3; j++) {
        const h = 2 + (tick + j * 4) % 12;
        line(mx + 5, 105 - pulse, mx + 14, 104 - h, 1, THEIRS);
        line(mx + 14, 104 - h, mx + 23, 105 - pulse, 1, THEIRS);
      }
    }
    if (s[COLD + p] > 0) {
      pic(SNOW, mx + 9, 109, 2, false);
      for (let j = 0; j < 3; j++) { rect(mx + 4 + j * 8 + drift(tick, 6, 2), 101 - (tick + j * 6) % 18, 5, 3, WHITE); }
    }
    if (s[STATE[2] + p] > 0) { spray(mx + 14, 105, 10 - s[STATE[2] + p], GOLD, 3); }
    if (s[COLD + p] > 0) { text(tenths(s[COLD + p]), x, 38, BLUE, 1, 0); }
    if (held(p, SPACE) && s[COLD + p] === 0 && s[HEAT + p] > 120) {
      const pole = p === 0 ? 40 : 252;
      rect(pole, 103, 10, 2, GOLD);
      rect(pole + 18, 103, 10, 2, GOLD);
    }
    box(x - 24, 148, 48, 10, CARD, INK);
    const heat = div(min(200, s[HEAT + p]) * 46, 200);
    rect(x - 23, 149, heat, 8, s[COLD + p] > 0 ? 0x9fb7c4 : s[HEAT + p] > 120 ? REDC : 0xf0a04b);
    rect(x - 23 + 27, 149, 1, 8, INK);
    if (s[COLD + p] > 0) { text('과열! 식히는 중', clamp(x, 44, 276), 162, REDC, 1, 0); }
  }
  const cx = 160 + div(glide(ROPE), 100);
  for (let p = 0; p < 2; p++) {
    if (held(p, SPACE) && s[COLD + p] === 0) {
      for (let i = 0; i < 4; i++) {
        const a = p === 0 ? 72 : 248;
        const at = a + div((cx - a) * ((i * 10 + tick * 2) % 40), 40);
        rect(at, 114 + i % 2 * 6, 4, 2, tint(p));
      }
    }
  }
  const wobble = abs(s[PULL]) > 25 ? tick % 2 : 0;
  shadowAt(cx, 130, 20, 0x875842);
  pic(CASEART, cx - 20, 104 - wobble, 2, false);
  rect(cx - 6 + div(s[PULL], 8), 114 - wobble, 5, 3, 0xdbeafb);
  if (abs(s[PULL]) > 30) { spray(cx - (s[PULL] > 0 ? 18 : -18), 132, tick % 11, GOLD, 2); }
  if (abs(s[PULL]) >= 3) {
    const way = s[PULL] > 0 ? 1 : -1;
    const tip = cx + way * (5 + div(abs(s[PULL]), 3));
    line(cx, 83, tip, 83, 2, INK);
    line(tip, 83, tip - way * 4, 79, 2, INK);
    line(tip, 83, tip - way * 4, 87, 2, INK);
  }
}
function crownDraw(): void {
  scenery(LAWN, 21, 0);
  flowerBed(1);
  for (let i = 0; i < 8; i++) {
    const x = (tick + i * 89) % 346 - 12;
    pic(LEAFSPRITE, x, 52 + i * 15 + drift(tick + i, 23, 5), 1, div(tick + i, 11) % 2 === 0);
  }
  for (let i = 0; i < 4; i++) {
    line(154 + i, 94, 141 + i, 110, 1, 0xdce9b5);
    line(141 + i, 110, 154 + i, 126, 1, 0xdce9b5);
    line(162 + i, 94, 175 + i, 110, 1, 0xdce9b5);
    line(175 + i, 110, 162 + i, 126, 1, 0xdce9b5);
  }
  for (let i = 0; i < 4; i++) {
    const d = i * 4;
    rect(DESKS[d] + 2, DESKS[d + 1] + 4, DESKS[d + 2], DESKS[d + 3], 0xcdb07e);
    box(DESKS[d], DESKS[d + 1], DESKS[d + 2], DESKS[d + 3], WOOD, INK);
    rect(DESKS[d] + 1, DESKS[d + 1] + 1, DESKS[d + 2] - 2, 3, 0xe0b98f);
    pic(SPRIG, DESKS[d] + 3, DESKS[d + 1], 1, false);
    pic(i % 2 === 0 ? DAISY : RIBBON, DESKS[d] + 17, DESKS[d + 1] + 5, 1, false);
    rect(DESKS[d] + 1, DESKS[d + 1] + 13, 30, 2, 0x965b36);
  }
  // 점수판 바로 밑의 막대가 끝까지 차면 이깁니다.
  for (let p = 0; p < 2; p++) {
    const fill = div(min(REIGN, s[p]) * 156, REIGN);
    rect(p === 0 ? 0 : 162, 21, 158, 5, INK);
    rect(p === 0 ? 1 : 163, 22, 156, 3, 0x6b5a48);
    rect(p === 0 ? 1 : 319 - fill, 22, fill, 3, tint(p));
  }
  if (s[CROWNED] === 0) {
    rect(div(s[KX], 100) - 9, div(s[KY], 100) + 9, 18, 2, DARKWOOD);
    const bounce = ageOf(s[STATE[3] + 4]);
    const rise = bounce < 15 ? wave(bounce, 15, 18) : wave(tick, 32, 4);
    pic(CROWNART, div(s[KX], 100) - 11, div(s[KY], 100) - 8 - rise, 2, false);
    spark(170, div(s[KY], 100) - 9 - rise, wave(tick, 20, 3), WHITE);
    spray(160, div(s[KY], 100), bounce, GOLD, 3);
  }
  for (let k = 0; k < 2; k++) {
    const p = s[CY] <= s[CY + 1] ? k : 1 - k;
    const x = div(glide(CX + p), 100);
    const y = div(glide(CY + p), 100);
    shadowAt(x, y + 7, 14, 0x84a563);
    if (held(p, LEFT) || held(p, RIGHT) || held(p, DOWN) || held(p, UP)) {
      const trail = tick % 9;
      rect(x - s[FACEX + p] * (10 + trail), y + 6 - s[FACEY + p] * (10 + trail), 3, 2, 0xe0e9ac);
    }
    spray(x, y + 7, ageOf(s[STATE[3] + 2 + p]), 0x7c974d, 3);
    const moving = held(p, LEFT) || held(p, RIGHT) || held(p, UP) || held(p, DOWN);
    rect(x - 12, y + 7, 24, 3, tint(p));
    if (p === me && s[REST + p] === 0 && s[STUN + p] === 0) {
      rect(x - 14, y + 5, 2, 5, CHALK);
      rect(x + 12, y + 5, 2, 5, CHALK);
    }
    if (s[STUN + p] > 0) { rect(x - 9, y + 10, 18 - s[STUN + p], 2, REDC); }
    // 돌진을 다시 쓸 때까지 발밑의 띠가 차오릅니다.
    if (s[REST + p] > 0) { rect(x + 12 - div(s[REST + p] * 24, AGAIN), y + 7, div(s[REST + p] * 24, AGAIN), 3, 0xa58f6a); }
    if (s[DASH + p] > 0) {
      for (let i = 1; i < 4; i++) { rect(x - s[FACEX + p] * i * 9 - 3, y - s[FACEY + p] * i * 9 - 3, 6, 6, 0xf7ecd6); }
    }
    pet(p, s[STUN + p] > 0 ? 4 : s[DASH + p] > 0 ? 3 : gait(moving), x, y + 9, 2, s[FACEX + p] > 0);
    if (s[STUN + p] > 0) {
      for (let i = 0; i < 3; i++) { rect(x - 13 + (i * 11 + tick) % 27, y - 16 + (i + div(tick, 4)) % 2 * 2, 3, 3, GOLD); }
    }
    if (s[CROWNED] === p + 1) {
      const jump = s[GUARD] > 24 ? wave(s[GUARD] - 24, 12, 6) : 0;
      const lagX = s[FACEX + p] * div(s[DASH + p], 2);
      pic(CROWNART, x - 11 - lagX, y - 30 - jump, 2, false);
      if (s[GUARD] > 24) { spray(x, y - 9, 36 - s[GUARD], GOLD, 3); }
      spark(x - 7 - lagX, y - 30 - jump, wave(tick, 24, 2), WHITE);
      if (s[GUARD] > 0) { rect(x - 9, max(26, y - 33), div(s[GUARD], 2), 2, CHALK); }
      if (s[GUARD] > 0 && div(tick, 3) % 2 === 0) { rect(x - 16, y - 12, 2, 18, WHITE); rect(x + 14, y - 12, 2, 18, WHITE); }
    }
  }
  if (s[STUN + 1 - me] > 0) { text('뺏었다!', 160, 28, 0xb5552b, 1, 1); } else if (s[STUN + me] > 0) { text('뺏겼다!', 160, 28, REDC, 1, 1); } else { text(s[CROWNED] === 0 ? '왕관을 먼저 집으세요!' : s[CROWNED] === me + 1 ? '도망치세요!' : '쫓아가서 부딪히세요!', 160, 28, INK, 1, 1); }
}
function raceBlock(i: int, x: int, top: int, floor: int, open: boolean): void {
  const kind = s[BLOCKKIND + i];
  // 뛰어넘을 것은 붉은색, 아래로 지나갈 것은 푸른색입니다.
  if (kind === 0) { pic(CASEART, x - 10, floor - 12, 1, false); rect(x - 7, floor - 9, 14, 2, REDC); pic(RIBBON, x - 3, floor - 16, 1, false); }
  if (kind === 1) {
    box(x - 7, top, 14, floor - top - 17, 0xa9d3ee, INK);
    pic(SCREW, x - 2, top + 2, 1, false);
    rect(x + 4, top + 1, 1, 39, WHITE);
    for (let k = 0; k < 6; k++) { rect(x - 6, top + 4 + k * 7, k % 2 === 0 ? 7 : 4, 1, INK); }
    rect(x - 7, floor - 19, 14, 2, BLUE);
  }
  if (kind === 2) {
    for (let k = 0; k < 4; k++) {
      box(x - 11 + k % 2 * 2, floor - 7 - k * 7, 21 - k % 2 * 2, 8, k === 0 ? REDC : k === 1 ? 0xe8913a : k === 2 ? 0xc96b8a : 0xd9534f, INK);
      rect(x - 9 + k % 2 * 2, floor - 3 - k * 7, 17 - k % 2 * 2, 2, WHITE);
      rect(x - 5 + k * 2, floor - 5 - k * 7, 2, 5, 0x975078);
    }
  }
  if (kind === 3) {
    const hop = wave(tick + i, 14, 5);
    shadowAt(x, floor - 1, 6, DARKWOOD);
    pic(BALLART, x - 6, floor - 11 - hop, 1, div(tick, 3) % 2 === 0);
    rect(x - 5, floor - 7 - hop, 8, 2, REDC);
    for (let k = 0; k < 3; k++) { rect(x + 8 + k * 6, floor - 3 - k * 3, 8, 1, WHITE); }
  }
  if (kind === 4) {
    flier(x, floor - 26 + drift(tick, 14, 2), drift(tick + 5, 18, 3), false);
    rect(x - 6, floor - 26, 10, 2, BLUE);
    for (let k = 0; k < 3; k++) { rect(x + 16 + k * 7, floor - 30 + k * 4, 9, 1, WHITE); }
  }
  if (kind > 4) {
    if (open && x > 119 && x < 171) {
      const dt = div(170 - x, 5);
      spray(x, floor - 15, dt, GOLD, 3);
      box(x + dt, floor - 22 - wave(dt, 12, 19), 18, 4, GOLD, INK);
    }
    if (!open) {
      box(x - 9, floor - 17, 18, 18, GOLD, INK);
      rect(x - 1, floor - 16, 3, 16, 0xe8913a);
      rect(x - 8, floor - 10, 16, 3, 0xe8913a);
    } else if (kind === 5) {
      box(x - 9, floor - 9, 18, 10, REDC, INK);
      for (let k = 0; k < 4; k++) { rect(x - 7 + k * 4, floor - 13, 2, 4, INK); }
    } else {
      for (let k = 0; k < 5; k++) { rect(x - 3 + k % 2 * 3, top + k * 4, 5, 2, 0x7d8489); }
      box(x - 9, top + 19, 18, floor - top - 36, BLUE, INK);
      rect(x - 6, floor - 24, 12, 3, WHITE);
    }
  }
}
function raceDraw(): void {
  for (let row = 0; row < 2; row++) {
    const p = row === 1 ? me : 1 - me;
    const top = row === 1 ? 104 : 22;
    const floor = top + 60;
    const at = div(glide(DIST + p), 100);
    const from = at - 70;
    const rush = s[RUSH + p] > 0;
    scenery(HALL, top, div(at, 5));
    pennants(top + 1, div(at, 2));
    for (let i = 0; i < 4; i++) {
      const x = i * 104 - div(at, 3) % 104;
      rect(x, floor - 4, 48, 2, 0xfef3c5);
    }
    rect(0, floor, W, 14, WOOD);
    rect(0, floor, W, 2, INK);
    for (let i = 0; i < 12; i++) { rect(i * 32 - ((from % 32 + 32) % 32), floor + 7, 18, 1, DARKWOOD); }
    const flag = COURSE - from;
    if (flag < W + 20) {
      for (let i = 0; i < 10; i++) { rect(flag + i % 2 * 5, top + 2 + i * 6, 5, 6, INK); rect(flag + 5 - i % 2 * 5, top + 2 + i * 6, 5, 6, WHITE); }
    }
    for (let i = 0; i < BLOCKS; i++) {
      const far = s[BLOCK + i] - at;
      const kind = s[BLOCKKIND + i];
      // 공과 비행기는 이쪽으로 다가와서 더 늦게 나타나고 더 빨리 옵니다.
      const x = 70 + (kind === 3 || kind === 4 ? div(far * 17, 10) : far);
      if (x > -30 && x < W + 30) {
        raceBlock(i, x, top, floor, far <= PEEK);
        if (row === 1 && i >= s[NEXT + p] && x > 0 && x < W - 14 && (kind < 5 || far <= PEEK)) {
          const twice = kind === 2;
          box(x - (twice ? 13 : 7), floor + 2, twice ? 27 : 15, 12, i === s[NEXT + p] && racePrompt(i) ? GOLD : CARD, INK);
          text(twice ? '↑↑' : kind === 0 || kind === 3 || kind === 5 ? '↑' : '↓', x, floor + 3, INK, 1, 0);
        }
      }
    }
    const up = div(glide(RISE + p), 100);
    shadowAt(70, floor - 1, max(6, 14 - div(up, 4)), DARKWOOD);
    if (s[STATE[4] + p + 2] > 0) { spray(66, floor - 2, 6 - s[STATE[4] + p + 2], 0xb58352, 2); }
    if (s[SLIDE + p] > 0) { spray(54, floor, tick % 9, 0xfbedba, 2); }
    if (s[NICE + p] > 0) { spark(90, floor - 16 - up, wave(s[NICE + p], 14, 4), GOLD); }
    if (s[TRIP + p] > 0) { spray(73, floor - 7, (tick < 300 ? 16 : 22) - s[TRIP + p], REDC, 3); }
    if (rush) { for (let i = 1; i < 4; i++) { rect(62 - i * 13, floor - 6 - (tick + i * 5) % 18, 12, 2, tint(p)); } }
    pet(p, s[TRIP + p] > 0 || s[SLIDE + p] > 0 ? 4 : s[LEAPS + p] > 0 ? 3 : 1 + div(tick, rush ? 2 : 4) % 2, 70, floor + 1 - up, 2, true);
    if (s[LEAPS + p] > 0) { box(68, floor + 2 - up, 5, 5, s[LEAPS + p] === 1 ? GOLD : DARKWOOD, INK); }
    if (s[TRIP + p] > 0) { rect(57, floor - 1, s[STATE[4] + p + 6] - s[TRIP + p], 2, GREEN); }
    if (s[TRIP + p] > 0) { text('꽈당!', 70, top + 10, REDC, 1, 1); } else if (s[NICE + p] > 0) { text('아슬아슬!', 70, top + 8 + div(s[NICE + p], 4), BLUE, 1, 0); }
    box(6, top + 3, 52, 7, CARD, INK);
    rect(7, top + 4, div(s[CHARGE + p], 2), 5, s[CHARGE + p] >= 100 ? (div(tick, 4) % 2 === 0 ? GOLD : 0xe8913a) : 0x8fc3ea);
    if (row === 1 && s[CHARGE + p] >= 100) { text('스페이스 질주!', 64, top + 2, 0xb5552b, 0, 0); }
  }
  box(60, 97, 200, 8, CARD, INK);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    rect(61 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 95, 6, 12, INK);
    rect(62 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 96, 4, 10, tint(p));
  }
}
/** 한 칸을 가는 동안의 자리: 아직 못 온 거리(칸 크기 size의 1/100). */
function lag(beat: int, pace: int, size: int): int { return size * 100 - div((beat * 100 + part) * size, pace); }
function chalkDraw(): void {
  rect(0, 21, W, 159, 0x2c574b);
  for (let i = 0; i < 56; i++) {
    const x = (i * 83 + startSeed % W) % W;
    const y = 24 + i * 53 % 153;
    rect(x, y, 3 + i % 7, 1, 0x356052);
    rect(x - 8, y + 1, 1, 1, 0x50816c);
  }
  for (let j = 0; j < 4; j++) {
    const x = j % 2 === 0 ? 5 : 300;
    const y = j < 2 ? 26 : 158;
    line(x, y, x + 13, y + 11, 1, 0x55846f);
    line(x + 13, y, x, y + 11, 1, 0x55846f);
    if (j % 2 === 0) { rect(x, y + 5, 13, 1, 0x55846f); }
  }
  for (let i = 1; i < 8; i++) { rect(i * 40, 21, 1, 159, 0x33604f); }
  for (let i = 1; i < 4; i++) { rect(0, 20 + i * 40, W, 1, 0x33604f); }
  for (let y = 0; y < CH; y++) {
    for (let x = 0; x < CW; x++) {
      const c = s[BOARD + y * CW + x];
      const head = (x === s[HX] && y === s[HY]) || (x === s[HX + 1] && y === s[HY + 1]);
      if (c === 3) { rect(x * 5, 20 + y * 5, 5, 5, (x + y) % 2 === 0 ? 0xc99668 : 0xbd895a); } else if (c > 0 && !head) { rect(x * 5, 20 + y * 5, 5, 5, tint(c - 1)); rect(x * 5 + 1, 21 + y * 5, 2, 2, WHITE); }
      if (c > 0 && c < 3 && !head) {
        const ax = x * 5;
        const ay = y * 5 + 20;
        rect(ax + (x + y) % 4, ay + 4, 2, 1, c === me + 1 ? 0xcd9c42 : 0x648cbf);
        if (x > 0 && y > 0 && s[BOARD + y * CW + x - 1] === c && s[BOARD + (y - 1) * CW + x] === c) { rect(ax + 1, ay + 1, 3, 3, WHITE); }
        if ((x * 7 + y * 13 + div(tick, 3)) % 41 === 0) { spark(ax + 2, ay + 2, 2, WHITE); }
      }
    }
  }
  // 가장자리를 깜빡이지 않고 지워질 자리를 따라 눈금이 흐릅니다.
  if (s[AGE] > CLOSING - 60 && s[PAUSE] === 0 && s[RING] < 15) {
    const r = s[RING] * 5;
    rect(r, 20 + r, W - r * 2, 2, REDC);
    rect(r, 178 - r, W - r * 2, 2, REDC);
    rect(r, 20 + r, 2, 160 - r * 2, REDC);
    rect(W - 2 - r, 20 + r, 2, 160 - r * 2, REDC);
    for (let i = 0; i < 20; i++) {
      const x = i * 16 + div(tick, 2) % 16;
      if (x >= r && x < W - r - 4) { rect(x, 21 + r, 4, 1, GOLD); rect(x, 178 - r, 4, 1, GOLD); }
    }
  }
  if (s[RING] > 0) {
    const step = s[RING] * 5;
    const x = div((W - step * 2) * (s[AGE] % 30), 30) + step;
    box(x - 6, 20 + step - 5, 13, 5, 0xf0d298, DARKWOOD);
    box(W - x - 6, H - step, 13, 5, 0xf0d298, DARKWOOD);
    for (let j = 0; j < 4; j++) { rect(x - j * 4, 19 + step - j % 3, 2, 1, WHITE); }
  }
  for (let p = 0; p < 2; p++) {
    const late = s[PAUSE] > 0 ? 0 : div(max(0, lag(s[BEAT], chalkPace(), 5)), 100);
    const d = s[DIR + p];
    const x = s[HX + p] * 5 + 2 - DX4[d] * late;
    const y = 22 + s[HY + p] * 5 - DY4[d] * late;
    const hit = (s[CRASH] & (p + 1)) !== 0;
    line(s[HX + p] * 5 + 2 - DX4[d] * 5, 22 + s[HY + p] * 5 - DY4[d] * 5, x, y, 5, tint(p));
    const rest = s[PAUSE];
    const elapsed = (s[CRASH] === 3 ? 22 : 30) - rest;
    const recoil = hit && elapsed < 10 ? wave(elapsed, 10, 4) : 0;
    if (hit) { spray(x, y, elapsed, tint(p), 4); }
    if (rest === 0) {
      const tail = 7 + tick % 5;
      rect(x - DX4[d] * tail, y - DY4[d] * tail + tick % 3, 2, 1, WHITE);
      const turn = ageOf(s[STATE[5] + p]);
      if (turn < 5) { spark(x - DX4[d] * 5, y - DY4[d] * 5, 4 - turn, tint(p)); }
    }
    const spring = rest > 0 && rest < 10 && s[CRASH] === 0 ? wave(rest, 10, 3) : 0;
    pet(p, hit ? 4 : rest > 0 && s[CRASH] !== 0 ? 3 : gait(rest === 0), x - DX4[d] * recoil, y + 7 - DY4[d] * recoil - spring, 1, d === 1);
    if (!hit) {
      const ax = x + DX4[d] * 10;
      const ay = y + DY4[d] * 9;
      for (let j = -1; j < 2; j++) {
        line(ax, ay, ax - 3 * DX4[d] + j * 2 * DY4[d], ay - 3 * DY4[d] + j * 2 * DX4[d], 1, tint(p));
      }
      const room = chalkRoom(p);
      if (p === me && room <= 3) {
        const bx = clamp(2 + (s[HX + p] + DX4[d] * (room + 1)) * 5, 2, W - 3);
        const cy = clamp(22 + (s[HY + p] + DY4[d] * (room + 1)) * 5, 23, H - 3);
        line(bx - 2, cy - 2, bx + 2, cy + 2, 1, REDC);
        line(bx - 2, cy + 2, bx + 2, cy - 2, 1, REDC);
      }
    }
    if (hit) { text('쿵!', clamp(x, 14, 306), max(24, y - 20), WHITE, 1, 1); }
  }
  if (s[PAUSE] > 0 && s[CRASH] === 3) { text('동시에 쿵! 무득점', 160, 90, WHITE, 1, 1); }
  if (s[PAUSE] > 0 && s[CRASH] === 0) {
    text('준비…', 160, 90, WHITE, 1, 1);
    rect(136, 106, min(48, s[PAUSE]), 2, GOLD);
  }
}
function heart(x: int, y: int, c: int): void {
  rect(x, y + 1, 7, 2, c);
  rect(x + 1, y, 2, 1, c);
  rect(x + 4, y, 2, 1, c);
  rect(x + 1, y + 3, 5, 1, c);
  rect(x + 2, y + 4, 3, 1, c);
  rect(x + 3, y + 5, 1, 1, c);
}
function pageDraw(): void {
  const scroll = glide(SCROLL);
  rect(0, 21, W, 159, 0xf4ead2);
  for (let i = 0; i < 9; i++) { rect(0, 30 + (i * 20 - div(scroll, 200) % 20 + 20) % 180, W, 1, 0xe3d6b8); }
  rect(159, 21, 2, 159, 0xe3d6b8);
  for (let side = 0; side < 2; side++) {
    const x = side === 0 ? 0 : 312;
    rect(x, 21, 8, 159, 0xead5ac);
    rect(x + 4, 21, 1, 159, 0xcb9979);
  }
  for (let i = 0; i < 9; i++) {
    const y = 22 + (i * 20 + 180 - div(scroll, 100) % 180) % 180;
    rect(154, y, 12, 2, 0xb78d69);
    rect(156, y, 8, 1, WHITE);
    pic(LEAFSPRITE, 12 + i * 37, 28 + (i * 43 + 160 - div(scroll, 250) % 160) % 160, 1, i % 2 === 0);
  }
  for (let r = 0; r < ROWS; r++) {
    const y = 20 + r * 30 - div(scroll, 100);
    if (y > 16 && y < H) {
      for (let k = 0; k < COLS; k++) {
        const kind = s[PAGE + r * COLS + k];
        const old = s[CREAK + r * COLS + k];
        const x = k * 40 + 2;
        if (kind === 1) {
          box(x, y, 36, 7, BLUE, INK);
          rect(x + 2, y + 1, 32, 1, 0x86b2de);
          rect(x + 3, y + 3, 2, 2, WHITE);
          rect(x + 31, y + 3, 2, 2, WHITE);
          rect(x + 25, y + 7, 5, 4, BLUE);
          rect(x + 25, y + 11, 2, 2, BLUE);
          rect(x + 29, y + 11, 1, 2, BLUE);
        }
        if (kind === 2) {
          if (old >= 12) { spray(x + 18, y + 4, old - 12, WOOD, 2); }
          box(x, y, 36, 5, old > 0 ? 0xf0a04b : 0xe8c88f, INK);
          line(x + 11, y, x + 14, y + 4, 1, INK);
          line(x + 24, y + 4, x + 26, y, 1, INK);
          if (old > 4) { line(x + 18, y, x + 15, y + min(4, div(old, 4)), 1, DARKWOOD); }
          if (old > 17) { line(x + 16, y + 2, x + 22, y + 4, 1, REDC); }
          if (old > 0) { rect(x, y + 5, div(36 * (FOLD - old), FOLD), 2, REDC); }
        }
        if (kind === 1 || kind === 2) { rect(x + 10, y, 16, 1, WHITE); }
        if (kind === 3) {
          box(x, y + 3, 36, 4, REDC, INK);
          rect(x + 16, y - 9, 3, 4, REDC);
          rect(x + 16, y - 4, 3, 2, REDC);
          for (let n = 0; n < 6; n++) { rect(x + 3 + n * 6, y - 3, 1, 6, INK); rect(x + 2 + n * 6, y, 3, 3, 0xcfd3d6); }
          rect(x + 2 + div(tick, 6) % 6 * 6, y, 2, 1, WHITE);
        }
      }
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const x = div(glide(PX + p), 100);
    const y = 20 + div(glide(PY + p) - scroll, 100);
    if (s[PROW + p] > 0) { shadowAt(x, y, 11, DARKWOOD); }
    const sail = s[STATE[6] + 4 + p];
    if (sail > 1 && s[PROW + p] === 0) {
      const wide = 10 + min(6, min(sail, 9 - sail) * 3);
      const top = y - 28 + wave(tick, 8, 1);
      for (let side = 0; side < 2; side++) {
        const j = side * 2 - 1;
        line(x + j * 7, y - 12, x + j * wide, top, 1, INK);
        line(x, top - 4, x + j * wide, top, 5, INK);
        line(x, top - 4, x + j * wide, top, 3, j < 0 ? WHITE : tint(p));
      }
    }
    if (s[STATE[6] + p + 2] > 0) {
      spray(x, y, 7 - s[STATE[6] + p + 2], 0xc79456, 2);
      if (ageOf(s[STATE[6] + p + 20]) < 7 && s[PROW + p] > 0) { spark(x + 13, y - 13, div(s[STATE[6] + p + 2], 2), GOLD); }
    }
    if (s[PDY + p] > 360) {
      for (let j = 0; j < 2; j++) { rect(x - 15 + j * 29, y - 27 - (tick + j * 3) % 7, 1, 8, WHITE); }
    }
    if (s[PSAFE + p] > 0) { spray(x, y - 12, (s[POUCH + p] === 1 ? 30 : 36) - s[PSAFE + p], REDC, 3); }
    const moving = held(p, LEFT) || held(p, RIGHT);
    pet(p, s[PSAFE + p] > 18 ? 4 : s[PROW + p] === 0 ? 3 : gait(moving), x, y + 1, 2, held(p, RIGHT));
    if (s[PSAFE + p] > 0) {
      const shield = div(s[PSAFE + p] + 1, 2);
      rect(x - 20, y - shield, 2, shield, BLUE);
      rect(x + 18, y - shield, 2, shield, BLUE);
    }
    rect(x - 5, y - 26, 10, 2, tint(p));
    if (s[PSAFE + p] > 14) { text(s[POUCH + p] === 1 ? '따끔!' : '놓쳤다!', clamp(x, 24, 296), clamp(y - 42, 32, 150), REDC, 1, 1); }
  }
  rect(0, 21, W, 5, 0x8c4a3a);
  for (let i = 0; i < 20; i++) { rect(i * 16, 26, 8, 3, 0x8c4a3a); }
  rect(0, 177, W, 3, 0x6d5a45);
}
function fishThing(kind: int, x: int, y: int, right: boolean): void {
  if (kind === 1) { pic(CLIPART, x - 3, y - 4, 1, false); }
  if (kind === 2) { pic(CLAMPART, x - 6, y - 5, 1, false); }
  if (kind === 3) {
    const sign = right ? -1 : 1;
    const wag = drift(tick, 4, 2);
    line(x + sign * 5, y, x + sign * 10, y - 2 + wag, 2, 0x386888);
    line(x + sign * 5, y, x + sign * 10, y + 2 + wag, 2, 0x386888);
    pic(FISHART, x - 8, y - 5, 1, right);
    rect(x - 2, y + 2, 5, 1 + tick % 2, 0x76adcb);
  }
  if (kind === 4) { pic(TACKART, x - 4, y - 5, 1, false); }
}
function fishDraw(): void {
  rect(0, 21, W, 32, 0xe7d8bd);
  box(4, 52, 312, 126, 0xcfe4ea, INK);
  scenery(REEF, 58, 0);
  plank(0, 44, W, 10);
  for (let j = 0; j < 6; j++) { rect(j * 57 + 14, 54, 4, 15, DARKWOOD); }
  rect(5, 53, 310, 6, 0xe3f1f4);
  for (let i = 0; i < 14; i++) { rect(5 + (i * 23 + div(tick, 3)) % 308, 57 + i % 3, 9, 1, WHITE); }
  stems(14, 172, 0);
  stems(300, 173, 13);
  for (let i = 0; i < 7; i++) { pic(SHELL, 25 + i * 43, 168 + i % 3, 1, i % 2 === 0); }
  for (let i = 0; i < 9; i++) {
    const rise = (tick + i * 31) % 100;
    rect(20 + i * 34 + div(rise, 16) % 2, 158 - rise, 2, 2, 0xe9f6f9);
  }
  for (let i = 0; i < ITEMS; i++) {
    const o = ITEM + i * IS;
    const fx = div(glide(o), 100);
    const fy = div(fishY(i, tick), 100);
    if (s[o + 3] === 0) {
      if (s[o + 2] === 2) { spark(fx + 4, fy - 5, max(0, 3 - abs((tick + i * 7) % 50 - 25)), GOLD); }
      if (s[o + 2] === 4) { rect(fx - 2, fy - 3, 3, 2, WHITE); }
      if (s[o + 2] === 3) {
        const trail = s[o + 4] > 0 ? -1 : 1;
        rect(fx + trail * 13 - 3, fy, 6, 1, WHITE);
        rect(fx + trail * 16 - 2, fy + 3, 4, 1, WHITE);
      }
      fishThing(s[o + 2], fx, fy, s[o + 4] > 0);
    } else if (s[o + 3] > 0 && s[o + 3] < 15) {
      box(fx - 2, fy - 2, 5, 5, 0xbcd6de, WHITE);
      rect(fx + 4, fy - 9 + div(s[o + 3], 3), 2, 2, WHITE);
    }
  }
  for (let p = 0; p < 2; p++) {
    const ax = p === 0 ? 105 : 215;
    const swing = glide(SWING + p);
    const rod = glide(ROD + p);
    const x = div(hookX(p, swing, rod), 100);
    const y = div(hookY(swing, rod), 100);
    if (s[FMODE + p] !== 0 && y >= 53 && y <= 74) { spray(x, 58, div(y - 53, 2), THEIRS, 3); }
    if (s[MISS + p] > 8) { spray(x, y, 20 - s[MISS + p], REDC, 3); }
    if (s[GOTAT + p] > 18) { spray(ax, 47, 30 - s[GOTAT + p], s[GOT + p] > 0 ? GOLD : REDC, 2); }
    pet(p, s[GOTAT + p] > 0 && s[GOT + p] < 0 ? 4 : s[FMODE + p] === 0 ? 0 : 3, p === 0 ? 72 : 248, 52, 2, p === 0);
    box(p === 0 ? 86 : 212, 38, 22, 5, WOOD, INK);
    disc(ax, 40, 5, DARKWOOD);
    rect(ax - 1 + drift(div(rod, 200), 4, 2), 39, 2, 2, WHITE);
    const load = s[LOAD + p];
    const danger = load > 0 && s[ITEM + (load - 1) * IS + 2] === 4;
    line(ax, 40, x, y - 4, load > 0 ? 2 : 1, load === 0 ? INK : danger ? REDC : CHALK);
    if (p === me && s[FMODE + p] === 0) {
      for (let i = 1; i <= 4; i++) {
        const reach = rod + i * 640;
        rect(div(hookX(p, swing, reach), 100), div(hookY(swing, reach), 100), 2, 2, CHALK);
      }
    }
    if (load > 0) { fishThing(s[ITEM + (load - 1) * IS + 2], x, y + 8, p === 0); }
    box(x - 5, y - 4, 10, 6, REDC, INK);
    rect(x - 4, y + 1, 3, 3, 0xcfd3d6);
    rect(x + 1, y + 1, 3, 3, 0xcfd3d6);
    rect(x - 5, y - 6, 10, 2, tint(p));
    if (s[MISS + p] > 0) { text('같이 잡아서 놓쳤다!', 160, 62, REDC, 1, 1); }
    if (s[GOTAT + p] > 0) { text(s[GOT + p] > 0 ? '+' + str(s[GOT + p]) : '따끔! ' + str(s[GOT + p]), p === 0 ? 29 : 291, 24 + div(s[GOTAT + p], 5), s[GOT + p] > 0 ? BLUE : REDC, 1, 1); }
  }
}
function landHead(path: int, x: int, y: int): boolean { return x === s[HX + path - 1] && y === s[HY + path - 1]; }
function landDraw(): void {
  rect(0, 20, W, 160, 0xf1e6cf);
  for (let y = 0; y < LH; y++) {
    for (let x = 0; x < LW; x++) {
      const i = y * LW + x;
      const land = s[LAND + i];
      const path = s[PATH + i];
      const px0 = x * 8;
      const py0 = 20 + y * 8;
      if (land === 0) {
        rect(px0 + 1, py0, 4, 1, 0xd6c3a6);
        rect(px0, py0 + 2, 1, 3, 0xd6c3a6);
      }
      if (land > 0) {
        const mine = land === me + 1;
        const edge = mine ? 0xd9a62e : 0x5f9bc9;
        rect(px0, py0, 8, 8, mine ? ((x + y) % 2 === 0 ? 0xffe08a : 0xffd970) : ((x + y) % 2 === 0 ? 0xb9dcf5 : 0xa9d3ee));
        if (mine) { line(px0 + 2, py0 + 5, px0 + 5, py0 + 2, 1, 0xffefac); } else { rect(px0 + 3, py0 + 3, 2, 2, 0xe2f5ff); }
        const dist = abs(x - s[STATE[8] + 3 + land]) + abs(y - s[STATE[8] + 5 + land]);
        if (s[LGAINAT + land - 1] > 0 && dist === 30 - s[LGAINAT + land - 1]) { spark(px0 + 4, py0 + 4, 3, WHITE); }
        if (x === 0 || s[LAND + i - 1] !== land) { rect(px0, py0, 1, 8, edge); }
        if (x === LW - 1 || s[LAND + i + 1] !== land) { rect(px0 + 7, py0, 1, 8, edge); }
        if (y === 0 || s[LAND + i - LW] !== land) { rect(px0, py0, 8, 1, edge); }
        if (y === LH - 1 || s[LAND + i + LW] !== land) { rect(px0, py0 + 7, 8, 1, edge); }
      } else if ((x + y) % 2 === 0) { rect(px0, py0, 8, 8, 0xeadcc0); }
      // 앞서 그린 왼쪽·위 칸과 이어서 선이 끊겨 보이지 않게 합니다. 머리는 아래에서 따로 그립니다.
      if (path > 0 && !landHead(path, x, y)) {
        const c = path === me + 1 ? 0xe8913a : BLUE;
        const a = x > 0 && s[PATH + i - 1] === path && !landHead(path, x - 1, y);
        const b = y > 0 && s[PATH + i - LW] === path && !landHead(path, x, y - 1);
        rect(a ? px0 - 2 : px0 + 2, py0 + 2, a ? 8 : 4, 4, c);
        if (b) { rect(px0 + 2, py0 - 2, 4, 6, c); }
        rect(px0 + 2, py0 + 6, 4, 1, 0x886749);
        if (a && b) { disc(px0 + 4, py0 + 4, 3, c); }
        if ((x + y + div(tick, 3)) % 6 === 0) { rect(px0 + 2, py0 + 2, 4, 1, WHITE); }
        if (path === me + 1) { rect(px0 + 3, py0 + 3, 2, 2, WHITE); }
      }
    }
  }
  const ahead = landAhead(me);
  if (ahead >= 0 && s[DIR + me] < 4) {
    const ax = ahead % LW * 8;
    const ay = 20 + div(ahead, LW) * 8;
    const owner = s[PATH + ahead];
    if (owner === me + 1) {
      line(ax, ay, ax + 7, ay + 7, 2, REDC);
    } else if (owner > 0) {
      line(ax, ay, ax + 7, ay + 7, 1, INK);
      line(ax + 7, ay, ax, ay + 7, 1, INK);
    } else {
      rect(ax, ay, 4, 1, CHALK);
      rect(ax, ay, 1, 4, CHALK);
      rect(ax + 4, ay + 7, 4, 1, CHALK);
      rect(ax + 7, ay + 4, 1, 4, CHALK);
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const go = s[LGO + p];
    const late = go > 0 ? div(max(0, lag(s[LBEAT], LPACE, 8)), 100) : 0;
    const d = max(0, go - 1);
    const x = s[HX + p] * 8 + 4 - DX4[d] * late;
    const y = 24 + s[HY + p] * 8 - DY4[d] * late;
    if (s[TRAIL + p] > 0 && go > 0) { line(s[HX + p] * 8 + 4 - DX4[d] * 8, 24 + s[HY + p] * 8 - DY4[d] * 8, x, y, 4, p === me ? 0xe8913a : BLUE); }
    const cutAge = 20 - s[LCUT + p];
    const cx = s[STATE[8] + 8 + p] * 8 + 4;
    const cy = s[STATE[8] + 10 + p] * 8 + 24;
    spray(cx, cy, cutAge, tint(p), 2);
    if (cutAge < 8) {
      line(cx - 8, cy - cutAge, cx - cutAge, cy, 2, REDC);
      line(cx + 8, cy + cutAge, cx + cutAge, cy, 2, REDC);
    }
    if (s[LBRAKE + p] === 2) {
      rect(x - 4, y - 17, 3, 6, GOLD);
      rect(x + 1, y - 17, 3, 6, GOLD);
    }
    if (cutAge < 4 && go === 0) {
      line(x, y, x + div((cx - x) * (4 - cutAge), 4), y + div((cy - y) * (4 - cutAge), 4), 2, tint(p));
    }
    shadowAt(x, y + 5, go > 0 ? 9 : 12, 0xb59769);
    if (go > 0 && s[TRAIL + p] > 0) {
      line(x, y + 3, x - 8 * DX4[d], y + 3 - 8 * DY4[d], 1, WHITE);
      pic(PENCILART, x + (d === 3 ? -12 : 2), y - 9 + wave(tick, 6, 2), 1, d === 3);
    }
    if (go > 0 && s[TRAIL + p] === 0) { rect(x - DX4[d] * 9, y + 4 - DY4[d] * 9, 3, 1, tint(p)); }
    const flinch = cutAge < 7 ? drift(cutAge, 2, 2) : 0;
    pet(p, s[LCUT + p] > 0 ? 4 : s[LGAINAT + p] > 0 ? 3 : gait(go > 0), x + flinch, y + 5 + on(go === 0) * wave(tick, 44, 2), 1, s[DIR + p] === 1);
    spray(s[STATE[8] + 4 + p] * 8 + 4, 24 + s[STATE[8] + 6 + p] * 8, 30 - s[LGAINAT + p], GOLD, 2);
    if (s[LCUT + p] > 0) { text('선이 끊겼다!', clamp(x, 40, 280), max(24, y - 22), REDC, 1, 1); }
    if (s[LGAINAT + p] > 0 && s[LGAIN + p] > 0) { text('+' + str(s[LGAIN + p]) + '칸', clamp(x, 24, 296), max(24, y - 28 + div(s[LGAINAT + p], 4)), p === me ? 0xb5552b : BLUE, 1, 1); }
  }
}
/** 고르는 시간이 얼마나 남았는지. */
function pickBar(left: int, whole: int, y: int): void {
  box(110, y, 100, 6, CARD, INK);
  rect(111, y + 1, div(clamp(left, 0, whole) * 98, whole), 4, left < 45 ? REDC : GOLD);
}
/** 말풍선. 꼬리는 아래에 있습니다. */
function bubble(what: string, x: int, y: int, w: int, c: int): void {
  box(x - div(w, 2), y, w, 17, c, INK);
  rect(x - 2, y + 16, 5, 3, INK);
  rect(x - 1, y + 15, 3, 3, c);
  text(what, x, y + 3, INK, 1, 0);
}
function teacher(x: int, y: int): void {
  const mode = s[TMODE];
  if (mode === 2) {
    pic(TEACHFRONT, x - 27, y - 78, 3, false);
    line(x + 20, y - 34, x + 35, y - 31 + wave(tick, 12, 3), 6, 0x465398);
    line(x + 35, y - 30, x + 44, y - 48, 6, 0x5b6bb0);
    box(x + 42, y - 53, 7, 7, 0xf8d3b0, INK);
    return;
  }
  const sway = mode === 1 ? (div(tick, 2) % 2 === 0 ? 2 : -2) : 0;
  pic(TEACHBACK, x - 27 + sway, y - 78, 3, false);
  if (mode === 0) {
    // 분필을 든 손이 움직이면 쓰는 중입니다.
    const w = tick % 24;
    const hx = x + 34 + (w < 12 ? w : 24 - w);
    const hy = y - 66 + w % 6;
    const elbow = x + 32 + wave(w, 24, 6);
    line(x + 18, y - 36, elbow, y - 42, 6, 0x455591);
    line(elbow, y - 42, hx, hy, 6, 0x5b6bb0);
    rect(hx + 5, hy + w % 10, 2, 2, CARD);
    box(hx - 3, hy - 4, 7, 7, 0xf8d3b0, INK);
    rect(hx + 1, hy - 8, 2, 5, WHITE);
  } else {
    line(x + 18 + sway, y - 36, x + 26 + sway, y - 20, 6, 0x5b6bb0);
    box(x + 23 + sway, y - 21, 7, 7, 0xf8d3b0, INK);
  }
}
function comicDraw(): void {
  const mode = s[TMODE];
  rect(0, 21, W, 159, 0xefe6cf);
  box(2, 29, 28, 63, 0xb5daf0, DARKWOOD);
  rect(14, 30, 2, 61, WHITE);
  rect(3, 60, 26, 2, WHITE);
  disc(302, 46, 12, INK);
  disc(302, 46, 10, CARD);
  line(302, 46, 298, 42, 2, INK);
  line(302, 46, 302 + drift(tick, 150, 6), 39, 1, REDC);
  box(34, 28, 252, 70, CHALK, DARKWOOD);
  box(255, 73, 23, 19, mode === 0 ? 0xcfe8c4 : mode === 1 ? GOLD : 0xffafa4, INK);
  if (mode === 0) {
    for (let i = 0; i < 6; i++) { rect(263 + i, 77 + i, 2, 11 - 2 * i, CHALK); }
  } else if (mode === 1) {
    rect(262, 77, 3, 11, INK);
    rect(268, 77, 3, 11, INK);
  } else { rect(261, 77, 11, 11, INK); }
  rect(35, 97, 250, 3, 0xc99668);
  // 칠판 글씨는 쓰는 만큼 늘어납니다.
  const wrote = div(tick, 9) % 60;
  for (let i = 0; i < wrote; i++) {
    if (i % 10 < 9) { rect(44 + i % 20 * 11 + (i % 20 > 9 ? 10 : 0), 38 + div(i, 20) * 16, 6 + i % 3 * 2, 2, 0x9fc4b5); }
  }
  rect(0, 112, W, 68, 0xd9bd8b);
  rect(0, 112, W, 1, 0xb99a68);
  if (mode === 2) {
    for (let i = 0; i < 24; i++) { rect(160 - 20 - i * 6, 84 + i * 4, 40 + i * 12, 4, i % 2 === 0 ? 0xffe39a : 0xffeab3); }
  }
  plank(0, 158, 320, 22);
  box(57, 89, 21, 8, 0xe09857, INK);
  rect(58, 94, 19, 2, CARD);
  shadowAt(160, 113, 39, 0xbd936b);
  teacher(160, 114);
  if (mode === 1) { bubble('…?', 112, 38, 26, CARD); }
  if (mode === 2) { bubble('거기 !!', 104, 34, 46, 0xffb3a8); }
  for (let p = 0; p < 2; p++) {
    const mine = p === me;
    const x = mine ? 70 : 250;
    const caught = s[CAUGHT + p] > 0;
    const reading = held(p, SPACE) && !caught;
    const fast = comicSpeed(p);
    pet(p, caught ? 4 : reading ? 3 : 0, x, 152, 3, mine);
    box(x - 52, 150, 104, 13, WOOD, INK);
    rect(x - 51, 151, 102, 3, 0xe0b98f);
    rect(x - 44, 163, 8, 17, DARKWOOD);
    rect(x + 36, 163, 8, 17, DARKWOOD);
    if (reading) {
      const opened = ageOf(s[STATE[10] + 1 + p]);
      const page = opened % (10 - fast);
      const by = 139 + max(0, 5 - opened);
      pic(COMICART, x - 15, by, 2, div(tick, 9 - fast * 2) % 2 === 0);
      line(x, by + 8, x + 10 - page * 2, by - wave(page, 10 - fast, 5), 2, WHITE);
      spray(x, by, opened, GOLD, 1);
      for (let i = 0; i < fast; i++) { heart(x + 24 + i * 9, 122 - (tick + i * 6) % 10, REDC); }
    } else if (!caught) { box(x - 17, 134, 34, 18, GREEN, INK); rect(x - 12, 139, 24, 2, WHITE); rect(x - 12, 143, 16, 2, WHITE); }
    // 읽은 쪽은 책상 위에 쌓입니다.
    const pile = min(16, div(s[p], PAGES * 4));
    for (let i = 0; i < pile; i++) { rect(x - 48, 149 - i * 2, 18, 1, i % 2 === 0 ? REDC : WHITE); rect(x - 48, 148 - i * 2, 18, 1, INK); }
    if (caught) {
      const fall = 50 - s[CAUGHT + p];
      if (fall < 18) {
        const fx = x + (mine ? 1 : -1) * (fall * 2 + 9);
        box(fx, 143 - wave(fall, 18, 24), 7 + drift(fall, 4, 3), 6, CARD, REDC);
        spray(x, 144, fall, WHITE, 2);
      }
      box(x - 46, 86, 92, 16, WHITE, REDC);
      text('들켰다! 최대 -4쪽', x, 88, REDC, 1, 0);
      rect(x - 25, 103, s[CAUGHT + p], 2, REDC);
    } else if (reading) {
      text('×' + str(fast), x - 38, 104, 0xb5552b, 1, 1);
      for (let i = 0; i < 4; i++) { box(x - 15 + i * 8, 158, 6, 5, i < fast ? GOLD : CARD, INK); }
    }
  }
  if (s[CAUGHT + me] > 34) { rect(0, 21, W, 3, REDC); rect(0, 177, W, 3, REDC); rect(0, 21, 3, 159, REDC); rect(W - 3, 21, 3, 159, REDC); }
}
const ZONES: string[] = ['칠판', '창문', '바닥'];
function cleanColor(i: int): int { return i === 0 ? 0x3d6d60 : i === 1 ? 0xbfe0f2 : 0xdcb88a; }
function cleanDraw(now: int): void {
  const turn = min(SHIFTS - 1, div(tick, SHIFT));
  const at = tick - turn * SHIFT;
  const shown = at > SEND;
  const run = at - SEND;
  rect(0, 21, W, 159, 0xe9e2cf);
  for (let i = 0; i < 3; i++) {
    const y = 23 + i * 44;
    const took = shown && run > SWEEP * (i + 1) ? s[TOOK + i] : 0;
    const since = run - SWEEP * (i + 1);
    const looking = shown && run > SWEEP * i && since <= 0;
    box(4, y, 312, 42, cleanColor(i), INK);
    if (looking || (shown && since > 0 && since < 10)) { box(5, y + 1, 310, 40, cleanColor(i), GOLD); }
    if (i === 1) { rect(108, y + 2, 2, 38, 0xe8f5fb); rect(210, y + 2, 2, 38, 0xe8f5fb); }
    if (i === 2) { rect(6, y + 14, 308, 1, 0xc9a273); rect(6, y + 28, 308, 1, 0xc9a273); }
    if (i === 0) {
      for (let j = 0; j < 12; j++) { line(50 + j * 19, y + 16, 59 + j * 19, y + 12 + j % 7, 1, 0x639383); }
      rect(6, y + 38, 308, 2, WOOD);
    }
    if (i === 1) {
      for (let j = 0; j < 3; j++) {
        const sx = j * 102 + 18 + wave(tick, 190, 19);
        line(sx, y + 36, sx + 30, y + 5, 3, 0xdaf0fc);
        line(sx + 7, y + 36, sx + 37, y + 5, 1, WHITE);
      }
      for (let j = 0; j < 10; j++) { rect(6 + j * 31, y + 2, 31, 3 + wave(tick + j * 7, 55, 3), 0xeea092); }
    }
    if (i === 2) {
      for (let j = 0; j < 3; j++) { plank(6, y + 2 + 13 * j, 308, 13); }
    }
    const ink = i === 0 ? WHITE : INK;
    text(ZONES[i], 10, y + 15, ink, 0, 1);
    // 먼지는 차지한 쪽으로 쓸려 갑니다.
    const dust = s[DUST + i];
    if (dust === max(s[DUST], max(s[DUST + 1], s[DUST + 2]))) { text('★', 38, y + 4, i === 0 ? GOLD : 0x944516, 1, 0); }
    for (let k = 0; k < 2; k++) {
      const sentHere = shown ? s[WENT + me * 2 + k] === i : u[UPUT + k] === i;
      box(52 + k * 32, y + 3, 9, 5, sentHere ? MINE : CARD, INK);
      if (shown) { box(259 - k * 32, y + 3, 9, 5, s[WENT + (1 - me) * 2 + k] === i ? THEIRS : CARD, INK); }
    }
    const pull = took === 0 || took === 3 ? 0 : min(58, since * 6) * (took === me + 1 ? -1 : 1);
    if (looking) { pic(BROOMART, 112 + wave(run, SWEEP, 77), y + 14 - wave(run, SWEEP, 6), 2, run % SWEEP > div(SWEEP, 2)); }
    if (took === 1 || took === 2) { spray(took === me + 1 ? 93 : 227, y + 26, since - 8, GOLD, 2); }
    if (took === 0 || took === 3 || since < 14) {
      for (let j = 0; j < 6; j++) {
        const a = tick + j * 11;
        rect(160 + pull + drift(a, 17, 24), y + 25 + drift(a + 9, 13, 8), 2, 2, 0x957958);
      }
      for (let k = 0; k < min(7, div(dust + 1, 2)); k++) { pic(DUSTART, 152 + pull + (k % 3 - 1) * 13 + (took === 3 ? drift(since + k * 6, 9, 8) : 0), y + 30 - div(k, 3) * 5 - wave(tick + k * 4, 20, 3), 1, k % 2 === 0); }
    }
    if (took === 1 || took === 2) {
      const mine = took === me + 1;
      text((mine ? '내가 +' : '상대 +') + str(dust), 160, y + 14, mine ? (i === 0 ? GOLD : 0xb5552b) : (i === 0 ? THEIRS : BLUE), 1, 1);
    } else {
      const none = s[PUT + i] + s[PUT + 3 + i] === 0;
      const wide = took === 3 ? (none ? 62 : 92) : 52;
      box(160 - div(wide, 2), y + 3, wide, 15, took === 3 ? 0xf5c6bf : CARD, INK);
      text(took === 3 ? (turn === SHIFTS - 1 ? '무득점' : none ? '다음에 쌓임' : '비김! 다음에 쌓임') : '먼지 ' + str(dust), 160, y + 5, INK, 1, 0);
    }
    if (!shown) { text('?', 268, y + 10, ink, 1, 2); }
  }
  for (let i = 0; i < 3; i++) {
    const y = 23 + i * 44;
    const took = shown && run > SWEEP * (i + 1) ? s[TOOK + i] : 0;
    for (let p = 0; p < 2; p++) {
      const mine = p === me;
      for (let k = 0; k < CREW; k++) {
        const place = shown ? s[WENT + p * 2 + k] : mine ? u[UPUT + k] : -1;
        if (place === i) {
          // 상대의 펫은 공개될 때 옆에서 걸어 들어옵니다.
          const walk = mine || !shown ? 0 : div(2 * max(0, 15 - run) * max(0, 15 - run), 5);
          const x = 62 + k * 32 - walk;
          if (mine && !shown && u[ULANE] === k) {
            rect(x - 15, y + 37, 30, 4, REDC);
            rect(x - 14, y + 38, 28, 2, GOLD);
          }
          const a = mine && !shown && u[UCREWAT + k] > 0 ? clamp(myTick + 1 - u[UCREWAT + k], 0, 8) : 8;
          const fy = y + 39 + div((u[UCREWFROM + k] - i) * 44 * (8 - a) * (8 - a), 64);
          const fx = mine ? x : W - x;
          shadowAt(fx, fy - 2, 12 - wave(a, 8, 5), i === 0 ? 0x244438 : 0x998978);
          pet(p, took === p + 1 ? 3 : took > 0 && took !== 3 ? 4 : walk > 0 || a < 8 ? gait(true) : 0, fx, fy - wave(a, 8, 7), 2, mine);
          if (took === p + 1) { spark(fx + 13, y + 10, wave(run, 14, 4), GOLD); }
        }
      }
    }
  }
  text(str(turn + 1) + '/' + str(SHIFTS), 8, 158, INK, 0, 0);
  if (shown) { text(run <= SWEEP * 3 ? '누가 더 많이 보냈을까?' : '이번에 나 +' + str(cleanGot(me)) + ' · 상대 +' + str(cleanGot(1 - me)), 160, 159, INK, 1, 1); } else {
    text('펫 두 마리를 어디로 보낼까?', 160, 156, INK, 1, 1);
    pickBar(SEND - now % SHIFT, SEND, 172);
  }
}
/** 이번 차례에 얻은 먼지. */
function cleanGot(p: int): int {
  let got = 0;
  for (let i = 0; i < 3; i++) { got += s[TOOK + i] === p + 1 ? s[DUST + i] : 0; }
  return got;
}
function thing(i: int, x: int, y: int, scale: int): void {
  if (i === 0) { pic(PENCILART, x, y, scale, false); }
  if (i === 1) { pic(ERASERART, x + scale, y + 4 * scale, scale, false); }
  if (i === 2) { pic(RULERART, x, y, scale, false); }
  if (i === 3) { pic(SCISSORSART, x, y, scale, false); }
  if (i === 4) { pic(GLUEART, x, y, scale, false); }
  if (i === 5) { pic(TAPEART, x, y, scale, false); }
  if (i === 6) { pic(CUPART, x, y, scale, false); }
  if (i === 7) { pic(STAPLERART, x, y, scale, false); }
}
function stationery(i: int, x: int, y: int, live: boolean): void {
  const t = tick + i * 9;
  shadowAt(x + 12, y + 23, 10, 0xc8ae87);
  thing(i, x, y, 2);
  if (!live) { return; }
  if (i === 0) { line(x, y + 22, x + wave(t, 28, 14), y + 20, 1, INK); }
  if (i === 1) { rect(x + t % 17, y + 19 + t % 3, 3, 2, REDC); }
  if (i === 2) { spark(x + t % 22, y + 21 - t % 22, 2, WHITE); }
  if (i === 3) { line(x + 11, y + 12, x + 20 - wave(t, 23, 6), y + 2, 2, 0x759ab3); disc(x + 11, y + 12, 2, GOLD); }
  if (i === 4) { box(x + 7, y + 3 - wave(t, 32, 5), 10, 5, REDC, INK); }
  if (i === 5) { rect(x + 10 + drift(t, 8, 5), y + 10 + drift(t + 4, 8, 5), 3, 3, WHITE); }
  if (i === 6) { line(x + 9, y + 4, x + 9 + drift(t, 9, 3), y - 3, 2, WHITE); }
  if (i === 7) { line(x + 20, y + 14, x + 3, y + 7 + wave(t, 24, 6), 4, REDC); }
}
function memoryCellX(k: int): int { return 23 + k % 6 * 46; }
function memoryCellY(k: int): int { return 27 + div(k, 6) * 46; }
function memoryDraw(now: int): void {
  rect(0, 21, W, 159, 0xe7d8bd);
  plank(0, 21, W, 159);
  rect(20, 26, 284, 97, DARKWOOD);
  box(18, 23, 284, 97, WOOD, INK);
  const review = now >= VIEW && now < u[UREVIEW] && now < s[DUE] && tick <= s[DUE] && u[USENT] === 0;
  const looking = now < VIEW || review;
  const done = tick > s[DUE];
  const c = u[UCURSOR];
  let answer = s[ANSWER + me]; // 채점할 때는 낸 답을 보입니다: 다시 들어와 놓던 자리가 비어 있어도 같습니다.
  for (let k = 0; k < SPOTS; k++) {
    box(memoryCellX(k), memoryCellY(k), 44, 44, k < 6 ? 0xf3e4c6 : 0xe2ebd9, DARKWOOD);
    rect(memoryCellX(k) + 1, memoryCellY(k) + 1, 42, 2, 0xc7b393);
    rect(memoryCellX(k) + 1, memoryCellY(k) + 41, 42, 2, CARD);
    if (k < 6) { text(str(k + 1), memoryCellX(k) + 5, memoryCellY(k) + 4, 0x735434, 0, 0); }
  }
  let placed = 0;
  for (let i = 0; i < THINGS; i++) {
    const spot = s[SPOT + i];
    if (looking) { stationery(i, memoryCellX(spot) + 10, memoryCellY(spot) + 10, true); } else {
      const at = (done ? answer % 13 : u[UPLACE + i]) - 1;
      answer = div(answer, 13);
      if (at >= 0) {
        placed += 1;
        if (done) { box(memoryCellX(at), memoryCellY(at), 44, 44, at === spot ? 0xcfe8c4 : 0xf5c6bf, INK); }
        const age = !done && u[UDROPTIME] > 0 && u[UDROPPED] === at ? clamp(myTick + 1 - u[UDROPTIME], 0, 9) : 9;
        stationery(i, memoryCellX(at) + 10, memoryCellY(at) + 10 - wave(age, 9, 5), false);
        if (age < 9) { spray(memoryCellX(at) + 22, memoryCellY(at) + 31, age, GOLD, 1); }
        if (done && at === spot) { spark(memoryCellX(at) + 9, memoryCellY(at) + 10, wave(tick - s[DUE] - i * 3, 26, 5), GOLD); }
        if (done) {
          const ax = memoryCellX(at) + 33;
          const ay = memoryCellY(at) + 36;
          if (at === spot) {
            line(ax - 2, ay, ax + 1, ay + 3, 2, CHALK);
            line(ax + 1, ay + 3, ax + 7, ay - 4, 2, CHALK);
          } else { line(ax, ay + 3, ax + 6, ay - 4, 2, REDC); }
        }
      } else if (!done) {
        box(32 + i * 32, 122, 31, 28, u[UHAND] === i + 1 ? GOLD : CARD, INK);
        thing(i, 36 + i * 32, 124, 2);
      }
    }
  }
  if (looking) {
    text(review ? '다시 보기' : '자리를 외우세요!', 160, 128, INK, 1, 1);
    const until = review ? u[UREVIEW] : VIEW;
    text(str(div(until - now + 29, 30)), 160, 144, REDC, 1, 2);
    return;
  }
  if (done) {
    text('나 ' + str(s[me]) + '개 · 상대 ' + str(s[1 - me]) + '개', 160, 130, INK, 1, 1);
    if (s[me] === s[1 - me]) { text(s[HANDED] === s[HANDED + 1] ? '똑같아요!' : memoryRank(me) > memoryRank(1 - me) ? '같은 수! 내가 먼저 냈어요' : '같은 수! 상대가 먼저 냈어요', 160, 150, REDC, 1, 1); }
    return;
  }
  const sent = u[USENT] > 0;
  if (!sent && c < SPOTS) {
    const x = memoryCellX(c);
    const y = memoryCellY(c);
    for (let k = 0; k < 3; k++) { rect(x + k, y + k, 44 - k * 2, 1, REDC); rect(x + k, y + 43 - k, 44 - k * 2, 1, REDC); rect(x + k, y + k, 1, 44 - k * 2, REDC); rect(x + 43 - k, y + k, 1, 44 - k * 2, REDC); }
    if (u[UHAND] > 0) {
      const swing = abs((tick * 100 + part) % 2400 - 1200);
      const hover = 4 - div(swing * swing, 360000);
      rect(x + 23, y + 22, 18 - hover, 2, DARKWOOD);
      stationery(u[UHAND] - 1, x + 19, y - 2 - hover, true);
    }
  }
  if (!sent && c >= SPOTS && c < SUBMIT) { box(30 + (c - SPOTS) * 32, 120, 35, 32, u[UPLACE + c - SPOTS] === 0 ? GOLD : CARD, REDC); if (u[UPLACE + c - SPOTS] === 0) { stationery(c - SPOTS, 36 + (c - SPOTS) * 32, 124 - wave(tick, 20, 3), true); } }
  const here = c === SUBMIT && !sent;
  if (here) { box(82, 151, 156, 22, REDC, INK); }
  box(84, 153, 152, 18, sent ? 0xcfe8c4 : placed < THINGS ? 0xffddbe : here ? GOLD : CARD, INK);
  text(sent ? '냈어요! 상대를 기다려요' : placed < THINGS ? '이렇게 제출하기 (' + str(THINGS - placed) + '개 남음)' : '이렇게 제출하기', 160, 157, INK, 1, 0);
  if (s[HANDED + 1 - me] > 0) { text('상대는 냈어요!', 310, 157, REDC, 2, 0); }
  pickBar(s[DUE] - now, PLACE, 173);
}
function planeDraw(now: int): void {
  const turn = min(THROWS - 1, div(tick, FLIGHTS));
  const at = tick - turn * FLIGHTS;
  if (turn >= THROWS - 2) { scenery(DUSK, 20, 0); } else { campus(68); }
  const w = s[WIND + turn];
  cloudBank(div(tick * w, 11), 74, 0xffebd5);
  pic(KITE, 75 + drift(tick, 51, 14), 58 + drift(tick, 24, 6), 2, w < 0);
  for (let j = 0; j < 3; j++) {
    const birdX = (div(tick, 2) + j * 17) % 350 - 15;
    const birdY = 84 - j * 6 + wave(tick + j, 19, 3);
    pic(BIRD, birdX, birdY, 1, false);
    if ((tick + j) % 12 < 6) { line(birdX, birdY + 4, birdX + 7, birdY + 4, 1, WHITE); }
  }
  // 구름과 바람개비가 바람 쪽으로 흐릅니다.
  for (let i = 0; i < 4; i++) {
    const x = ((i * 97 + div(tick * w, 5)) % 380 + 380) % 380 - 30;
    rect(x, 58 + i % 2 * 18, 26, 6, WHITE);
    rect(x + 6, 54 + i % 2 * 18, 14, 4, WHITE);
  }
  rect(0, 156, W, 24, 0xe8dcc6);
  rect(0, 156, W, 2, INK);
  plank(0, 146, 44, 12);
  stems(46, 156, 3);
  stems(314, 156, 5);
  for (let j = 0; j < 4; j++) {
    const gust = ((tick * w + j * 97) % 360 + 360) % 360 - 20;
    rect(gust, 96 + j * 12, abs(w) * 3, 1, WHITE);
  }
  text('바람 ' + (w > 0 ? '→' : '←') + ' ' + str(abs(w)), 160, 24, INK, 1, 1);
  for (let i = 0; i < abs(w); i++) {
    const x = w > 0 ? 164 + i * 14 : 148 - i * 14;
    line(x, 43, x + 8, 43, 2, BLUE);
    line(w > 0 ? x + 8 : x, 43, x + 4, 39, 2, BLUE);
    line(w > 0 ? x + 8 : x, 43, x + 4, 47, 2, BLUE);
  }
  const t = div(planeTarget(min(tick, duration - 1)), 100);
  box(t - 17, 154, 34, 6, REDC, INK);
  rect(t - 11, 155, 22, 4, WHITE);
  const radius = div(BULL, 100);
  rect(t - radius, 155, radius * 2, 4, REDC);
  rect(t, 134, 1, 20, INK);
  const way = turn === 0 ? 0 : at % 120 < 60 ? 1 : -1;
  for (let j = 0; j < 11; j++) { rect(t + j * (way === 0 ? 1 : way), 134 + drift(tick + j, 8, 2), 1, 7, j < 8 ? GOLD : REDC); }
  rect(t - radius, 152, 1, 7, INK);
  rect(t + radius, 152, 1, 7, INK);
  for (let p = 0; p < 2; p++) {
    // 새 차례의 첫 화면에서 직전 착지 결과가 조준판과 겹치지 않게 합니다.
    if (at >= THROW && s[FLY + p] > 0) {
      let x = 2600;
      let y = TOSS;
      let vx = planeRight(s[SENT + p]);
      let vy = planeUp(s[SENT + p]);
      let n = 0;
      while (y < SILL && n <= at - THROW) {
        vx += w;
        vy += 14;
        x += vx;
        y += vy;
        n += 1;
        if (n % 3 === 0 && y > 2200) { rect(div(x, 100), div(y, 100), 2, 2, tint(p)); }
      }
      const ax = div(glide(AX + p), 100);
      const ay = div(glide(AY + p), 100);
      if (p === me && s[FLY + p] === 1) { rect(ax - 4, 151, 9, 2, CHALK); rect(ax - 1, 149, 3, 2, CHALK); }
      const landed = s[FLY + p] === 2;
      const age = landed ? ageOf(s[STATE[13] + p]) : 9999;
      shadowAt(ax, 155, clamp(div(ay, 13), 3, 11), 0xa08c83);
      if (landed) {
        spray(ax, 152, age, tint(p), 2);
        if (s[OFF + p] <= BULL && age < 18) { spark(div(s[STATE[13] + 2 + p], 100), 139, wave(age, 18, 9), GOLD); }
      }
      if (ay > 26) {
        const py = ay - (age < 9 ? wave(age, 9, 5) : 0);
        flier(ax, py, landed ? max(0, 5 - age) : div(vy, 70), true);
        rect(ax - 6, py + 2, 12, 2, tint(p));
        if (!landed) { line(ax - 12, py, ax - 20, py - div(vy, 70), 1, WHITE); }
      } else { rect(ax - 3, 26, 7, 2, tint(p)); rect(ax - 1, 23, 3, 3, tint(p)); }
    }
    if (at >= THROW && s[FLY + p] === 2) { text((p === me ? '나 ' : '상대 ') + (s[OFF + p] <= BULL ? '명중! ' : '') + str(div(s[OFF + p], 100)) + '칸', p === me ? 64 : 256, 163, p === me ? INK : BLUE, 1, 1); }
  }
  if (now - turn * FLIGHTS < THROW) {
    // 바람을 뺀 처음 부분만 보여 줍니다. 나머지는 바람을 보고 어림합니다.
    let x = 2600;
    let y = TOSS;
    const vx = planeRight(u[UANGLE] + u[UPOWER] * 128);
    let vy = planeUp(u[UANGLE] + u[UPOWER] * 128);
    for (let i = 0; i < 26; i++) {
      vy += 14;
      x += vx;
      y += vy;
      if (i % 3 === 2 && y > 2200) { rect(div(x, 100) - 1, div(y, 100) - 1, 3, 3, i < 14 ? 0xb5552b : 0xe8b48a); }
    }
    const pull = div(clamp(at - THROW + 12, 0, 12), 3);
    flier(26 - pull, 112 + pull, -div(u[UANGLE], 10), true);
    box(52, 160, 88, 17, CARD, INK);
    rect(53, 161, div((u[UANGLE] - 20) * 86, 45), 2, BLUE);
    text('↑↓ 각도 ' + str(u[UANGLE]) + '도', 96, 164, INK, 1, 0);
    box(180, 160, 88, 17, CARD, INK);
    rect(181, 161, div(u[UPOWER] * 86, 100), 15, 0xffe08a);
    text('←→ 힘 ' + str(u[UPOWER]), 224, 164, INK, 1, 0);
    pickBar(THROW - (now - turn * FLIGHTS), THROW, 50);
  }
  spray(29, 114, at - THROW, CARD, 2);
  pet(me, at >= THROW && at < THROW + 20 ? 3 : 0, 22, 147, 2, true);
  text(str(turn + 1) + '/' + str(THROWS), 8, 24, INK, 0, 0);
}
/** 포스터 한 장. 내 것은 그대로, 상대 것은 절반 크기입니다. */
function posterSheet(p: int, left: int, top: int, half: int): void {
  const wide = div(200, half);
  const tall = div(140, half);
  rect(left + 1, top + 2, wide + 4, tall + 4, 0x986748);
  box(left - 2, top - 2, wide + 4, tall + 4, WHITE, INK);
  rect(left + div(10, half), top + div(8, half), div(180, half), div(16, half), 0xf7c9a9);
  rect(left + div(30, half), top + div(36, half), div(60, half), div(70, half), 0xd9ecf6);
  rect(left + div(108, half), top + div(36, half), div(62, half), div(44, half), 0xe3efd9);
  rect(left + div(108, half), top + div(90, half), div(62, half), div(6, half), 0xe4dccb);
  rect(left + div(108, half), top + div(102, half), div(44, half), div(6, half), 0xe4dccb);
  rect(left + div(10, half), top + div(118, half), div(180, half), div(14, half), 0xeadff5);
  for (let j = 0; j < 8; j++) {
    rect(left + wide - 8 + j, top + tall - j, 8 - j, 1, 0xe5d1ac);
    rect(left + j, top + 6 - j, 5, 2, 0xd0e4db);
  }
  pic(DAISY, left + div(44, half), top + div(53, half), 3 - half, false);
  pic(KITE, left + div(127, half), top + div(42, half), 3 - half, false);
  const size = half === 1 ? 7 : 4;
  for (let i = 0; i < s[STRIPS + p]; i++) {
    const v = s[STRIP + p * MARKS + i];
    rect(left + div(v % 256, half) - div(size, 2), top + div(div(v, 256), half) - div(size, 2), size, size, p === me ? 0xffe28a : 0xb9dcf0);
    if (half === 1 && (div(tick, 2) + i) % 23 < 3) { rect(left + v % 256 - 2, top + div(v, 256) - 2, 5, 1, WHITE); }
  }
  for (let i = 0; i < STEM + TWIG; i++) {
    const x = left + div(s[TEAR + i * 2], half);
    const y = top + div(s[TEAR + i * 2 + 1], half);
    const mended = (s[COVER + i] & (p + 1)) !== 0;
    if (half === 1 && !mended && i % 4 === 0) { line(x, y, x + i % 5 - 2, y + (i % 8 === 0 ? -4 : 4), 1, 0xae8861); }
    if (half === 1 && mended && i % 4 === 0) { line(x - 1, y - 2, x + 1, y + 2, 1, WHITE); }
    // 찢어진 가장자리는 들쭉날쭉합니다.
    if (mended) { rect(x, y, div(2, half), div(2, half), p === me ? 0xc9962e : 0x5f9bc9); } else if (half === 1) { rect(x - 1, y - 1 + i % 2, 4, 3, 0x5c4636); rect(x + i % 3 - 1, y - 2 + i % 2 * 4, 2, 1, 0xb8a48c); } else { rect(x, y, 2, 1, 0x5c4636); }
  }
  for (let i = 0; i < WORDS; i++) {
    const w = WORD + i * 3;
    const x = left + div(s[w], half);
    const y = top + div(s[w + 1], half);
    const hidden = (s[w + 2] & (p + 1)) !== 0;
    if (half === 1) {
      if (hidden) { box(x - 7, y - 7, 14, 14, 0xf5c6bf, REDC); disc(x - 5, y + 4, 3, 0xd89291); disc(x - 8, y, 1, REDC); }
      if (wordNear(w)) {
        rect(x - 8, y - 8, 17, 1, REDC);
        rect(x - 8, y + 8, 17, 1, REDC);
        rect(x - 8, y - 8, 1, 17, REDC);
        rect(x + 8, y - 8, 1, 17, REDC);
      }
      text(LETTERS[i], x, y - 6, hidden ? REDC : INK, 1, 0);
    } else { rect(x - 2, y - 2, 4, 4, hidden ? REDC : 0x9a8b78); }
  }
  const tx = left + div(div(glide(TX + p), half), 100);
  const ty = top + div(div(glide(TY + p), half), 100);
  if (half === 1) {
    const stick = held(p, SPACE) && s[TAPE + p] > 0;
    const reach = stick ? 6 : 10;
    const spin = div(TAPES - s[TAPE + p], 70);
    const hx = tx + 3 - div(s[TVX + p], 47);
    const hy = ty - reach - 9 - div(s[TVY + p], 50);
    shadowAt(tx, ty + 4, 5, 0xb49a7a);
    if (!stick) { line(tx, ty, tx + drift(tick, 12, 4), ty - 6, 2, GOLD); }
    pic(TAPEART, hx, hy, 1, false);
    rect(hx + 5 + drift(spin, 6, 4), hy + 5 + drift(spin + 3, 6, 4), 2, 2, WHITE);
    spray(left + div(s[STATE[14] + 2 + p], 100), top + div(s[STATE[14] + 4 + p], 100), ageOf(s[STATE[14] + p]), GOLD, 1);
    line(tx, ty, hx + 3, hy + 9, stick ? 2 : 1, INK);
    const valid = s[TAPE + p] > 0 && repairGap() <= 3 && !wordRisk();
    box(tx - 3, ty - 3, 7, 7, valid ? 0x92edac : stick ? GOLD : WHITE, valid ? CHALK : stick ? 0xb5552b : INK);
    rect(tx, ty, 1, 1, REDC);
  } else { box(tx - 2, ty - 2, 5, 5, THEIRS, INK); }
}
function posterDraw(): void {
  for (let i = 0; i < 6; i++) { plank(0, 21 + i * 27, W, 27); }
  pic(PENCILART, 298, 149, 2, false);
  pic(CLAMPART, 223, 23, 1, false);
  pic(RULERART, 299, 22, 1, true);
  const them = 1 - me;
  posterSheet(me, 8, 26, 1);
  posterSheet(them, 214, 40, 2);
  text('상대 ' + finalText(them), 264, 116, INK, 1, 0);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? me : them;
    const left = k === 0 ? 6 : 212;
    const wide = k === 0 ? 204 : 104;
    const y = k === 0 ? 170 : 130;
    box(left, y, wide, 8, CARD, INK);
    rect(left + 1, y + 1, div(div(s[TAPE + p], 100) * (wide - 2), div(TAPES, 100)), 6, s[TAPE + p] < div(TAPES, 10) ? REDC : tint(p));
  }
  text('남은 테이프', 264, 142, INK, 1, 0);
  if (s[MENDED + me] > 120) {
    const bonus = div(s[TAPE + me], 600);
    text('절약 +' + str(div(bonus, 10)) + '.' + str(bonus % 10), 264, 24, CHALK, 1, 0);
  }
  if (s[HIDDEN + me] > 0) { text('글자 ' + str(s[HIDDEN + me]) + '개 가림', 264, 158, REDC, 1, 0); }
}
const LETTERS: string[] = ['우', '리', '반', '공', '부', '친', '구', '들'];
/** 목도리: 0 민무늬, 1 줄무늬, 2 방울무늬. 색뿐 아니라 무늬로도 구별됩니다. */
function scarf(kind: int, x: int, y: int, scale: int): void {
  const cloth = kind === 0 ? REDC : kind === 1 ? BLUE : GREEN;
  rect(x - 6 * scale, y + 2 * scale, 12 * scale, 1, INK);
  rect(x - 6 * scale, y, 12 * scale, 2 * scale, cloth);
  rect(x + 2 * scale, y + 2 * scale, 3 * scale, 3 * scale, cloth);
  for (let i = 0; i < 3; i++) {
    if (kind === 1) { rect(x + (i * 4 - 5) * scale, y, scale, 2 * scale, WHITE); }
    if (kind === 2) { rect(x + (i * 4 - 5) * scale, y + scale * (i % 2), scale, scale, GOLD); }
  }
}
function rollDraw(now: int): void {
  const turn = min(ROLLS - 1, div(tick, ROLL));
  const at = tick - turn * ROLL;
  const want = s[CLASS + turn];
  const many = rollCrowd(turn);
  const showing = at > CALL;
  scenery(LAWN, 20, 0);
  flowerBed(turn);
  cloudBank(div(tick, 4), 62, CARD);
  stems(2, 175, turn);
  stems(309, 165, 7);
  const bx = 160 + drift(tick, 143, 135);
  const by = 68 + drift(tick, 28, 9);
  disc(bx, by, 2, INK);
  rect(bx - 5, by - 3, 4, 2 + wave(tick, 9, 3), GOLD);
  rect(bx + 2, by - 3, 4, 2 + wave(tick, 9, 3), REDC);
  for (let i = 0; i < 40; i++) { rect((i * 83 + 11) % 316, 58 + (i * 47) % 118, 4, 1, 0xcfdcb6); }
  // 아래쪽 펫이 앞에 옵니다.
  const line2 = zeros(FLOCK);
  for (let i = 0; i < many; i++) {
    let k = i;
    while (k > 0 && s[CROWD + line2[k - 1] * 5 + 1] > s[CROWD + i * 5 + 1]) { line2[k] = line2[k - 1]; k -= 1; }
    line2[k] = i;
  }
  for (let pass = 0; pass < 2; pass++) {
    if (pass === 1 && showing) {
      // 정답이 아닌 펫은 흐려지고 정답인 펫만 또렷이 남습니다.
      for (let y = 21; y < H; y++) {
        for (let x = y % 2; x < W; x++) {
          if ((x + y) % 2 === 0) { px[y * W + x] = 0xe4ecd2; }
        }
      }
    }
    let n = 0;
    for (let k = 0; k < many; k++) {
      const i = line2[k];
      const o = CROWD + i * 5;
      const right = s[o + 4] === want;
      if (pass === (showing && right ? 1 : 0)) {
        const x = div(glide(o), 100);
        const y = div(glide(o + 1), 100);
        const beat = tick + i * 11;
        const pace = 8 - div(abs(s[o + 2]), 35);
        const hop = at - CALL - (n + 1) * 7;
        const lift = showing ? (right ? (hop >= 0 && hop < 13 ? wave(hop, 13, 8) : 0) : -2) : wave(beat, pace, 2);
        const tail = s[o + 2] > 0 ? -1 : 1;
        const cloth = s[o + 4] === 0 ? REDC : s[o + 4] === 1 ? BLUE : GREEN;
        const fy = y - lift - 9;
        shadowAt(x, y - 1, 12 - div(lift, 2), 0x7a9963);
        pet(i % 2, showing ? (right ? 3 : 0) : 1 + div(beat, pace) % 2, x, y - lift, 2, tail < 0);
        line(x + tail * 8, fy + 2, x + tail * (16 + div(abs(s[o + 2]), 36)), fy - 2 + drift(beat, pace, 3), 3, cloth);
        line(x + tail * 8, fy + 2, x + tail * 16, fy + 3 + drift(beat + 3, pace, 2), 2, cloth);
        scarf(s[o + 4], x, fy, 2);
        disc(x + tail * 10, fy + 2, 3, INK);
        disc(x + tail * 10, fy + 2, 2, cloth);
        if (showing && right) { spray(x, fy - 4, hop, GOLD, 1); }
        if (!showing && beat % 19 < 5) { rect(x + tail * 11, y - beat % 19, 3, 1, CARD); }
        if (showing && right) {
          n += 1;
          const top = max(53, y - 46);
          if (at - CALL > n * 7) { box(x - 9, top, 18, 16, GOLD, INK); text(str(n), x, top + 2, INK, 1, 1); }
        }
      }
    }
  }
  box(4, 23, 116, 29, CARD, INK);
  scarf(want, 24, 32, 3);
  text('이 목도리만', 80, 26, INK, 1, 0);
  text(want === 0 ? '빨강 민무늬' : want === 1 ? '파랑 줄무늬' : '초록 방울', 80, 38, INK, 1, 0);
  const sent = u[USENT] > 0;
  box(126, 23, 112, 22, sent || showing ? CARD : GOLD, INK);
  if (sent && !showing) {
    box(131, 28, 7, 7, CARD, INK);
    rect(129, 32, 11, 8, CHALK);
    rect(134, 34, 1, 4, WHITE);
  }
  text(showing ? '정답 ' + str(s[RIGHTS + turn]) + '마리' : str(u[UCOUNT]) + '마리' + (sent ? ' 결정!' : ''), 182, 28, showing ? REDC : INK, 1, 1);
  text(str(turn + 1) + '/' + str(ROLLS), 312, 25, INK, 2, 0);
  if (showing) {
    box(60, 156, 200, 20, CARD, INK);
    text('나 ' + str(s[COUNTED + me]) + rollGain(me, turn) + ' · 상대 ' + str(s[COUNTED + 1 - me]) + rollGain(1 - me, turn), 160, 160, INK, 1, 1);
  } else {
    box(126, 46, 112, 6, CARD, INK);
    const left = CALL - (now - turn * ROLL);
    rect(127, 47, div(clamp(left, 0, CALL) * 110, CALL), 4, left < 90 ? REDC : GOLD);
  }
}
function rollGain(p: int, turn: int): string {
  const off = abs(s[COUNTED + p] - s[RIGHTS + turn]);
  return off === 0 ? '(+2)' : off === 1 ? '(+1)' : '(0)';
}

// ---- 종목 그림 ------------------------------------------------------------------------------------------------
/** 목록에 쓰는 48 × 30칸 그림을 px의 왼쪽 위에 그립니다. */
/** 채운 동그라미. */
function disc(x: int, y: int, r: int, c: int): void {
  for (let j = -r; j <= r; j++) {
    const w = isqrt(r * r - j * j + r);
    rect(x - w, y + j, w * 2 + 1, 1, c);
  }
}
/** 위에서 본 네모 지우개. half는 반쪽 크기, 띠 색으로 주인을 압니다. */
function rubber(x: int, y: int, half: int, band: int): void {
  if (half < 2) { return; }
  rect(x - half + 1, y - half, half * 2 - 2, half * 2, INK);
  rect(x - half, y - half + 1, half * 2, half * 2 - 2, INK);
  rect(x - half + 1, y - half + 1, half * 2 - 2, half * 2 - 2, WHITE);
  rect(x - half + 1, y - div(half, 2), half * 2 - 2, half + 1, band);
  rect(x - half + 1, y + half - 2, half * 2 - 2, 1, 0xd8cdb8);
}
function tumbling(x: int, y: int, radius: int, angle: int, band: int, squash: int): void {
  const cs = sideways(angle);
  const sn = downward(angle);
  for (let j = -radius; j < radius; j++) {
    for (let i = -radius; i < radius; i++) {
      const edge = i === -radius || j === -radius || i === radius - 1 || j === radius - 1;
      const color = edge ? INK : j === radius - 2 ? 0xdbc7bb : abs(j) <= div(radius, 2) ? (i === 2 || j === -3 ? CARD : band) : WHITE;
      rect(x + div((i * cs - j * sn) * (8 + squash), 8000), y + div((j * cs + i * sn) * (8 - squash), 8000), 2, 2, color);
    }
  }
}
function rubberDraw(): void {
  rect(0, 21, W, 159, 0xd9c7a6);
  for (let i = 0; i < 8; i++) { rect(0, 40 + i * 20, W, 1, 0xcbb791); }
  pic(PENCILART, 4, 39, 2, false);
  pic(CLAMPART, 289, 39, 2, true);
  rect(38, 41, 246, 136, 0xb59d73);
  box(37, 34, 246, 140, 0xdfae72, INK);
  rect(38, 35, 244, 2, 0xeec690);
  for (let i = 0; i < 6; i++) { rect(38, 55 + i * 21, 244, 1, 0xd3a065); }
  rect(159, 37, 2, 134, 0xd3a065);
  for (let i = 0; i < 36; i++) {
    const x = 42 + i * 57 % 215;
    const y = 40 + i * 31 % 130;
    rect(x, y, 6 + i % 13, 1, i % 2 === 0 ? 0xeabb81 : 0xd59f64);
    if (i % 7 === 0) { line(x, y, x + 6, y + 3, 1, 0xbf874c); }
  }
  for (let i = 0; i < 4; i++) {
    const x = div(i % 2 === 0 ? DESKL : DESKR, 100);
    const y = div(i < 2 ? DESKT : DESKB, 100);
    rect(x - (i % 2 === 0 ? 0 : 8), y, 9, 1, CHALK);
    rect(x, y - (i < 2 ? 0 : 8), 1, 9, CHALK);
  }
  const turn = s[ETURN];
  const aiming = s[EMOVE] === 0 && s[OVER] === 0;
  for (let i = 0; i < 2; i++) {
    const x = MUGX[s[ELAY] * 2 + i];
    const y = MUGY[s[ELAY] * 2 + i];
    if (x > 0) {
      const hit = ageOf(s[STATE[16] + 6 + i]);
      const handle = i === 0 ? 1 : -1;
      disc(x + handle * 10, y + (hit < 6 ? drift(hit, 2, 2) : 0), 5, INK);
      disc(x + handle * 10, y, 4, WHITE);
      disc(x + handle * 10, y, 2, WOOD);
      disc(x + 1, y + 2, 10, 0xb98a52);
      disc(x, y, 10, INK);
      disc(x, y, 9, 0xe9f1f4);
      disc(x, y, 6, 0x7b5138);
      rect(x - 3, y - 4, 4, 1, 0xa57a5c);
      if (hit < 10) { disc(x, y, 1 + div(hit, 2), 0xe2ae7c); disc(x, y, div(hit, 2), 0x81563b); }
      for (let j = 0; j < 3; j++) { rect(x + drift(tick + j * 9, 15, 4), y - 5 - (tick + j * 5) % 14, 2, 2, CARD); }
    }
  }
  // 겨누는 선: 내 것은 늘 보이고, 상대 것은 상대 차례에만 보입니다.
  for (let p = 0; p < 2; p++) {
    const k = p * RUBS + s[EPICK + p];
    if (s[EOUT + k] === 0 && s[OVER] === 0 && (p === me || turn === p && aiming)) {
      const x = div(s[EX + k], 100);
      const y = div(s[EY + k], 100);
      const now = turn === p && aiming;
      for (let i = 0; i < 6; i++) {
        const far = 13 + i * 6;
        rect(x + div(far * sideways(s[EAIM + p]), 1000) - 1, y + div(far * downward(s[EAIM + p]), 1000) - 1, 3, 3, now ? p === me ? REDC : BLUE : 0xbf8f58);
      }
      if (now) {
        const dx = sideways(s[EAIM + p]);
        const dy = downward(s[EAIM + p]);
        const ax = x + div(dx * 45, 1000);
        const ay = y + div(dy * 45, 1000);
        if (ax >= 40 && ax < 280 && ay >= 40 && ay < 170) {
          line(ax, ay, ax - div(dx * 6 + dy * 4, 1000), ay - div(dy * 6 - dx * 4, 1000), 2, INK);
          line(ax, ay, ax - div(dx * 6 - dy * 4, 1000), ay - div(dy * 6 + dx * 4, 1000), 2, INK);
        }
        disc(x, y, 11, p === me ? REDC : BLUE);
        disc(x, y, 10, 0xf3cf9c);
      }
    }
  }
  for (let k = 0; k < RUBS * 2; k++) {
    const p = div(k, RUBS);
    const gone = s[EOUT + k];
    if (gone === 0) {
      const x = div(glide(EX + k), 100);
      const y = div(glide(EY + k), 100);
      if (x < 55 || x > 265 || y < 52 || y > 156) { rect(x - 7, y + 8, 14, 2, REDC); }
      if (s[EMOVE] > 0) { line(x, y, x - div(s[EDX + k], 45), y - div(s[EDY + k], 45), 2, tint(p)); }
    }
    if (gone < 14) {
      const rx = div(glide(EX + k), 100);
      const ry = div(glide(EY + k), 100);
      const age = ageOf(s[STATE[16] + k]);
      const spin = s[STATE[16] + 10 + k];
      if (s[DUELPOWER] > 0 && aiming && turn === p && k === p * RUBS + s[EPICK + p]) {
        const flare = wave(tick, 15, 2 + div(s[DUELPOWER], 70));
        spark(rx - 10, ry - 8, flare, GOLD);
        spark(rx + 10, ry + 8, flare, WHITE);
      }
      if (gone === 0 && s[DUELPOWER] > 0 && s[EMOVE] > 0 && abs(s[EDX + k]) + abs(s[EDY + k]) > 300) {
        const trail = 2 + div(s[DUELPOWER], 56);
        for (let j = 0; j < trail; j++) {
          rect(rx - div(s[EDX + k] * (j + 3), 140), ry - div(s[EDY + k] * (j + 3), 140) + drift(tick + j, 5, 3), 4, 2, GOLD);
        }
      }
      if (gone === 0) { shadowAt(rx, ry + 7, 8, 0xb77b44); }
      tumbling(rx, ry + div(gone * gone, 14), 8 - div(gone, 2), (spin + gone * 17) % 360, tint(p), age < 5 ? 2 - div(age, 2) : 0);
      if (s[EMOVE] > 0 && gone === 0 && abs(s[EDX + k]) + abs(s[EDY + k]) > 210) {
        rect(rx - div(s[EDX + k], 39), ry - div(s[EDY + k], 39) + tick % 6, 3, 2, WHITE);
      }
    }
  }
  if (s[EHIT + 2] > 0 && tick - s[EHIT + 2] < 6) {
    const x = div(s[EHIT], 100);
    const y = div(s[EHIT + 1], 100);
    spray(x, y, tick - s[EHIT + 2], GOLD, 2);
    const r = 4 + tick - s[EHIT + 2];
    line(x - r, y, x - r + 3, y, 1, WHITE);
    line(x + r - 3, y, x + r, y, 1, WHITE);
    line(x, y - r, x, y - r + 3, 1, WHITE);
    line(x, y + r - 3, x, y + r, 1, WHITE);
  }
  // 양옆에는 펫과 따먹은 지우개.
  for (let p = 0; p < 2; p++) {
    const x = p === 0 ? 18 : W - 18;
    pet(p, s[OVER] === p + 1 ? 3 : 0, x, 172, 2, p === 0);
    for (let i = 0; i < RUBS; i++) {
      box(x - 9, 113 - i * 21, 18, 18, 0xcbb791, 0xb59d73);
      if (i < s[p]) { rubber(x, 122 - i * 21, 8, tint(1 - p)); }
    }
  }
  if (aiming) {
    const x = turn === 0 ? 38 : 182;
    rect(x, 26, div(100 * s[ECLOCK], FLICK), 4, s[ECLOCK] < 75 ? REDC : tint(turn));
    text(turn === me ? '내 차례' : '상대 차례', turn === 0 ? 150 : 170, 22, INK, turn === 0 ? 0 : 2, 0);
    if (s[ECHARGE] > 0) {
      const k = turn * RUBS + s[EPICK + turn];
      const g = gauge(s[ECHARGE]);
      const y = div(s[EY + k], 100);
      const bar = div(s[EX + k], 100) - 17;
      box(bar, y > 60 ? y - 23 : y + 15, 34, 8, CARD, INK);
      const fill = div(g * 32, 100); // 둘째 사람 화면은 뒤집히므로 늘 왼쪽부터 차게 합니다
      rect(me === 1 ? bar + 33 - fill : bar + 1, (y > 60 ? y - 23 : y + 15) + 1, fill, 6, g > 80 ? REDC : g > 45 ? 0xe8913a : GREEN);
    }
  }
}

const BOOKC: int[] = [0xfbf1dc, 0x6fb7dd, 0xf2c23e, 0x9a7cc0, 0x5fa566, 0xd9605a, 0x4a72b8, 0xe58a35, 0xb3a796];
/** 책등 한 칸. */
function spine(x: int, y: int, c: int): void {
  const dark = (c >> 17 & 127) * 65536 + (c >> 9 & 127) * 256 + (c >> 1 & 127);
  rect(x, y, 8, 8, dark);
  rect(x, y, 7, 7, c);
  rect(x + 1, y + 1, 5, 1, WHITE);
  rect(x + 1, y + 4, 5, 1, dark);
  if (c === BOOKC[8]) {
    line(x + 1, y + 2, x + 5, y + 6, 1, dark);
    line(x + 5, y + 2, x + 1, y + 6, 1, dark);
  } else if ((c & 1) === 0) { rect(x + 2, y + 2, 1, 5, GOLD); } else { rect(x + 4, y + 5, 2, 2, CARD); }
}
function booksPiece(kind: int, turn: int, x: int, y: int, c: int, ghost: boolean): void {
  for (let i = 0; i < 4; i++) {
    const cell = bookCell(kind, turn, i);
    const cx = x + cell % 4 * 8;
    const cy = y + div(cell, 4) * 8;
    if (cy >= 25) {
      if (ghost) { rect(cx, cy, 7, 7, c); rect(cx + 1, cy + 1, 5, 5, BOOKC[0]); } else { spine(cx, cy, c); }
    }
  }
}
function booksComing(p: int): int {
  let come = 0;
  for (let i = 0; i < 8; i++) { come += s[BKQUEUE + p * 8 + i]; }
  return come;
}
function booksShelf(p: int, left: int): void {
  const top = 27;
  const settle = ageOf(s[STATE[9] + 14 + p]);
  const shaken = s[BKROSE + p] > 0 && tick - s[BKROSE + p] < 5 ? tick % 2 : 0;
  box(left - 5, top - 4, 90, 153, DARKWOOD, INK);
  rect(left - 4, top - 3, 88, 1, WOOD);
  rect(left - 1, top - 1, 82, 146, INK);
  rect(left, top, 80, 144, BOOKC[0]);
  for (let y = 0; y < 18; y++) { rect(left, top + y * 8 + 7, 80, 1, 0xeee0c2); }
  for (let y = 2; y < SHELFH; y++) {
    const bright = s[BKFLASH + p] > 0 && booksRowFull(p, y);
    let empty = 0;
    for (let x = 0; x < SHELFW; x++) {
      const c = s[BKGRID + (p * SHELFH + y) * SHELFW + x];
      if (c === 0) { empty += 1; }
      if (c > 0) {
        const fall = clamp(8 - settle + x % 3, 0, 8);
        const lift = min((y - 2) * 8, div(fall * fall, 5));
        const px0 = left + x * 8;
        const py0 = top + (y - 2) * 8 - shaken - lift;
        spine(px0, py0, bright && s[BKFLASH + p] % 4 < 2 ? WHITE : BOOKC[c]);
        if (bright && s[BKEND + p] === y * SHELFW + x + 1) {
          const enter = div(s[BKFLASH + p] * s[BKFLASH + p], 6);
          box(px0, py0 - enter, 7, 8, GOLD, INK);
          rect(px0 + 2, py0 - enter + 1, 1, 5, WHITE);
          rect(px0 + 2, py0 - enter + 5, 4, 1, WHITE);
        }
      }
    }
    if (bright) {
      const sweepX = left + (8 - s[BKFLASH + p]) * 10;
      rect(sweepX, top + (y - 2) * 8, 9, 7, GOLD);
      spray(sweepX, top + (y - 2) * 8, 8 - s[BKFLASH + p], CARD, 1);
    }
    if (empty === 1) { rect(left - 4, top + (y - 2) * 8, 3, 7, GOLD); }
  }
  rect(left - 4, top + 24, 5, 2, REDC);
  rect(left + 79, top + 24, 5, 2, REDC);
  if (settle < 12) {
    spray(left + 40, top + 140, settle, GOLD, 3);
    line(left, top + 143 - settle * 11, left + 79, top + 143 - settle * 11, 1, WHITE);
  }
  if (s[BKFLASH + p] === 0 && s[BKFULL + p] === 0) {
    if (s[BKLAND + p] > 0) { rect(left, top + 145, div(80 * (bookLock() - s[BKLAND + p]), bookLock()), 2, REDC); }
    const x = left + s[BKX + p] * 8;
    if (p === me) { booksPiece(s[BKKIND + p], s[BKTURN + p], x, top + (booksFloor(p) - 2) * 8, 0xb9a88c, true); }
    const turnAge = ageOf(s[STATE[9] + 8 + p]);
    const swing = turnAge < 5 ? drift(turnAge, 2, 1) : 0;
    booksPiece(s[BKKIND + p], s[BKTURN + p], x + swing, top + (s[BKY + p] - 2) * 8, BOOKC[s[BKKIND + p] + 1], false);
  }
  const landAge = ageOf(s[STATE[9] + 2 + p]);
  spray(left + clamp(s[STATE[9] + 4 + p] * 8 + 12, 4, 76), top + s[STATE[9] + 6 + p] * 8, landAge, WOOD, 2);
  if (s[BKFULL + p] > 0) { box(left - 4, 84, 88, 20, REDC, INK); text('책장이 넘쳤어요', left + 40, 88, WHITE, 1, 0); }
  // 곧 올라올 줄: 책장 안쪽 기둥에 붉은 눈금으로 쌓입니다.
  const come = booksComing(p);
  const post = p === me ? left + 87 : left - 12;
  box(post, top + 72, 6, 74, 0xe4d3b3, INK);
  for (let i = 0; i < min(come, 9); i++) { rect(post + 1, top + 138 - i * 8, 4, 7, REDC); }
}
function booksDraw(): void {
  rect(0, 21, W, 159, 0xe9dcc3);
  for (let i = 0; i < 16; i++) { rect(i * 20 + 10, 21, 1, 159, 0xdfcfb1); }
  plank(0, 166, W, 14);
  for (let i = 0; i < 5; i++) {
    const y = 48 + i * 23;
    plank(145, y, 30, 5);
    for (let j = 0; j < 5; j++) {
      const high = 9 + (i * 7 + j * 3) % 9;
      box(145 + j * 6, y - high, 6, high, BOOKC[1 + (i + j) % 7], DARKWOOD);
      rect(146 + j * 6, y - 4, 4, 1, CARD);
    }
  }
  pic(LAMP, 153, 21, 2, false);
  pic(DAISY, 157, 156, 1, false);
  for (let j = 0; j < 9; j++) { rect(108 + (j * 13 + div(tick, 6)) % 100, 67 + j * 9 + drift(tick + j, 35, 4), 2, 2, CARD); }
  booksShelf(me, 12);
  booksShelf(1 - me, 228);
  text('다음', 124, 24, INK, 1, 0);
  text('다음', 196, 24, INK, 1, 0);
  for (let p = 0; p < 2; p++) {
    const x = p === me ? 108 : 180;
    box(x, 37, 32, p === me ? 62 : 24, CARD, INK);
    if (p === me) { rect(x + 1, 38, 30, 19, 0xffe59c); }
    for (let i = 0; i < (p === me ? 3 : 1); i++) {
      const kind = s[BKBAG + (s[BKNEXT + p] + i) % BKBAGS];
      for (let k = 0; k < 4; k++) {
        rect(x + 16 + BOOKS[kind * 8 + k * 2] * 6 - BOOKSIZE[kind] * 3, 42 + i * 19 + BOOKS[kind * 8 + k * 2 + 1] * 6, 5, 5, BOOKC[kind + 1]);
      }
    }
    shadowAt(p === me ? 134 : 186, 171, 16, 0xaf7852);
    const flight = tick - s[BKSENT + 2 + p];
    if (s[BKSENT + p] > 0 && flight < 22) {
      const fx = p === me ? 94 + flight * 6 : 218 - flight * 6;
      const fy = 126 - wave(flight, 22, 51);
      spine(fx, fy, tint(p));
      rect(fx - (p === me ? 5 : -8), fy + 3, 5, 2, WHITE);
    }
    pet(p, s[BKFLASH + p] > 0 || s[OVER] === p + 1 ? 3 : 0, p === me ? 134 : 186, 172, 2, p === me);
    if (s[BKSENT + p] > 0 && tick - s[BKSENT + 2 + p] < 45) {
      box(p === me ? 109 : 175, 102, 36, 15, p === me ? GOLD : THEIRS, INK);
      text('+' + str(s[BKSENT + p]) + '줄', p === me ? 127 : 193, 104, INK, 1, 0);
    }
  }
  const come = booksComing(me);
  if (come > 0 && s[OVER] === 0) {
    box(112, 122, 96, 16, REDC, INK);
    text('곧 ' + str(come) + '줄 올라와요', 160, 125, WHITE, 1, 0);
  }
}
function icon(which: int): void {
  clear(PAPER);
  const g = category(which);
  rect(0, 0, 48, 30, g === 0 ? 0xfbdcc4 : g === 1 ? 0xd7ebd3 : g === 2 ? 0xe5dcf3 : 0xd3e6f5);
  if (which === 0) { pic(NOTEART, 6, 4, 2, false); pic(NOTEART, 26, 13, 2, true); }
  if (which === 1) { pic(BALLART, 4, 4, 2, false); box(30, 10, 5, 20, REDC, INK); }
  if (which === 2) { pic(MAGNETART, 2, 5, 1, false); pic(MAGNETART, 32, 5, 1, false); pic(CASEART, 14, 15, 1, false); }
  if (which === 3) { pic(CROWNART, 13, 7, 2, false); }
  if (which === 4) { pic(CASEART, 4, 17, 1, false); box(32, 0, 8, 17, 0xa9d3ee, INK); rect(0, 28, 48, 2, INK); }
  if (which === 5) { rect(0, 0, 48, 30, CHALK); line(4, 6, 24, 6, 3, MINE); line(24, 6, 24, 22, 3, MINE); line(44, 14, 32, 14, 3, THEIRS); line(32, 14, 32, 26, 3, THEIRS); }
  if (which === 6) { box(4, 6, 24, 5, BLUE, INK); box(22, 15, 22, 5, 0xe8c88f, INK); box(6, 24, 20, 5, BLUE, INK); }
  if (which === 7) { line(24, 0, 16, 12, 1, INK); box(11, 11, 10, 6, REDC, INK); pic(FISHART, 28, 15, 1, true); pic(CLAMPART, 6, 19, 1, false); }
  if (which === 8) { rect(4, 4, 18, 14, 0xffd970); rect(28, 12, 16, 14, 0xa9d3ee); line(22, 10, 27, 10, 2, 0xe8913a); line(27, 10, 27, 4, 2, 0xe8913a); }
  if (which === 9) {
    rect(0, 27, 48, 3, DARKWOOD);
    for (let i = 0; i < 6; i++) {
      if (i !== 3) { spine(i * 8, 19, BOOKC[1 + i]); }
    }
    spine(24, 3, BOOKC[2]);
    spine(24, 11, BOOKC[2]);
    spine(16, 3, BOOKC[2]);
    spine(8, 11, BOOKC[6]);
  }
  if (which === 10) { pic(TEACHFRONT, 2, 3, 1, false); pic(COMICART, 26, 14, 1, false); }
  if (which === 11) { pic(BROOMART, 2, 5, 2, false); pic(DUSTART, 27, 6, 1, false); pic(DUSTART, 30, 18, 1, true); }
  if (which === 12) { thing(0, 4, 3, 1); thing(3, 20, 14, 1); thing(6, 33, 4, 1); }
  if (which === 13) { pic(PLANEART, 6, 4, 2, false); box(30, 25, 14, 4, REDC, INK); }
  if (which === 14) { box(9, 2, 30, 26, WHITE, INK); line(12, 8, 24, 20, 2, 0x5c4636); line(24, 20, 36, 10, 2, 0x5c4636); line(12, 8, 22, 18, 4, 0xffe28a); pic(TAPEART, 24, 6, 1, false); }
  if (which === 15) { box(2, 2, 21, 13, GOLD, INK); box(25, 15, 21, 13, GOLD, INK); scarf(1, 12, 5, 1); scarf(1, 35, 18, 1); scarf(0, 35, 5, 1); scarf(2, 12, 18, 1); }
  if (which === 16) { rect(0, 25, 48, 5, WOOD); rect(0, 25, 48, 1, INK); rubber(12, 17, 8, MINE); rubber(34, 12, 8, THEIRS); line(21, 15, 25, 14, 1, INK); line(21, 19, 24, 20, 1, INK); }
}
/** 그림이 두 플랫폼에서 같은지 견주는 값. */
function inkDigest(): int {
  let h = 7;
  for (let i = 0; i < W * DEEP; i++) { h = (h * 31 + px[i]) % 1000003; }
  return h;
}

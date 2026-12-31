// 조작 안내판. 현재 경기와 내 입력만 읽습니다. 시범에는 별도의 설명을 사용합니다.
function tenths(t: int): string {
  if (t <= 0) { return '0초'; }
  const units = div(t + 2, 3);
  return str(div(units, 10)) + '.' + str(units % 10) + '초';
}
function percent(v: int, total: int): string { return str(div(v * 100, total)) + '%'; }
function noteTime(lane: int): int {
  let soon = 99;
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] === 2 - me && s[n + 1] === lane) { soon = min(soon, s[n + 2]); }
  }
  return soon;
}
function chalkRoom(p: int): int {
  const d = s[DIR + p];
  let n = 0;
  while (n < CW) {
    const x = s[HX + p] + (n + 1) * DX4[d];
    const y = s[HY + p] + (n + 1) * DY4[d];
    if (x < 0 || x >= CW || y < 0 || y >= CH || s[BOARD + y * CW + x] !== 0) { return n; }
    n += 1;
  }
  return n;
}
function pageBelow(): int {
  const col = div(s[PX + me], 4000);
  const row = div(s[PY + me], 3000) + 1;
  for (let i = row; i < min(ROWS, row + 4); i++) {
    if (i * 3000 - s[SCROLL] >= 16000) { return 0; }
    const kind = s[PAGE + i * COLS + col];
    if (kind > 0) { return kind; }
  }
  return 0;
}
function landAhead(p: int): int {
  const d = s[DIR + p];
  const x = s[HX + p] + (d < 4 ? DX4[d] : 0);
  const y = s[HY + p] + (d < 4 ? DY4[d] : 0);
  if (x < 0 || x >= LW || y < 0 || y >= LH) { return -1; }
  return y * LW + x;
}
function shelfRoom(p: int): int {
  const from = BKGRID + p * SHELFH * SHELFW;
  for (let i = 0; i < SHELFH * SHELFW; i++) {
    if (s[from + i] > 0) { return max(0, div(i, SHELFW) - 2); }
  }
  return SHELFH - 2;
}
function placedCount(): int {
  let count = 0;
  for (let i = 0; i < THINGS; i++) { count += on(u[UPLACE + i] !== 0); }
  return count;
}
function wordNear(w: int): boolean {
  return (s[w + 2] & (me + 1)) === 0 && abs(div(s[TX + me], 100) - s[w]) <= 9 && abs(div(s[TY + me], 100) - s[w + 1]) <= 9;
}
function wordRisk(): boolean {
  for (let i = 0; i < WORDS; i++) {
    if (wordNear(WORD + i * 3)) { return true; }
  }
  return false;
}
function repairGap(): int {
  let best = 99999;
  for (let i = 0; i < STEM + TWIG; i++) {
    if ((s[COVER + i] & (me + 1)) === 0) {
      const x = div(s[TX + me], 100) - s[TEAR + i * 2];
      const y = div(s[TY + me], 100) - s[TEAR + i * 2 + 1];
      best = min(best, x * x + y * y);
    }
  }
  const root = isqrt(best);
  return root + on(root * root < best);
}
function edgeGap(p: int): int {
  const k = p * RUBS + s[EPICK + p];
  const x = s[EX + k];
  const y = s[EY + k];
  return max(0, min(min(x - DESKL, DESKR - x), min(y - DESKT, DESKB - y)));
}
function coachStats(a: string, b: string, value: int, total: int): void {
  rect(4, 205, 57, 16, 0xf7e6bd);
  rect(259, 205, 57, 16, 0xdcebe4);
  text(a, 32, 207, INK, 1, 0);
  text(b, 288, 207, INK, 1, 0);
  rect(65, 220, 190, 2, 0xe6d4b5);
  rect(65, 220, div(190 * clamp(value, 0, total), max(1, total)), 2, CHALK);
}
function cue(message: string, urgent: boolean): void {
  if (urgent) { rect(64, 205, 192, 14, 0xffe1cb); }
  text(message, 160, 207, urgent ? 0x94321e : 0x473b31, 1, 0);
}

function coach(now: int): void {
  if (s[OVER] !== 0) {
    text('나  ' + finalText(me), 8, 207, CHALK, 0, 0);
    text('경기 종료', 160, 207, INK, 1, 0);
    text('상대  ' + finalText(1 - me), W - 8, 207, BLUE, 2, 0);
    return;
  }
  if (game === 0) { coachDodge(now); }
  if (game === 1) { coachVolley(now); }
  if (game === 2) { coachMagnet(now); }
  if (game === 3) { coachCrown(now); }
  if (game === 4) { coachRace(now); }
  if (game === 5) { coachChalk(now); }
  if (game === 6) { coachPage(now); }
  if (game === 7) { coachFish(now); }
  if (game === 8) { coachLand(now); }
  if (game === 9) { coachBooks(now); }
  if (game === 10) { coachComic(now); }
  if (game === 11) { coachClean(now); }
  if (game === 12) { coachMemory(now); }
  if (game === 13) { coachPlane(now); }
  if (game === 14) { coachPoster(now); }
  if (game === 15) { coachRoll(now); }
  if (game === 16) { coachRubber(now); }
}

// 쪽지 피구
function coachDodge(now: int): void {
  const lane = s[DLANE + me];
  const incoming = noteTime(lane);
  const foe = 1 - me;
  const armed = s[DCOOL + me] === 0;
  coachStats('대기 ' + tenths(s[DCOOL + me]), '보호 ' + tenths(s[DSAFE + me]), 24 - s[DCOOL + me], 24);
  if (s[RECOVER + me] > 1 && incoming <= CATCH) { cue('반격 회복 중이에요. 옆으로 피해요', true); return; }
  if (incoming <= CATCH) { cue('지금 스페이스로 받아쳐요', true); return; }
  if (incoming <= 16) { cue('피하거나 노란 칸에서 반격', true); return; }
  if (s[DHIT + me] > 0) { cue('맞은 뒤 잠시 보호돼요', false); return; }
  if (incoming < 99) { cue('쪽지가 와요. 옆 칸을 살펴요', false); return; }
  if (s[DSAFE + me] > 0) { cue('보호 중에도 던질 수 있어요', false); return; }
  if (s[DSAFE + foe] > 0) { cue('상대의 보호가 끝날 때를 노려요', false); return; }
  if (!armed && s[RECOVER + me] <= 1 && noteTime(1) <= CATCH) { cue('중앙에서 반격할 수 있어요', false); return; }
  if (!armed) { cue('재투척 대기 중에도 반격 가능', false); return; }
  if (s[me] === 4) { cue('한 번 더 맞히면 승리해요', false); return; }
  if (s[foe] === 4) { cue('한 번 더 맞으면 끝나요', true); return; }
  if (lane === s[DLANE + foe]) { cue('같은 줄이에요. 스페이스로 공격', false); return; }
  if (lane === 0 || lane === 2) { cue('중앙에서 양쪽으로 피할 수 있어요', false); return; }
  if (tick >= 1560) { cue('쪽지 속도가 최고예요', false); return; }
  cue('상대와 줄을 맞춰 5점 먼저', false);
}

// 종이공 배구
function coachVolley(now: int): void {
  const dx = (s[BX] - s[VX + me]) * (me === 0 ? 1 : -1);
  const ready = s[VHOLD + me] >= 8;
  const low = s[BY] >= 9000;
  coachStats('연속 ' + str(s[VRALLY]), '거리 ' + str(div(abs(dx), 100)), s[VHOLD + me], 8);
  if (s[VWAIT] > 0 && s[VSIDE] === me) { cue('내 쪽 서브예요. 공 밑으로', false); return; }
  if (s[VWAIT] > 0) { cue('상대 쪽 서브예요. 중앙 대기', false); return; }
  if (s[VSIDE] !== me && s[VRALLY] >= 8) { cue('빠른 랠리예요. 미리 준비해요', false); return; }
  if (s[VSIDE] !== me && ready) { cue('강타 준비 완료. 공을 기다려요', false); return; }
  if (s[VSIDE] !== me) { cue('공이 돌아오기 전에 힘을 모아요', false); return; }
  if (s[VSWING + me] > 0) { cue('스윙 중에도 움직일 수 있어요', false); return; }
  if (dx < -volleyRadius()) { cue('← 왼쪽으로 공을 따라가요', true); return; }
  if (dx > volleyRadius()) { cue('→ 오른쪽으로 공을 따라가요', true); return; }
  if (low && held(me, DOWN) && held(me, SPACE)) { cue('지금 떼면 짧은 공', true); return; }
  if (low && ready) { cue('지금 떼면 강타', true); return; }
  if (low && held(me, SPACE)) { cue('지금 떼서 넘겨요', true); return; }
  if (low) { cue('짧게 눌렀다 떼세요', true); return; }
  if (ready) { cue('↓를 같이 누르면 짧게 넘겨요', false); return; }
  cue('공이 내려올 때까지 눌러요', false);
}

// 전자석 줄다리기
function coachMagnet(now: int): void {
  const heat = s[HEAT + me];
  const cold = s[COLD + me];
  const lead = me === 0 ? -s[ROPE] : s[ROPE];
  const pulling = held(me, SPACE);
  coachStats('열 ' + percent(heat, 200), '남음 ' + str(max(0, div(LINE - lead + 99, 100))), cold > 0 ? cold : heat, cold > 0 ? 60 : 200);
  if (cold > 30) { cue('과열됐어요. 지금은 쉬어요', true); return; }
  if (cold > 0) { cue('곧 재가동돼요. 누르면 바로 당겨요', false); return; }
  if (heat >= 180) { cue('지금 떼세요. 곧 과열돼요', true); return; }
  if (heat >= 155 && !pulling) { cue('열이 더 내려갈 때까지 쉬어요', false); return; }
  if (lead <= -5600) { cue('상대 쪽 끝이에요. 당겨요', true); return; }
  if (lead >= 5600) { cue('결승선 근처예요. 짧게 당겨요', false); return; }
  if (s[COLD + 1 - me] > 0) { cue('상대가 식히는 중이에요', false); return; }
  if (heat > 120 && pulling) { cue('강한 구간이에요. 열을 확인해요', false); return; }
  if (heat > 120) { cue('다시 누르면 강하게 당겨요', false); return; }
  if (pulling && heat >= 90) { cue('눈금을 넘으면 힘이 커져요', false); return; }
  if (pulling && held(1 - me, SPACE)) { cue('둘 다 당겨요. 열을 비교해요', false); return; }
  if (pulling) { cue('누르는 동안 열이 올라요', false); return; }
  if (heat > 0) { cue('떼면 가열보다 빨리 식어요', false); return; }
  cue('스페이스로 내 쪽 선까지 당겨요', false);
}

// 왕관 뺏기
function coachCrown(now: int): void {
  const mine = s[CROWNED] === me + 1;
  const close = near(s[CX] - s[CX + 1], s[CY] - s[CY + 1], 4200);
  const ready = s[REST + me] === 0;
  coachStats('돌진 ' + tenths(s[REST + me]), '목표' + tenths(max(0, REIGN - s[me])), AGAIN - s[REST + me], AGAIN);
  if (s[STUN + me] > 0) { cue('잠깐 멈춰요. 다음 길을 봐요', true); return; }
  if (s[CROWNED] === 0 && ready) { cue('왕관으로 방향을 잡고 돌진해요', false); return; }
  if (s[CROWNED] === 0) { cue('왕관과 동시에 닿으면 튕겨요', false); return; }
  if (mine && s[GUARD] > 0) { cue('보호 중에 거리를 벌려요', false); return; }
  if (s[GUARD] > 0) { cue('보호선이 사라진 뒤에 닿아요', false); return; }
  if (mine && close && ready) { cue('상대 반대쪽으로 돌진해요', true); return; }
  if (mine && close) { cue('책상 모서리를 끼고 돌아요', true); return; }
  if (!mine && close) { cue('닿기만 하면 빼앗아요', false); return; }
  if (s[DASH + me] > 0) { cue('돌진 중에는 방향이 고정돼요', false); return; }
  if (mine && s[me] >= REIGN - 90) { cue('3초 안에 승리해요. 버텨요', false); return; }
  if (!mine && s[1 - me] >= REIGN - 90) { cue('상대가 곧 20초를 채워요', true); return; }
  if (mine) { cue('왕관을 쓰면 조금 느려져요', false); return; }
  if (ready) { cue('상대가 갈 길을 앞질러요', false); return; }
  cue('돌진을 아끼고 길목을 지켜요', false);
}

// 장애물 경주
// ↓는 16틱 뒤에 풀리고, ↑는 착지 전에 넘어야 합니다. 질주가 끝나는 시점도 반영합니다.
function racePrompt(n: int): boolean {
  if (n >= BLOCKS || s[TRIP + me] > 0) { return false; }
  const gap = s[BLOCK + n] * 100 - s[DIST + me];
  const kind = s[BLOCKKIND + n];
  const slide = kind === 1 || kind === 4 || kind === 6;
  const pace = slide ? div(s[PACE + me] * 88, 100) : s[PACE + me];
  const windowTicks = kind === 2 ? 18 : 14;
  const fast = min(windowTicks, s[RUSH + me]);
  return gap <= PEEK * 100 && gap <= pace * (windowTicks - fast) + div(pace * 14, 10) * fast;
}
function coachRace(now: int): void {
  const pos = div(s[DIST + me], 100);
  const n = s[NEXT + me];
  const gap = n < BLOCKS ? s[BLOCK + n] - pos : 999;
  const kind = n < BLOCKS ? s[BLOCKKIND + n] : -1;
  const nearBy = racePrompt(n);
  coachStats('질주 ' + percent(s[CHARGE + me], 100), '남음 ' + str(max(0, COURSE - pos)), pos, COURSE);
  if (s[TRIP + me] > 0) { cue('넘어졌어요. 다음 표식을 봐요', true); return; }
  if (n >= BLOCKS || s[BLOCK + n] >= COURSE) { cue('마지막 직선이에요', false); return; }
  if (nearBy && raceClear(me, kind) && gap < 35) { cue('지금 자세를 유지해요', false); return; }
  if (nearBy && kind === 2 && s[LEAPS + me] === 1) { cue('한 번 더 ↑로 높이 뛰어요', true); return; }
  if (nearBy && kind === 2) { cue('책탑이에요. ↑ 두 번', true); return; }
  if (nearBy && (kind === 1 || kind === 6)) { cue('↓로 낮게 미끄러져요', true); return; }
  if (nearBy && kind === 4) { cue('비행기가 빨라요. ↓', true); return; }
  if (nearBy && kind === 3) { cue('굴러오는 공은 ↑', true); return; }
  if (nearBy) { cue('↑로 뛰어넘어요', true); return; }
  if (s[SLIDE + me] > 0) { cue('오래 숙이면 느려져요', false); return; }
  if (s[RUSH + me] > 0) { cue('질주 중엔 조금 일찍 준비해요', false); return; }
  if (s[CHARGE + me] >= 100) { cue('스페이스로 2초간 질주', false); return; }
  if (s[NICE + me] > 0) { cue('아슬아슬하게 피하면 추가 충전', false); return; }
  cue('바닥 화살표로 다음 동작 확인', false);
}

// 분필 꼬리잡기
function coachChalk(now: int): void {
  const clearance = chalkRoom(me);
  const until = s[AGE] < CLOSING ? CLOSING - s[AGE] : 30 - s[AGE] % 30;
  const edge = min(min(s[HX + me], CW - 1 - s[HX + me]), min(s[HY + me], CH - 1 - s[HY + me]));
  coachStats('앞 ' + str(clearance) + '칸', '높이 ' + str(CH - s[RING] * 2) + '칸', s[RING] >= 15 ? 0 : until, s[AGE] < CLOSING ? CLOSING : 30);
  if (s[CRASH] === 3) { cue('둘 다 부딪혀 점수가 그대로예요', false); return; }
  if (s[CRASH] === me + 1) { cue('내 선도 벽이에요. 길을 남겨요', false); return; }
  if (s[CRASH] !== 0) { cue('상대가 부딪혀 1점 획득', false); return; }
  if (s[PAUSE] > 0) { cue('출발 전에 첫 방향을 골라요', false); return; }
  if (clearance <= 2) { cue('바로 앞이 막혀요. 꺾으세요', true); return; }
  if (edge === s[RING] && until < 25) { cue('가장자리가 지워져요. 안쪽으로', true); return; }
  if (clearance <= 6) { cue('곧 막혀요. 옆길을 찾아요', true); return; }
  if (s[RING] >= 10) { cue('좁아졌어요. 긴 쪽을 활용해요', false); return; }
  if (s[AGE] >= CLOSING) { cue('매초 바깥 한 줄이 사라져요', false); return; }
  if (until <= 60) { cue('곧 바깥부터 지워져요', false); return; }
  if (chalkPace() === 2) { cue('최고 속도예요. 일찍 꺾어요', false); return; }
  if (chalkPace() === 3 || chalkPace() === 4) { cue('속도가 올랐어요. 출구를 봐요', false); return; }
  if (s[me] === 2) { cue('한 점 더 따면 승리해요', false); return; }
  cue('뒤로 돌 수 없어요. 옆으로 꺾어요', false);
}

// 사라지는 책갈피
function coachPage(now: int): void {
  const height = s[PY + me] - s[SCROLL];
  const row = s[PROW + me] - 1;
  const slot = row * COLS + div(s[PX + me], 4000);
  const kind = row < 0 ? 0 : s[PAGE + slot];
  const below = pageBelow();
  coachStats('위쪽 ' + str(max(0, div(height - 500, 100))), '보호 ' + tenths(s[PSAFE + me]), 16000 - height, 15500);
  if (s[PSAFE + me] > 15 && s[POUCH + me] === 1) { cue('압정에 닿았어요. 잠시 보호돼요', false); return; }
  if (s[PSAFE + me] > 15) { cue('화면 밖으로 나가 단단한 칸에 복귀', false); return; }
  if (height < 2300 && kind === 2) { cue('천장이에요. 지금 ↓', true); return; }
  if (height < 2300 && kind === 1) { cue('옆으로 걸어 내려가요', true); return; }
  if (kind === 2 && s[CREAK + slot] >= 15) { cue('곧 부서져요. 다음 칸 확인', true); return; }
  if (height > 12700 && kind === 0) { cue('아래로 떨어져요. 발판을 찾아요', true); return; }
  if (below === 3 && s[PSAFE + me] === 0) { cue('아래가 압정이에요. 옆으로', true); return; }
  if (kind === 2) { cue('↓로 금 간 칸을 뚫어요', false); return; }
  if (kind === 1 && held(me, DOWN)) { cue('파란 칸은 ↓로 통과할 수 없어요', false); return; }
  if (kind === 0 && below === 1) { cue('바로 아래는 단단한 발판이에요', false); return; }
  if (kind === 0 && below === 2) { cue('착지 뒤 오래 머물지 마세요', false); return; }
  if (s[me] === HEARTS - 1) { cue('마지막 하트예요', true); return; }
  if (tick > 1200) { cue('스크롤이 빨라요. 아래로 이동', false); return; }
  cue('천장에 닿기 전에 내려가요', false);
}

// 문구 낚시
function coachFish(now: int): void {
  const load = s[LOAD + me];
  const kind = load === 0 ? 0 : s[ITEM + (load - 1) * IS + 2];
  const swing = s[SWING + me];
  coachStats('줄 ' + str(div(s[ROD + me], 100)), '운반 ' + str(WORTH[kind]) + '점', s[ROD + me], 24000);
  if (s[MISS + me] > 0) { cue('같이 잡으면 둘 다 놓쳐요', false); return; }
  if (kind === 4) { cue('압정이에요. 다음엔 붉은색 주의', true); return; }
  if (kind === 3) { cue('물고기를 올리면 5점', false); return; }
  if (kind === 2) { cue('집게는 무거워요. 올리면 3점', false); return; }
  if (kind === 1) { cue('클립은 가벼워요. 올리면 1점', false); return; }
  if (s[FMODE + me] === 2) { cue('빈 줄을 빠르게 감고 있어요', false); return; }
  if (s[FMODE + me] === 1) { cue('첫 번째로 닿는 물건을 잡아요', false); return; }
  if (s[GOTAT + me] > 0 && s[GOT + me] < 0) { cue('압정으로 2점 잃었어요', false); return; }
  if (s[GOTAT + me] > 0) { cue('득점 완료. 다시 던질 수 있어요', false); return; }
  if (s[FMODE + 1 - me] === 1) { cue('상대 자석과 겹치지 않게 겨눠요', false); return; }
  if (swing < 50 || swing > 390) { cue('끝에서는 방향이 바뀌어요', false); return; }
  if (abs(swing - 220) < 40) { cue('지금 누르면 아래로 내려가요', false); return; }
  if (tick > 900) { cue('물고기 앞쪽을 겨눠요', false); return; }
  cue('스페이스로 자석을 내려요', false);
}

// 땅따먹기
function coachLand(now: int): void {
  const trail = s[TRAIL + me];
  const foe = 1 - me;
  const nextCell = landAhead(me);
  const exposed = s[TRAIL + foe] > 0;
  coachStats('선 ' + str(trail) + '칸', '차이 ' + str(s[me] - s[1 - me]), s[me], LW * LH);
  if (s[LCUT + me] > 0) { cue('끊긴 선은 땅이 되지 않아요', true); return; }
  if (s[LGAINAT + me] > 0 && s[LGAIN + me] > 0) { cue('돌아와서 땅을 넓혔어요', false); return; }
  if (s[LCUT + foe] > 0) { cue('상대 선이 사라졌어요', false); return; }
  if (nextCell < 0) { cue('벽이에요. 방향을 바꿔요', true); return; }
  if (s[PATH + nextCell] === me + 1) { cue('앞에 내 선이 있어요. 꺾어요', true); return; }
  if (s[PATH + nextCell] === foe + 1) { cue('앞의 상대 선을 끊을 수 있어요', false); return; }
  if (trail > 0 && s[LAND + nextCell] === me + 1) { cue('한 칸 더 가면 내 땅이에요', false); return; }
  if (trail > 0 && duration - tick < 100) { cue('끝나기 전에 내 땅으로 복귀', true); return; }
  if (trail >= 16) { cue('긴 선은 위험해요. 돌아와요', false); return; }
  if (trail > 0 && exposed) { cue('두 선이 다 열렸어요. 먼저 닫아요', false); return; }
  if (trail > 0) { cue('내 땅에 닿으면 안쪽이 채워져요', false); return; }
  if (exposed) { cue('상대 선을 밟을 기회예요', false); return; }
  if (s[DIR + me] >= 4) { cue('방향키를 눌러 출발해요', false); return; }
  cue('작은 네모부터 만들어 봐요', false);
}

// 책장 정리
function coachBooks(now: int): void {
  const come = booksComing(me);
  const room = shelfRoom(me);
  const landing = s[BKLAND + me];
  coachStats('여유 ' + str(room) + '줄', '밀림 ' + str(come) + '줄', room, 18);
  if (s[BKROSE + me] > 0 && tick - s[BKROSE + me] < 24) { cue('밀려온 줄의 빈칸을 찾아요', false); return; }
  if (s[BKFLASH + me] > 0 && s[BKCOMBO + me] > 1) { cue('연속 정리로 공격 한 줄 추가', false); return; }
  if (s[BKFLASH + me] > 0) { cue('완성한 줄이 사라져요', false); return; }
  if (come >= room && come > 0) { cue('올라올 줄부터 막아요', true); return; }
  if (room <= 3) { cue('높은 곳부터 낮춰요', true); return; }
  if (landing >= 9) { cue('곧 고정돼요. 위치 확인', true); return; }
  if (landing > 0) { cue('바닥에서도 옆으로 움직여요', false); return; }
  if (come > 0) { cue('줄을 채우면 공격부터 막아요', false); return; }
  if (s[BKCOMBO + me] > 0) { cue('연달아 지우면 공격이 강해져요', false); return; }
  if (held(me, DOWN)) { cue('↓를 떼면 천천히 내려와요', false); return; }
  if (s[BKKIND + me] === 0) { cue('긴 묶음은 세로 틈에도 들어가요', false); return; }
  if (tick >= 2400) { cue('낙하가 빨라요. 다음 묶음 확인', false); return; }
  if (s[BKSLIDE + me] > 4) { cue('계속 누르면 옆으로 이어 움직여요', false); return; }
  cue('점선 위치에 스페이스로 꽂아요', false);
}

// 몰래 만화책
function coachComic(now: int): void {
  const reading = held(me, SPACE);
  const mode = s[TMODE];
  const run = s[RUN + me];
  coachStats('속도 ' + '×' + str(comicSpeed(me)), '회복 ' + tenths(s[CAUGHT + me]), s[me] % PAGES, PAGES);
  if (s[CAUGHT + me] > 30) { cue('들켰어요. 최대 4쪽을 잃어요', true); return; }
  if (s[CAUGHT + me] > 0 && reading) { cue('스페이스를 떼고 기다려요', true); return; }
  if (s[CAUGHT + me] > 0) { cue('다시 읽을 때까지 잠깐 쉬어요', false); return; }
  if (mode === 2) { cue('선생님이 보고 있어요', true); return; }
  if (mode === 1 && reading) { cue('분필이 멈췄어요. 지금 떼세요', true); return; }
  if (mode === 1) { cue('속임수여도 다시 쓸 때까지 대기', false); return; }
  if (run >= 108) { cue('최고 속도예요. 분필을 지켜봐요', false); return; }
  if (run >= 72) { cue('세 배속이에요. 곧 네 배속', false); return; }
  if (run >= 36) { cue('두 배속이에요. 이어 읽어요', false); return; }
  if (run > 0) { cue('누른 채로 있으면 빨라져요', false); return; }
  if (s[CAUGHT + 1 - me] > 0) { cue('상대가 쉬는 동안 읽어요', false); return; }
  if (duration - tick < 150) { cue('끝까지 분필이 움직일 때만 읽어요', false); return; }
  if (tick > 300) { cue('다시 금방 돌아볼 수도 있어요', false); return; }
  cue('분필이 움직여요. 눌러서 읽어요', false);
}

// 청소 당번
function coachClean(now: int): void {
  const at = tick - min(SHIFTS - 1, div(tick, SHIFT)) * SHIFT;
  const a = u[UPUT];
  const b = u[UPUT + 1];
  const high = max(s[DUST], max(s[DUST + 1], s[DUST + 2]));
  const gain = at <= SEND ? 0 : cleanGot(me);
  coachStats('최대 ' + str(high), '획득 ' + str(gain), at <= SEND ? SEND - at : at - SEND, at <= SEND ? SEND : SHIFT - SEND);
  if (at > SEND + SWEEP * 3 && tick >= SHIFT * (SHIFTS - 1)) { cue('마지막 청소예요. 합계를 확인해요', false); return; }
  if (at > SEND + SWEEP * 3 && gain === 0) { cue('이번에는 얻은 먼지가 없어요', false); return; }
  if (at > SEND + SWEEP * 3 && gain > high) { cue('두 곳을 차지했어요', false); return; }
  if (at > SEND + SWEEP * 3) { cue('비긴 먼지는 다음 차례에 더해져요', false); return; }
  if (at > SEND + SWEEP * 2) { cue('마지막 바닥의 배치를 비교해요', false); return; }
  if (at > SEND + SWEEP) { cue('창문에 보낸 수를 비교해요', false); return; }
  if (at > SEND) { cue('칠판부터 두 팀을 공개해요', false); return; }
  if (at >= SEND - 45) { cue('곧 두 펫의 위치가 확정돼요', true); return; }
  if (a === b && s[DUST + a] === high) { cue('최대 먼지에 집중했어요', false); return; }
  if (a === b) { cue('다른 두 곳은 비워 두게 돼요', false); return; }
  if (s[DUST + a] < high && s[DUST + b] < high) { cue('가장 큰 곳을 비워 뒀어요', false); return; }
  if (u[ULANE] === 1) { cue('←로 첫째 펫을 다시 골라요', false); return; }
  if (tick >= SHIFT * (SHIFTS - 1)) { cue('마지막 배치예요. 점수 차를 봐요', false); return; }
  cue('→로 둘째 펫을 골라요', false);
}

// 기억력 대결
function coachMemory(now: int): void {
  const c = u[UCURSOR];
  const placed = placedCount();
  const hand = u[UHAND];
  coachStats('배치 ' + str(placed) + '/8', '빈칸 ' + str(SPOTS - placed), now < VIEW ? VIEW - now : max(0, s[DUE] - now), now < VIEW ? VIEW : PLACE);
  if (tick > s[DUE] && s[me] === THINGS) { cue('여덟 개 모두 맞혔어요', false); return; }
  if (tick > s[DUE]) { cue('빨간 칸은 원래 자리와 달라요', false); return; }
  if (now < 90) { cue('먼저 윗줄의 순서를 기억해요', false); return; }
  if (now < 180) { cue('아랫줄도 빈칸과 함께 외워요', false); return; }
  if (now < VIEW) { cue('곧 가려져요. 마지막으로 확인', true); return; }
  if (u[USENT] > 0) { cue('제출했어요. 더 바꿀 수 없어요', false); return; }
  if (c === SUBMIT && placed < THINGS) { cue('미완성이에요. ↑로 돌아가요', true); return; }
  if (c === SUBMIT) { cue('스페이스로 제출해요', false); return; }
  if (s[DUE] - now <= 90) { cue('곧 현재 배치가 제출돼요', true); return; }
  if (c >= SPOTS && u[UPLACE + c - SPOTS] > 0) { cue('이미 놓았어요. 칸에서 집어요', false); return; }
  if (c >= SPOTS && c < SUBMIT) { cue('스페이스로 골라 원래 칸으로', false); return; }
  if (memoryAt(c) > 0 && hand > 0) { cue('스페이스로 두 물건을 맞바꿔요', false); return; }
  if (memoryAt(c) > 0) { cue('스페이스로 놓은 문구를 집어요', false); return; }
  cue('아래로 내려가면 필통이 있어요', false);
}

// 종이비행기 착륙
function coachPlane(now: int): void {
  const turn = min(THROWS - 1, div(tick, FLIGHTS));
  const at = tick - turn * FLIGHTS;
  const wind = s[WIND + turn];
  coachStats('표적 ' + str(div(planeTarget(min(tick, duration - 1)), 100)), '바람 ' + str(abs(wind)), at < THROW ? THROW - at : at - THROW, at < THROW ? THROW : FLIGHTS - THROW);
  if (at > JUDGE && s[OFF + me] === s[OFF + 1 - me]) { cue('거리가 같아 근접 점수는 없어요', false); return; }
  if (at > JUDGE && s[OFF + me] < s[OFF + 1 - me]) { cue('더 가까워서 1점을 얻었어요', false); return; }
  if (at > JUDGE) { cue('상대가 더 가까웠어요', false); return; }
  if (at > THROW && s[FLY + me] === 2 && s[OFF + me] <= BULL) { cue('중심에서 7칸 이내로 보너스', false); return; }
  if (at > THROW && s[FLY + me] === 2) { cue('착지 순간의 표적까지 거리예요', false); return; }
  if (at > THROW && s[ADY + me] > 0) { cue('하강 중이에요. 이동 표적 확인', false); return; }
  if (at > THROW) { cue('비행 중에는 방향을 못 바꿔요', false); return; }
  if (at >= THROW - 45) { cue('잠시 후 자동 발사돼요', true); return; }
  if (u[UPOWER] === 100) { cue('최대 힘이에요. ←로 줄여요', false); return; }
  if (u[UPOWER] === 30) { cue('최소 힘이에요. →로 늘려요', false); return; }
  if (u[UANGLE] === 65) { cue('최고 각도예요. ↓로 낮춰요', false); return; }
  if (u[UANGLE] === 20) { cue('최저 각도예요. ↑로 높여요', false); return; }
  if (wind < 0) { cue('맞바람이에요. 짧게 갈 수 있어요', false); return; }
  cue('순풍이에요. 멀리 갈 수 있어요', false);
}

// 포스터 수선
function coachPoster(now: int): void {
  const tape = s[TAPE + me];
  const stick = held(me, SPACE);
  const warning = wordRisk();
  const gap = repairGap();
  coachStats('수선 ' + percent(s[MENDED + me], STEM + TWIG), '감점 ' + str(s[HIDDEN + me] * 5), s[TAPE + me], TAPES);
  if (tape === 0) { cue('테이프가 다 떨어졌어요', false); return; }
  if (warning && stick) { cue('지금 떼세요. 글자를 가려요', true); return; }
  if (warning) { cue('글자를 지날 때는 누르지 마세요', false); return; }
  if (s[MENDED + me] === STEM + TWIG) { cue('전부 붙였어요. 남은 양을 지켜요', false); return; }
  if (tape < 3000) { cue('테이프가 얼마 안 남았어요', true); return; }
  if (stick && gap > 8) { cue('금에서 멀어요. 떼고 이동해요', true); return; }
  if (stick && gap > 3) { cue('조금 더 금에 가까이 붙어요', false); return; }
  if (stick && s[TVX + me] === 0 && s[TVY + me] === 0) { cue('방향키로 선을 따라가요', false); return; }
  if (stick) { cue('붙이는 동안 천천히 움직여요', false); return; }
  if (s[MENDED + me] > 120) { cue('남긴 테이프에 보너스가 붙어요', false); return; }
  if (gap <= 3) { cue('금 위예요. 스페이스로 붙여요', false); return; }
  if (abs(s[TVX + me]) > 110 || abs(s[TVY + me]) > 110) { cue('관성이 있어요. 조금 일찍 멈춰요', false); return; }
  if (s[HIDDEN + me] > 0) { cue('가린 글자마다 5점씩 빠져요', false); return; }
  cue('떼고 움직이면 테이프를 아껴요', false);
}

// 펫 세기
function coachRoll(now: int): void {
  const turn = min(ROLLS - 1, div(tick, ROLL));
  const at = tick - turn * ROLL;
  const diff = at > CALL ? s[COUNTED + me] - s[RIGHTS + turn] : 0;
  coachStats('전체 ' + str(rollCrowd(turn)), '내 답 ' + str(at > CALL ? s[COUNTED + me] : u[UCOUNT]), at <= CALL ? CALL - at : at - CALL, at <= CALL ? CALL : ROLL - CALL);
  if (at > CALL && diff === 0) { cue('정확해요. 2점을 얻었어요', false); return; }
  if (at > CALL && diff === 1) { cue('한 마리 더 세어 1점이에요', false); return; }
  if (at > CALL && diff === -1) { cue('한 마리 덜 세어 1점이에요', false); return; }
  if (at > CALL && diff > 1) { cue('두 마리 이상 더 세었어요', false); return; }
  if (at > CALL) { cue('두 마리 이상 덜 세었어요', false); return; }
  if (u[USENT] > 0) { cue('답을 정했어요. 공개까지 기다려요', false); return; }
  if (at > CALL - 60) { cue('시간이 끝나면 현재 수로 제출', true); return; }
  if (u[UCOUNT] >= rollCrowd(turn)) { cue('전체 마릿수까지 올렸어요', true); return; }
  if (u[UCOUNT] === 0 && at > 150) { cue('↑로 수를 올려요. 0은 확정 불가', false); return; }
  if (u[UCOUNT] > 0 && at > 240) { cue('동점이면 빨리 낸 쪽이 이겨요', false); return; }
  if (u[UCOUNT] > 0) { cue('↓로 고치거나 스페이스로 확정', false); return; }
  if (turn === ROLLS - 1) { cue('마지막이에요. 목도리를 다시 봐요', false); return; }
  if (turn > 0) { cue('이번에는 펫이 더 많아요', false); return; }
  cue('목도리 무늬를 보고 세어요', false);
}

// 지우개 따먹기
function coachRubber(now: int): void {
  const charge = s[ECHARGE];
  const edge = edgeGap(me);
  const mine = s[ETURN] === me;
  coachStats('힘 ' + str(gauge(charge)), '끝까지 ' + str(div(edge, 100)), s[EMOVE] > 0 ? 0 : s[ECLOCK], FLICK);
  if (s[EMOVE] > 0 && s[EHIT + 2] > 0 && tick - s[EHIT + 2] < 12) { cue('충돌 뒤 튕기는 방향을 봐요', false); return; }
  if (s[EMOVE] > 0) { cue('멈춘 뒤에 차례가 바뀌어요', false); return; }
  if (!mine && charge > 0) { cue('상대가 힘을 모으고 있어요', false); return; }
  if (!mine) { cue('상대 차례에도 미리 겨눌 수 있어요', false); return; }
  if (s[ECLOCK] <= 45 && charge === 0) { cue('안 누르면 차례가 넘어가요', true); return; }
  if (s[ECLOCK] <= 45) { cue('곧 지금 힘으로 자동 발사', true); return; }
  if (gauge(charge) >= 85) { cue('강한 힘이에요. 낙하 주의', true); return; }
  if (charge % 80 > 40) { cue('힘이 줄고 있어요. 떼면 발사', false); return; }
  if (charge > 0) { cue('누르는 동안 방향이 고정돼요', false); return; }
  if (edge <= 1800) { cue('가장자리예요. 안쪽을 겨눠요', true); return; }
  if (s[EHOLD + me] >= 8) { cue('살짝 눌러 한 도씩 조준해요', false); return; }
  if (s[1 - me] === 2) { cue('내 지우개가 하나 남았어요', false); return; }
  if (s[me] === 2) { cue('마지막 상대 지우개를 노려요', false); return; }
  cue('↑↓로 고르고 ←→로 겨눠요', false);
}

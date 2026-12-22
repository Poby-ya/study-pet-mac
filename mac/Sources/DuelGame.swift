// tools/duel/*.ts에서 만든 파일입니다. 고치려면 그쪽을 고치고 node tools/build-duel.mjs를 돌리세요.
import Foundation

/// 1대1 대결 한 경기의 규칙·조작·그림. Windows의 DuelGame.cs와 같은 원본에서 나와 결과가 같습니다.
final class DuelGame {
    private func div(_ a: Int, _ b: Int) -> Int { a / b }
    private func str(_ n: Int) -> String { String(n) }
    private func zeros(_ n: Int) -> [Int] { [Int](repeating: 0, count: n) }
    private func blank(_ n: Int) -> [String] { [String](repeating: "", count: n) }
    private func join(_ at: Int, _ value: Int) -> String { String(at + 4096 * value) }
    /// 원본을 Node에서 돌린 값(종목 × 씨앗 4개)과 그림의 값. 자체 검사가 견줍니다.
    static let golden: [Int] = [1422842, 2855482, 3008205, 2552106, 3461217, 2409098, 1541526, 3898641, 1051234, 3488057, 3271497, 2996918, 504277, 147221, 3855397, 2782511, 1336753, 2614530, 3535238, 3513425, 1080249, 584402, 1861330, 1603142, 2538793, 3892026, 1615550, 3221102, 2915765, 3843506, 3340926, 1275574, 742414, 2615802, 1891634, 1089974, 2546569, 2723002, 183430, 3045289, 157939, 123946, 1758810, 2599767, 2880549, 1168081, 2860390, 2614061, 2578353, 3242093, 836209, 2272890, 2731057, 560754, 1567962, 2786333, 2120766, 2802518, 1143751, 2417801, 477858, 3656674, 1072757, 1541537, 2199873, 1945753, 1112954, 816838]
    static let goldenInk: [Int] = [758509, 745164, 885514, 680815, 480269, 857928, 699669, 511187, 611768, 716638, 632339, 488610, 606318, 256792, 551858, 820652, 228266, 375990, 798001, 62033, 713335, 504116, 995981, 78570, 686902, 686902, 180503, 544009, 392356, 56613, 575217, 575217, 772971, 75613]
    static let goldenLesson: [Int] = [150778, 724289, 777649, 389243, 768871, 129202, 639340, 578785, 363700, 336097, 392086, 170367, 828724, 803897, 213509, 145094, 186893]

    // 1대1 대결 17종의 규칙·조작·그림. Windows(Sources/DuelGame.cs)와 Mac(mac/Sources/DuelGame.swift)은 이 폴더에서 만듭니다:
    //   node tools/build-duel.mjs            다시 만들기 (만든 두 파일은 손으로 고치지 마세요)
    //   node --test tools/duel.test.mjs      규칙 검사
    // 두 기기가 같은 입력으로 같은 결과를 내야 하므로 정수만 씁니다. 시간은 1초 30틱, 위치는 대부분 1/100칸입니다.
    // 문법은 build-duel.mjs가 옮길 수 있는 것만 씁니다: const/let/while/for/중괄호 있는 if, 삼항, div(), str(), zeros().

    static let TPS: Int = 30
    static let W: Int = 320
    static let H: Int = 180
    static let GAMES: Int = 17
    /** 규칙이 바뀌면 올립니다. 규칙 버전이 다른 두 기기는 대결을 시작하지 않습니다. */
    static let RULES: Int = 4

    // ---- 종목표 ---------------------------------------------------------------------------------------------------
    static let TITLES: [String] = ["쪽지 피구", "종이공 배구", "전자석 줄다리기", "왕관 뺏기", "장애물 경주", "분필 꼬리잡기", "사라지는 책갈피", "문구 낚시", "땅따먹기", "책장 정리", "몰래 만화책", "청소 당번", "기억력 대결", "종이비행기 착륙", "포스터 수선", "펫 세기", "지우개 따먹기"]
    /** 제한 시간(초). 한 경기는 길어도 2분입니다. */
    static let SECONDS: [Int] = [60, 90, 45, 45, 75, 90, 75, 60, 75, 120, 60, 75, 52, 68, 60, 68, 110]
    static let GROUPS: [String] = ["맞대결", "순발력", "심리전", "집중력"]
    static let GOALS: [String] = ["먼저 5번 맞히면 승리", "먼저 5점을 내면 승리", "필통을 내 선까지 끌어오면 승리", "왕관을 먼저 20초 쓰면 승리", "먼저 완주하면 승리", "먼저 3점을 내면 승리", "먼저 다섯 번 놓치면 패배", "문구 점수가 높으면 승리", "칸을 더 많이 차지하면 승리", "상대 책장이 먼저 넘치면 승리 (시간이 다 되면 많이 꽂은 쪽)", "선생님 몰래 더 많이 읽으면 승리", "먼지를 더 많이 치우면 승리", "제자리를 더 많이 찾으면 승리 (같으면 먼저 낸 쪽)", "표적에 더 가까우면 승리", "더 꼼꼼히 고치면 승리", "맞힌 점수가 높으면 승리 (같으면 먼저 낸 쪽)", "상대 지우개 셋을 먼저 떨어뜨리면 승리"]
    static let CONTROLS: [String] = ["← → 이동 · 스페이스 던지기 (닿기 직전엔 받아치기)", "← → 이동 · 스페이스 짧게 넘기기, 길게 강타 (↓와 함께 떼면 짧은 공)", "스페이스를 눌러 당기고, 뜨거워지면 떼서 식히기", "방향키로 달려가 부딪히면 왕관을 뺏어요 · 스페이스 돌진", "↑ 뛰기 (책탑은 두 번) · ↓ 미끄러지기 · 게이지가 차면 스페이스 질주", "방향키 네 개로 꺾기 (선과 벽에 닿으면 상대 점수)", "← → 이동 · ↓ 금 간 책갈피에서 내려가기 (파란 것은 옆으로만 · 압정 조심)", "스페이스로 자석 내리기 · 클립 1 · 금색 집게 3 · 물고기 5 · 압정 -2", "방향키로 선을 그어 내 땅으로 돌아오기", "← → 옮기기 · ↑ 돌리기 · ↓ 빨리 내리기 · 스페이스 바로 꽂기", "스페이스를 누르는 동안 읽기 · 분필이 멈추면 얼른 떼기", "← → 펫 고르기 · ↑ ↓ 청소할 곳 고르기 (상대에게는 안 보여요)", "방향키 이동 · 스페이스 놓기와 집기 · 다 놓으면 이렇게 제출하기", "↑ ↓ 각도 · ← → 힘 (바람과 움직이는 표적을 보세요)", "방향키로 조금씩 움직이기 · 스페이스를 누르는 동안 붙이기 (글자는 피하기)", "보여 주는 목도리만 세기 · ↑ ↓ 수 맞추기 · 스페이스로 결정", "↑ ↓ 지우개 고르기 · ← → 방향 · 스페이스를 눌러 힘을 모으고 떼면 튕기기"]

    @discardableResult func seconds(_ which: Int) -> Int { return Self.SECONDS[which]; }
    @discardableResult func category(_ which: Int) -> Int { return which == 16 ? 0 : which == 9 ? 3 : div(which, 4); }

    // ---- 한 경기의 상태 -------------------------------------------------------------------------------------------
    // s는 두 기기가 같아야 하는 상태, u는 이 기기에서만 쓰는 조작 중 상태입니다.
    var s: [Int] = []
    var u: [Int] = []
    var game: Int = 0
    var tick: Int = 0
    var me: Int = 0
    var startSeed: Int = 0
    var duration: Int = 0

    static let OVER: Int = 2// 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김
    static let RNG: Int = 3
    static let KEY: Int = 4
    static let OLD: Int = 6
    static let LEFT: Int = 1
    static let RIGHT: Int = 2
    static let UP: Int = 4
    static let DOWN: Int = 8
    static let SPACE: Int = 16
    /** 두 사람이 마주 보는 종목은 둘째 사람 화면을 좌우로 뒤집어 누구나 왼쪽에서 겨룹니다. 피구는 위아래로 봅니다. */
    static let MIRROR: [Int] = [0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1]
    /** 누르는 대로 상대에게 보내는 종목. 나머지는 고른 답만 마감 때 비공개로 냅니다. */
    static let OPENLY: [Int] = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 0, 1]

    @discardableResult func rnd(_ n: Int) -> Int {
      var x = s[Self.RNG]
      x = 48271 * (x % 44488) - 3399 * div(x, 44488)
      if (x <= 0) { x += 2147483647; }
      s[Self.RNG] = x
      return div(x, 16) % n
    }
    @discardableResult func on(_ yes: Bool) -> Int { return yes ? 1 : 0; }
    @discardableResult func held(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) != 0; }
    @discardableResult func pressed(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) != 0 && (s[Self.OLD + p] & key) == 0; }
    @discardableResult func released(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) == 0 && (s[Self.OLD + p] & key) != 0; }
    @discardableResult func clamp(_ v: Int, _ low: Int, _ high: Int) -> Int { return max(low, min(high, v)); }
    /** 점수가 높은 쪽 승리. low가 참이면 낮은 쪽(오차·실수) 승리. */
    func finish(_ a: Int, _ b: Int, _ low: Bool) {
      if (s[Self.OVER] != 0) { return; }
      s[Self.OVER] = a == b ? 3 : (a > b) != low ? 1 : 2
    }
    @discardableResult func isqrt(_ n: Int) -> Int {
      var r = 0
      var bit = 1 << 14
      while (bit > 0) {
        let next = r + bit
        if (next <= 46340 && next * next <= n) { r = next; }
        bit = bit >> 1
      }
      return r
    }

    // ---- 입력 기록 ------------------------------------------------------------------------------------------------
    // 입력은 틱 번호와 함께 남기고, 늦게 온 입력이 있으면 처음부터 다시 계산합니다(한 경기는 길어도 3600틱).
    static let INPUTS: Int = 3601// 한 틱에 하나씩만 남으므로 쉬지 않고 눌러도 넘치지 않습니다
    var inTick: [Int] = []
    var inValue: [Int] = []
    var inCount: [Int] = []
    var sealValue: [Int] = []
    var feedFrom: [Int] = []
    var stale: Bool = false
    // 그림이 한 틱 사이를 매끄럽게 잇도록 남겨 두는 바로 앞 틱의 상태. 승부에는 쓰지 않습니다.
    static let KEPTBACK: Int = 172
    var was: [Int] = []

    func start(_ which: Int, _ seed: Int, _ side: Int) {
      game = which
      startSeed = max(1, seed % 2147483646)
      me = side
      duration = Self.SECONDS[which] * Self.TPS
      inTick = zeros(Self.INPUTS * 2)
      inValue = zeros(Self.INPUTS * 2)
      inCount = zeros(2)
      sealValue = zeros(64)
      stale = false
      reset()
      uiStart()
    }
    func reset() {
      tick = 0
      feedFrom = zeros(2)
      s = zeros(Self.STATE[game])
      s[Self.RNG] = startSeed
      was = zeros(Self.KEPTBACK)
      for i in stride(from: 0, to: 5, by: 1) { rnd(2); }
      if (game == 0) { dodgeStart(); }
      if (game == 1) { volleyStart(); }
      if (game == 3) { crownStart(); }
      if (game == 4) { raceStart(); }
      if (game == 5) { chalkStart(); }
      if (game == 6) { pageStart(); }
      if (game == 7) { fishStart(); }
      if (game == 8) { landStart(); }
      if (game == 9) { booksStart(); }
      if (game == 10) { comicStart(); }
      if (game == 11) { cleanStart(); }
      if (game == 12) { memoryStart(); }
      if (game == 13) { planeStart(); }
      if (game == 14) { posterStart(); }
      if (game == 15) { rollStart(); }
      if (game == 16) { rubberStart(); }
    }
    /** 한쪽의 입력을 더합니다. 이미 지나간 틱이면 다음 run에서 처음부터 다시 계산합니다. */
    func feed(_ side: Int, _ at: Int, _ value: Int) {
      var n = inCount[side]
      if (n >= Self.INPUTS) { return; }
      while (n > 0 && inTick[side * Self.INPUTS + n - 1] > at) {
        inTick[side * Self.INPUTS + n] = inTick[side * Self.INPUTS + n - 1]
        inValue[side * Self.INPUTS + n] = inValue[side * Self.INPUTS + n - 1]
        n -= 1
      }
      inTick[side * Self.INPUTS + n] = at
      inValue[side * Self.INPUTS + n] = value
      inCount[side] += 1
      if (at < tick) { stale = true; }
    }
    /** 받은 입력을 모두 지웁니다. 서버의 기록으로 다시 채울 때 씁니다. */
    func forget() {
      inCount = zeros(2)
      sealValue = zeros(64)
      stale = true
    }
    /** 비공개 선택 하나. 값은 0부터이고 두 사람 것이 다 모여야 그 틱을 지나갑니다. */
    func unseal(_ side: Int, _ turn: Int, _ value: Int) { sealValue[turn * 2 + side] = value + 1; }
    @discardableResult func hasSeal(_ side: Int, _ turn: Int) -> Bool { return sealValue[turn * 2 + side] != 0; }
    /** 비공개 선택을 마감하는 틱. 그런 차례가 없으면 -1입니다. */
    @discardableResult func sealTick(_ turn: Int) -> Int {
      if (game == 11 && turn < Self.SHIFTS) { return turn * Self.SHIFT + Self.SEND; }
      if (game == 12 && turn < 1) { return s[Self.DUE]; }
      if (game == 13 && turn < Self.THROWS) { return turn * Self.FLIGHTS + Self.THROW; }
      if (game == 15 && turn < Self.ROLLS) { return turn * Self.ROLL + Self.CALL; }
      return -1
    }
    @discardableResult func sealTurn() -> Int {
      if (game == 11) { return div(tick, Self.SHIFT); }
      if (game == 13) { return div(tick, Self.FLIGHTS); }
      if (game == 15) { return div(tick, Self.ROLL); }
      return 0
    }
    /** 지금 틱이 공개를 기다리는 자리인지. */
    @discardableResult func waiting() -> Bool {
      let turn = sealTurn()
      return s[Self.OVER] == 0 && sealTick(turn) == tick && (!hasSeal(0, turn) || !hasSeal(1, turn))
    }
    /** 목표 틱까지 계산합니다. 상대의 비공개 선택이 아직 없으면 그 앞에서 기다립니다. */
    func run(_ target: Int) {
      var goal = target
      if (stale) {
        stale = false
        goal = max(target, tick)
        reset()
      }
      while (tick < goal && s[Self.OVER] == 0 && !waiting()) { step(); }
    }
    /** 끊긴 자리로 되돌립니다. 그 틱까지 다시 계산하고 멈춥니다. */
    func rewind(_ target: Int) {
      reset()
      stale = false
      while (tick < target && s[Self.OVER] == 0 && !waiting()) { step(); }
    }
    func step() {
      let kept = min(Self.KEPTBACK, s.count)
      for i in stride(from: 0, to: kept, by: 1) { was[i] = s[i]; }
      for p in stride(from: 0, to: 2, by: 1) {
        while (feedFrom[p] < inCount[p] && inTick[p * Self.INPUTS + feedFrom[p]] <= tick) {
          let value = inValue[p * Self.INPUTS + feedFrom[p]]
          feedFrom[p] += 1
          if (value < 100) { s[Self.KEY + p] = value; } else if (game == 12) { memoryHand(p); }
        }
      }
      if (game == 0) { dodgeStep(); }
      if (game == 1) { volleyStep(); }
      if (game == 2) { magnetStep(); }
      if (game == 3) { crownStep(); }
      if (game == 4) { raceStep(); }
      if (game == 5) { chalkStep(); }
      if (game == 6) { pageStep(); }
      if (game == 7) { fishStep(); }
      if (game == 8) { landStep(); }
      if (game == 9) { booksStep(); }
      if (game == 10) { comicStep(); }
      if (game == 11) { cleanStep(); }
      if (game == 12) { memoryStep(); }
      if (game == 13) { planeStep(); }
      if (game == 14) { posterStep(); }
      if (game == 15) { rollStep(); }
      if (game == 16) { rubberStep(); }
      s[Self.OLD] = s[Self.KEY]
      s[Self.OLD + 1] = s[Self.KEY + 1]
      tick += 1
      if (tick >= duration) { timeUp(); }
    }
    func timeUp() {
      if (game == 2) { finish(-s[Self.ROPE], s[Self.ROPE], false); } else if (game == 4) { finish(s[Self.DIST], s[Self.DIST + 1], false); } else if (game == 15) { finish(rollRank(0), rollRank(1), false); } else { finish(s[0], s[1], game == 6); }
    }
    /** 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김. */
    @discardableResult func result() -> Int { return s[Self.OVER]; }
    /** 두 기기의 상태가 같은지 견주는 값. */
    @discardableResult func digest() -> Int {
      var h = 7
      for i in stride(from: 0, to: s.count, by: 1) { h = (h * 31 + s[i] % 1000003 + 1000003) % 1000003; }
      return (h * 31 + tick) % 1000003
    }

    static let STATE: [Int] = [64, 32, 16, 32, 176, 2072, 2336, 104, 1632, 824, 16, 28, 24, 32, 1240, 172, 56]

    // ---- 0 쪽지 피구 ----------------------------------------------------------------------------------------------
    static let DLANE: Int = 8
    static let DCOOL: Int = 10
    static let DSAFE: Int = 12
    static let DARM: Int = 14
    static let DHIT: Int = 16
    static let NOTE: Int = 20// 8장 × [던진 사람 1/2, 칸, 남은 틱, 전체 틱]
    static let FLIGHT: Int = 27// 가장 빠를 때 건너가는 틱
    static let CATCH: Int = 8// 닿기 전 이 틱부터 받아칠 수 있습니다

    func dodgeStart() { s[Self.DLANE] = 1; s[Self.DLANE + 1] = 1; }
    /** 처음에는 1.3초 걸려 날아가고, 갈수록 빨라져 26초부터는 0.9초입니다. */
    @discardableResult func dodgeFlight() -> Int { return max(Self.FLIGHT, 40 - div(tick, 60)); }
    func dodgeStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.DCOOL + p] = max(0, s[Self.DCOOL + p] - 1)
        s[Self.DSAFE + p] = max(0, s[Self.DSAFE + p] - 1)
        s[Self.DARM + p] = max(0, s[Self.DARM + p] - 1)
        s[Self.DHIT + p] = max(0, s[Self.DHIT + p] - 1)
        s[Self.DLANE + p] = clamp(s[Self.DLANE + p] + on(pressed(p, Self.RIGHT)) - on(pressed(p, Self.LEFT)), 0, 2)
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (pressed(p, Self.SPACE)) {
          var back = -1
          var empty = -1
          for i in stride(from: 0, to: 8, by: 1) {
            let n = Self.NOTE + i * 4
            if (s[n] == 2 - p && s[n + 1] == s[Self.DLANE + p] && s[n + 2] <= Self.CATCH) { back = n; }
            if (s[n] == 0) { empty = n; }
          }
          if (back >= 0) {
            // 닿기 직전에 누르면 더 빠르게 되돌아갑니다.
            s[back] = p + 1
            s[back + 2] = dodgeFlight() - 10
            s[back + 3] = s[back + 2]
            s[Self.DARM + p] = 8
          } else if (s[Self.DCOOL + p] == 0 && empty >= 0) {
            s[empty] = p + 1
            s[empty + 1] = s[Self.DLANE + p]
            s[empty + 2] = dodgeFlight()
            s[empty + 3] = s[empty + 2]
            s[Self.DCOOL + p] = 24
            s[Self.DARM + p] = 8
          }
        }
      }
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] != 0) {
          s[n + 2] -= 1
          if (s[n + 2] <= 0) {
            let from = s[n] - 1
            let to = 1 - from
            if (s[Self.DLANE + to] == s[n + 1] && s[Self.DSAFE + to] == 0) {
              s[from] += 1
              s[Self.DSAFE + to] = 32
              s[Self.DHIT + to] = 18
            }
            s[n] = 0
          }
        }
      }
      if (s[0] >= 5 || s[1] >= 5) { finish(s[0], s[1], false); }
    }

    // ---- 1 종이공 배구 --------------------------------------------------------------------------------------------
    static let VX: Int = 8
    static let VHOLD: Int = 10
    static let VSWING: Int = 12
    static let VHARD: Int = 14
    static let BX: Int = 16
    static let BY: Int = 17
    static let BDX: Int = 18
    static let BDY: Int = 19
    static let VWAIT: Int = 20
    static let VSIDE: Int = 21// 공이 떨어지는 쪽
    static let VRALLY: Int = 22
    static let VLAST: Int = 23// 방금 점수를 낸 사람 1/2
    static let FLOOR: Int = 15800
    static let FALL: Int = 22

    func volleyStart() {
      s[Self.VX] = 8000
      s[Self.VX + 1] = 24000
      volleyServe(rnd(2))
    }
    func volleyServe(_ side: Int) {
      s[Self.VSIDE] = side
      s[Self.VWAIT] = 40
      s[Self.BX] = side == 0 ? 8000 : 24000
      s[Self.BY] = 5000
      s[Self.BDX] = 0
      s[Self.BDY] = 0
      s[Self.VRALLY] = 0
    }
    func volleyStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        let low = p == 0 ? 1700 : 18000
        s[Self.VX + p] = clamp(s[Self.VX + p] + (on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))) * 300, low, low + 12300)
        if (held(p, Self.SPACE)) { s[Self.VHOLD + p] = min(30, s[Self.VHOLD + p] + 1); }
        s[Self.VSWING + p] = max(0, s[Self.VSWING + p] - 1)
        if (released(p, Self.SPACE)) {
          s[Self.VSWING + p] = 6
          s[Self.VHARD + p] = s[Self.VHOLD + p] >= 8 && !held(p, Self.DOWN) ? 1 : 0 // ↓: 강타인 척하다 떼는 순간 짧은 공으로
          s[Self.VHOLD + p] = 0
        }
      }
      if (s[Self.VWAIT] > 0) { s[Self.VWAIT] -= 1; return; }
      // 타격을 착지보다 먼저 봅니다. 같은 틱이면 친 것으로 칩니다.
      let side = s[Self.VSIDE]
      if (s[Self.VSWING + side] > 0 && abs(s[Self.BX] - s[Self.VX + side]) <= 2600 && s[Self.BY] >= 9000) {
        let hard = s[Self.VHARD + side]
        let time = max(24, (hard == 1 ? 38 : 50) - s[Self.VRALLY]) // 주고받을수록 빨라집니다
        let reach = hard == 1 ? 13000 : 3600
        let goal = side == 0 ? 16000 + reach : 16000 - reach
        s[Self.BDX] = div(goal - s[Self.BX], time)
        s[Self.BDY] = div(Self.FLOOR - s[Self.BY] - div(Self.FALL * time * (time + 1), 2), time)
        s[Self.VSIDE] = 1 - side
        s[Self.VSWING + side] = 0
        s[Self.VRALLY] = min(12, s[Self.VRALLY] + 1)
      }
      s[Self.BDY] += Self.FALL
      s[Self.BX] += s[Self.BDX]
      s[Self.BY] += s[Self.BDY]
      if (s[Self.BY] >= Self.FLOOR) {
        let lost = s[Self.VSIDE]
        s[1 - lost] += 1
        s[Self.VLAST] = 2 - lost
        if (s[1 - lost] >= 5) { finish(s[0], s[1], false); return; }
        volleyServe(lost)
      }
    }

    // ---- 2 전자석 줄다리기 ----------------------------------------------------------------------------------------
    static let ROPE: Int = 8// 음수면 첫째 쪽으로 끌려옴
    static let PULL: Int = 9
    static let HEAT: Int = 10
    static let COLD: Int = 12
    static let LINE: Int = 7000

    func magnetStep() {
      var force = 0
      for p in stride(from: 0, to: 2, by: 1) {
        var f = 0
        if (s[Self.COLD + p] > 0) {
          s[Self.COLD + p] -= 1
          s[Self.HEAT + p] = div(s[Self.COLD + p] * 200, 60)
        } else if (held(p, Self.SPACE)) {
          // 뜨거울수록 세지만 3초 넘게 누르면 2초 동안 꺼집니다.
          f = s[Self.HEAT + p] > 120 ? 50 : 30
          s[Self.HEAT + p] += 2
          if (s[Self.HEAT + p] >= 200) { s[Self.COLD + p] = 60; f = 0; }
        } else {
          s[Self.HEAT + p] = max(0, s[Self.HEAT + p] - 3)
        }
        force += p == 0 ? -f : f
      }
      s[Self.PULL] = div(s[Self.PULL] * 9 + force, 10)
      s[Self.ROPE] += s[Self.PULL]
      if (abs(s[Self.ROPE]) >= Self.LINE) { finish(-s[Self.ROPE], s[Self.ROPE], false); }
    }

    // ---- 3 왕관 뺏기 ----------------------------------------------------------------------------------------------
    static let CX: Int = 8
    static let CY: Int = 10
    static let FACEX: Int = 12
    static let FACEY: Int = 14
    static let DASH: Int = 16
    static let REST: Int = 18// 다시 돌진하기까지 남은 틱
    static let CROWNED: Int = 20// 0 바닥, 1/2 쓴 사람
    static let GUARD: Int = 21
    static let KX: Int = 22
    static let KY: Int = 23
    static let STUN: Int = 24// 왕관을 뺏겨 어질어질한 틱
    static let DASHES: Int = 7
    static let AGAIN: Int = 36
    static let REIGN: Int = 600// 20초
    // 네 귀퉁이에 두어 시작 자리에서 왕관까지, 위에서 아래까지 곧장 달릴 수 있습니다.
    static let DESKS: [Int] = [88, 72, 32, 16, 200, 72, 32, 16, 88, 132, 32, 16, 200, 132, 32, 16]

    func crownStart() {
      s[Self.CX] = 4000
      s[Self.CX + 1] = 28000
      s[Self.CY] = 11000
      s[Self.CY + 1] = 11000
      s[Self.FACEX] = 1
      s[Self.FACEX + 1] = -1
      s[Self.KX] = 16000
      s[Self.KY] = 11000
    }
    @discardableResult func crownFree(_ x: Int, _ y: Int) -> Bool {
      // 맨 위에서도 머리 위의 왕관이 점수판에 가리지 않습니다.
      if (x < 1700 || x > 30300 || y < 5500 || y > 16900) { return false; }
      for i in stride(from: 0, to: 4, by: 1) {
        let d = i * 4
        if (x > (Self.DESKS[d] - 7) * 100 && x < (Self.DESKS[d] + Self.DESKS[d + 2] + 7) * 100 && y > (Self.DESKS[d + 1] - 6) * 100 && y < (Self.DESKS[d + 1] + Self.DESKS[d + 3] + 6) * 100) { return false; }
      }
      return true
    }
    @discardableResult func near(_ dx: Int, _ dy: Int, _ reach: Int) -> Bool { return abs(dx) <= reach && abs(dy) <= reach && dx * dx + dy * dy <= reach * reach; }
    /** 부딪히기만 하면 빼앗습니다. 쓴 쪽이 조금 느려서 가만히 두면 따라잡힙니다. */
    func crownStep() {
      s[Self.GUARD] = max(0, s[Self.GUARD] - 1)
      for p in stride(from: 0, to: 2, by: 1) {
        let wears = s[Self.CROWNED] == p + 1
        s[Self.REST + p] = max(0, s[Self.REST + p] - 1)
        if (s[Self.STUN + p] > 0) {
          s[Self.STUN + p] -= 1
        } else {
          var dx = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
          var dy = on(held(p, Self.DOWN)) - on(held(p, Self.UP))
          var speed = wears ? 235 : 265
          if (s[Self.DASH + p] > 0) {
            dx = s[Self.FACEX + p]
            dy = s[Self.FACEY + p]
            speed = wears ? 520 : 580
            s[Self.DASH + p] -= 1
          } else {
            if (dx != 0 || dy != 0) { s[Self.FACEX + p] = dx; s[Self.FACEY + p] = dy; }
            if (pressed(p, Self.SPACE) && s[Self.REST + p] == 0) { s[Self.DASH + p] = Self.DASHES; s[Self.REST + p] = Self.AGAIN; }
          }
          if (dx != 0 && dy != 0) { speed = div(speed * 7, 10); }
          if (dx != 0 && crownFree(s[Self.CX + p] + dx * speed, s[Self.CY + p])) { s[Self.CX + p] += dx * speed; }
          if (dy != 0 && crownFree(s[Self.CX + p], s[Self.CY + p] + dy * speed)) { s[Self.CY + p] += dy * speed; }
        }
      }
      if (s[Self.CROWNED] == 0) {
        let a = near(s[Self.CX] - s[Self.KX], s[Self.CY] - s[Self.KY], 1500)
        let b = near(s[Self.CX + 1] - s[Self.KX], s[Self.CY + 1] - s[Self.KY], 1500)
        if (a && b) {
          // 둘이 동시에 집으면 왕관이 튕겨 나갑니다.
          s[Self.KX] = 16000
          s[Self.KY] = s[Self.KY] < 11000 ? 16200 : 6000
        } else if (a || b) {
          s[Self.CROWNED] = a ? 1 : 2
          s[Self.GUARD] = 30
        }
      } else if (s[Self.GUARD] == 0 && near(s[Self.CX] - s[Self.CX + 1], s[Self.CY] - s[Self.CY + 1], 1800)) {
        let loser = s[Self.CROWNED] - 1
        s[Self.CROWNED] = 2 - loser
        s[Self.GUARD] = 36
        s[Self.STUN + loser] = 18
        s[Self.DASH + loser] = 0
      }
      if (s[Self.CROWNED] != 0) {
        s[s[Self.CROWNED] - 1] += 1
        if (s[s[Self.CROWNED] - 1] >= Self.REIGN) { finish(s[0], s[1], false); }
      }
    }

    // ---- 4 장애물 경주 --------------------------------------------------------------------------------------------
    static let DIST: Int = 8
    static let PACE: Int = 10
    static let RISE: Int = 12// 뛰어오른 높이
    static let RISING: Int = 14
    static let SLIDE: Int = 16
    static let TRIP: Int = 18
    static let NEXT: Int = 20
    static let LEAPS: Int = 22// 이번에 뛴 횟수 (두 번까지)
    static let EARLY: Int = 24// 내려앉기 직전에 누른 ↑를 기억
    static let CHARGE: Int = 26// 질주 게이지 0~100
    static let RUSH: Int = 28
    static let NICE: Int = 30// 아슬아슬하게 피한 표시
    static let BLOCK: Int = 32// 위치(칸)
    static let BLOCKKIND: Int = 104// 0 필통, 1 매달린 자, 2 책탑(두 번 뛰기), 3 굴러오는 공, 4 날아오는 비행기, 5·6 깜짝 상자(뛰기·미끄러지기)
    static let COURSE: Int = 7600
    static let BLOCKS: Int = 72
    static let SPRINT: Int = 60
    static let PEEK: Int = 100// 깜짝 상자가 열리는 거리

    func raceStart() {
      var x = 300
      var last = 0
      for i in stride(from: 0, to: Self.BLOCKS, by: 1) {
        let far = div(x * 100, Self.COURSE)
        var kind = rnd(2)
        if (far > 14 && rnd(100) < 22) { kind = 2; }
        if (far > 26 && rnd(100) < 34) { kind = 3 + rnd(2); }
        if (far > 44 && rnd(100) < 30) { kind = 5 + rnd(2); }
        // 다음 장애물까지의 틱. 갈수록 촘촘하고, 가끔 바로 이어집니다.
        var gap = 30 - div(far, 9) + rnd(14) + (i < 6 ? 18 - i * 3 : 0)
        if (far > 32 && rnd(100) < 34) { gap = 13 + rnd(5); }
        if (kind == 2 || last == 2) { gap = max(gap, 21); }
        if (kind > 4) { gap = max(gap, 24); }
        x += div(gap * (440 + far * 2), 100)
        last = kind
        s[Self.BLOCK + i] = x < Self.COURSE - 90 ? x : 99999
        s[Self.BLOCKKIND + i] = kind
      }
      s[Self.PACE] = 390
      s[Self.PACE + 1] = 390
    }
    /** 이 장애물을 지금 자세로 지나갈 수 있는지. */
    @discardableResult func raceClear(_ p: Int, _ kind: Int) -> Bool {
      if (kind == 2) { return s[Self.RISE + p] >= 2300; }
      if (kind == 1 || kind == 4 || kind == 6) { return s[Self.SLIDE + p] > 0 && s[Self.RISE + p] < 600; }
      return s[Self.RISE + p] >= 800
    }
    func raceLeap(_ p: Int) {
      s[Self.LEAPS + p] += 1
      s[Self.RISING + p] = s[Self.LEAPS + p] == 1 ? 400 : 370
      s[Self.SLIDE + p] = 0
      s[Self.EARLY + p] = 0
    }
    func raceStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.SLIDE + p] = max(0, s[Self.SLIDE + p] - 1)
        s[Self.EARLY + p] = max(0, s[Self.EARLY + p] - 1)
        s[Self.NICE + p] = max(0, s[Self.NICE + p] - 1)
        if (s[Self.TRIP + p] > 0) {
          s[Self.TRIP + p] -= 1
        } else {
          if (pressed(p, Self.UP)) {
            if (s[Self.LEAPS + p] < 2) { raceLeap(p); } else { s[Self.EARLY + p] = 5; }
          }
          if (pressed(p, Self.DOWN)) {
            s[Self.SLIDE + p] = 16
            if (s[Self.LEAPS + p] > 0) { s[Self.RISING + p] = -900; }
          }
          if (pressed(p, Self.SPACE) && s[Self.CHARGE + p] >= 100) { s[Self.CHARGE + p] = 0; s[Self.RUSH + p] = Self.SPRINT; }
          if (s[Self.LEAPS + p] > 0) {
            s[Self.RISE + p] += s[Self.RISING + p]
            s[Self.RISING + p] -= 48
            if (s[Self.RISE + p] <= 0) {
              s[Self.RISE + p] = 0
              s[Self.LEAPS + p] = 0
              if (s[Self.EARLY + p] > 0) { raceLeap(p); }
            }
          }
          // 미끄러지면 조금 느려서 계속 엎드려 있으면 손해입니다.
          var go = s[Self.SLIDE + p] > 0 ? div(s[Self.PACE + p] * 88, 100) : s[Self.PACE + p]
          if (s[Self.RUSH + p] > 0) { s[Self.RUSH + p] -= 1; go = div(go * 14, 10); }
          s[Self.DIST + p] += go
          let n = s[Self.NEXT + p]
          if (n < Self.BLOCKS && s[Self.DIST + p] >= s[Self.BLOCK + n] * 100) {
            s[Self.NEXT + p] += 1
            let kind = s[Self.BLOCKKIND + n]
            if (raceClear(p, kind)) {
              // 바로 앞에서 아슬아슬하게 피할수록 빨라지고 질주 게이지도 많이 찹니다.
              let close = kind == 2 ? s[Self.RISING + p] > 0 : s[Self.SLIDE + p] > 0 ? s[Self.SLIDE + p] >= 11 : s[Self.RISING + p] > 130
              s[Self.PACE + p] = min(640, s[Self.PACE + p] + (close ? 11 : 5))
              s[Self.CHARGE + p] = min(100, s[Self.CHARGE + p] + (close ? 22 : 9))
              if (close) { s[Self.NICE + p] = 14; }
            } else {
              s[Self.PACE + p] = max(390, s[Self.PACE + p] - 110)
              s[Self.TRIP + p] = 26
              s[Self.RISE + p] = 0
              s[Self.LEAPS + p] = 0
              s[Self.SLIDE + p] = 0
              s[Self.RUSH + p] = 0
            }
          }
        }
        s[p] = min(100, div(s[Self.DIST + p], Self.COURSE))
      }
      let a = s[Self.DIST] >= Self.COURSE * 100
      let b = s[Self.DIST + 1] >= Self.COURSE * 100
      if (a || b) { finish(on(a), on(b), false); }
    }

    // ---- 네 방향 조종 (꼬리잡기·땅따먹기) --------------------------------------------------------------------------
    static let HX: Int = 8
    static let HY: Int = 10
    static let DIR: Int = 12// 0 위, 1 오른쪽, 2 아래, 3 왼쪽, 4 멈춤
    static let TURNS: Int = 14// 미리 눌러 둔 방향 둘 (5진수, 0은 없음)
    static let DX4: [Int] = [0, 1, 0, -1]
    static let DY4: [Int] = [-1, 0, 1, 0]

    func steerAdd(_ p: Int, _ way: Int) { s[Self.TURNS + p] = s[Self.TURNS + p] == 0 ? way + 1 : s[Self.TURNS + p] % 5 + (way + 1) * 5; }
    /** 누른 방향을 줄 세웁니다. 마주 보는 두 키를 함께 누르면 고르지 않은 것입니다. 그래야 두 자리가 똑같이 유리합니다. */
    func steer(_ p: Int) {
      let dy = on(pressed(p, Self.DOWN)) - on(pressed(p, Self.UP))
      let dx = on(pressed(p, Self.RIGHT)) - on(pressed(p, Self.LEFT))
      if (dy != 0) { steerAdd(p, 1 + dy); }
      if (dx != 0) { steerAdd(p, 2 - dx); }
    }
    /** 한 칸 움직이기 직전에 방향 하나를 꺼냅니다. 뒤로 돌기는 back일 때만 됩니다. */
    func steerTurn(_ p: Int, _ back: Bool) {
      var look = true
      while (look && s[Self.TURNS + p] > 0) {
        let want = s[Self.TURNS + p] % 5 - 1
        s[Self.TURNS + p] = div(s[Self.TURNS + p], 5)
        if (want != s[Self.DIR + p] && (back || s[Self.DIR + p] == 4 || (want + 2) % 4 != s[Self.DIR + p])) { s[Self.DIR + p] = want; look = false; }
      }
    }

    // ---- 5 분필 꼬리잡기 ------------------------------------------------------------------------------------------
    static let PAUSE: Int = 16
    static let BEAT: Int = 17
    static let CRASH: Int = 18// 부딪힌 사람 비트
    static let AGE: Int = 19// 이번 차례가 시작하고 지난 틱
    static let RING: Int = 20// 지워진 가장자리의 두께
    static let BOARD: Int = 24// 0 빈칸, 1·2 분필 선, 3 지워진 가장자리
    static let CW: Int = 64
    static let CH: Int = 32
    static let CLOSING: Int = 480

    func chalkStart() { chalkRound(); }
    func chalkRound() {
      for i in stride(from: 0, to: Self.CW * Self.CH, by: 1) { s[Self.BOARD + i] = 0; }
      let y = 10 + rnd(12)
      s[Self.HX] = 8
      s[Self.HX + 1] = Self.CW - 9
      s[Self.HY] = y
      s[Self.HY + 1] = y
      s[Self.DIR] = 1
      s[Self.DIR + 1] = 3
      s[Self.TURNS] = 0
      s[Self.TURNS + 1] = 0
      s[Self.BOARD + y * Self.CW + s[Self.HX]] = 1
      s[Self.BOARD + y * Self.CW + s[Self.HX + 1]] = 2
      s[Self.PAUSE] = 40
      s[Self.BEAT] = 0
      s[Self.AGE] = 0
      s[Self.RING] = 0
    }
    /** 한 칸 가는 틱: 5초와 12초에 빨라집니다. */
    @discardableResult func chalkPace() -> Int { return s[Self.AGE] < 150 ? 4 : s[Self.AGE] < 360 ? 3 : 2; }
    /** 가장자리를 한 줄 지웁니다. 그 줄에 있던 머리는 부딪힌 것입니다. */
    func chalkClose() {
      let r = s[Self.RING]
      for i in stride(from: 0, to: Self.CW * Self.CH, by: 1) {
        let x = i % Self.CW
        let y = div(i, Self.CW)
        if (min(min(x, Self.CW - 1 - x), min(y, Self.CH - 1 - y)) == r) { s[Self.BOARD + i] = 3; }
      }
      s[Self.RING] = r + 1
    }
    func chalkStep() {
      for p in stride(from: 0, to: 2, by: 1) { steer(p); }
      if (s[Self.PAUSE] > 0) {
        s[Self.PAUSE] -= 1
        if (s[Self.PAUSE] == 0 && s[Self.CRASH] != 0) { s[Self.CRASH] = 0; chalkRound(); }
        return
      }
      s[Self.BEAT] += 1
      s[Self.AGE] += 1
      var crash = 0
      // 16초부터 가장자리가 1초에 한 줄씩 지워져 피하기만 할 수는 없습니다.
      if (s[Self.AGE] >= Self.CLOSING && s[Self.AGE] % 30 == 0 && s[Self.RING] < 15) {
        chalkClose()
        for p in stride(from: 0, to: 2, by: 1) {
          if (s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] == 3) { crash = crash | (p + 1); }
        }
      }
      if (crash == 0) {
        if (s[Self.BEAT] < chalkPace()) { return; }
        s[Self.BEAT] = 0
        for p in stride(from: 0, to: 2, by: 1) {
          steerTurn(p, false)
          s[Self.HX + p] += Self.DX4[s[Self.DIR + p]]
          s[Self.HY + p] += Self.DY4[s[Self.DIR + p]]
        }
        if (s[Self.HX] == s[Self.HX + 1] && s[Self.HY] == s[Self.HY + 1]) { crash = 3; }
        for p in stride(from: 0, to: 2, by: 1) {
          if (s[Self.HX + p] < 0 || s[Self.HX + p] >= Self.CW || s[Self.HY + p] < 0 || s[Self.HY + p] >= Self.CH) { crash = crash | (p + 1); } else if (s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] != 0) { crash = crash | (p + 1); }
        }
        for p in stride(from: 0, to: 2, by: 1) {
          s[Self.HX + p] = clamp(s[Self.HX + p], 0, Self.CW - 1)
          s[Self.HY + p] = clamp(s[Self.HY + p], 0, Self.CH - 1)
          if ((crash & (p + 1)) == 0) { s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] = p + 1; }
        }
      }
      if (crash != 0) {
        // 동시에 부딪히면 그 차례는 무득점입니다.
        if (crash == 1) { s[1] += 1; }
        if (crash == 2) { s[0] += 1; }
        s[Self.CRASH] = crash
        s[Self.PAUSE] = 30
        if (s[0] >= 3 || s[1] >= 3) { finish(s[0], s[1], false); }
      }
    }

    // ---- 6 사라지는 책갈피 ----------------------------------------------------------------------------------------
    static let PX: Int = 8
    static let PY: Int = 10
    static let PDY: Int = 12
    static let PROW: Int = 14// 서 있는 줄 + 1, 떨어지는 중이면 0
    static let PSAFE: Int = 16
    static let SCROLL: Int = 18
    static let POUCH: Int = 20// 방금 실수한 까닭 (0 없음, 1 압정, 2 화면 밖)
    static let COLS: Int = 8
    static let ROWS: Int = 136
    static let PAGE: Int = 24// 줄 × 8칸: 0 없음, 1 단단한 파란 책갈피, 2 금 감, 3 압정
    static let CREAK: Int = 1112// 밟고 선 틱
    static let SOLID: Int = 2200// 줄마다 왼쪽 절반에 남겨 둔 안전한 칸 (오른쪽 절반은 거울)
    static let HEARTS: Int = 5
    static let FOLD: Int = 26

    func pageSet(_ row: Int, _ col: Int, _ kind: Int) { s[Self.PAGE + row * Self.COLS + col] = kind; s[Self.PAGE + row * Self.COLS + Self.COLS - 1 - col] = kind; }
    func pageStart() {
      for r in stride(from: 0, to: Self.ROWS, by: 1) {
        // 두 사람의 길은 거울처럼 똑같습니다. 갈수록 압정이 늘고 단단한 칸이 줄어듭니다.
        let tack = min(30, 6 + div(r, 3))
        for k in stride(from: 0, to: 4, by: 1) {
          let roll = rnd(100)
          pageSet(r, k, roll < tack ? 3 : roll < tack + 24 ? 2 : roll < tack + 44 ? 1 : 0)
        }
      }
      var path = 2
      for r in stride(from: 0, to: Self.ROWS, by: 1) {
        // 안전한 길: 이 칸에 서서 옆 칸으로 나가 떨어지면 다음 줄의 안전한 칸입니다.
        s[Self.SOLID + r] = path
        pageSet(r, path, r < 4 || rnd(100) < 62 ? 1 : 2)
        let next = r < 2 ? path : path == 0 ? 1 : path == 3 ? 2 : path + rnd(2) * 2 - 1
        if (next != path) { pageSet(r, next, rnd(100) < 70 ? 0 : 2); }
        path = next
      }
      s[Self.PX] = 10000
      s[Self.PX + 1] = 22000
      s[Self.PY] = 6000
      s[Self.PY + 1] = 6000
      s[Self.PROW] = 3
      s[Self.PROW + 1] = 3
    }
    @discardableResult func pageLane(_ p: Int, _ row: Int) -> Int { return p == 0 ? s[Self.SOLID + row] : Self.COLS - 1 - s[Self.SOLID + row]; }
    /** 그 줄에서 발밑의 칸. 빈칸이면 -1입니다. 나란한 책갈피 사이는 그냥 걸어 지나갑니다. */
    @discardableResult func pageUnder(_ row: Int, _ x: Int) -> Int {
      let k = div(x, 4000)
      return x >= 0 && k < Self.COLS && row >= 0 && row < Self.ROWS && s[Self.PAGE + row * Self.COLS + k] != 0 ? k : -1
    }
    func pageStep() {
      s[Self.SCROLL] += 54 + div(tick, 13)
      var fold = zeros(2)
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.PSAFE + p] = max(0, s[Self.PSAFE + p] - 1)
        let was = s[Self.PROW + p] - 1
        let slot = was >= 0 ? div(s[Self.PX + p], 4000) : 0
        let dx = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
        s[Self.PX + p] = clamp(s[Self.PX + p] + dx * 330, 1000, 31000)
        if (was >= 0) {
          let here = pageUnder(was, s[Self.PX + p])
          // 파란 책갈피는 단단해서 ↓로 못 빠져나갑니다. 옆으로 걸어 나가야 합니다.
          if (here < 0) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 0; s[Self.PY + p] += 1; } else if (pressed(p, Self.DOWN) && s[Self.PAGE + was * Self.COLS + here] == 2) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 200; s[Self.PY + p] += 100; }
          let now = s[Self.PROW + p] == 0 ? -1 : div(s[Self.PX + p], 4000)
          if (now != slot && s[Self.PAGE + was * Self.COLS + slot] == 2) { fold[p] = was * Self.COLS + slot + 1; }
        } else {
          s[Self.PDY + p] = min(700, s[Self.PDY + p] + 58)
          let row = div(s[Self.PY + p] + 2999, 3000)
          s[Self.PY + p] += s[Self.PDY + p]
          if (s[Self.PY + p] >= row * 3000 && pageUnder(row, s[Self.PX + p]) >= 0) {
            s[Self.PY + p] = row * 3000
            s[Self.PDY + p] = 0
            s[Self.PROW + p] = row + 1
          }
        }
      }
      // 접히는 일은 두 사람이 다 움직인 뒤에 한꺼번에 합니다. 같은 틱의 착지와 접힘이 순서를 타지 않습니다.
      for p in stride(from: 0, to: 2, by: 1) {
        if (fold[p] > 0) { s[Self.PAGE + fold[p] - 1] = 0; }
        fold[p] = 0
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let row = s[Self.PROW + p] - 1
        if (row >= 0) {
          let at = row * Self.COLS + div(s[Self.PX + p], 4000)
          if (s[Self.PAGE + at] == 2) {
            s[Self.CREAK + at] += 1
            if (s[Self.CREAK + at] >= Self.FOLD) { s[Self.PAGE + at] = 0; }
          }
          if (s[Self.PAGE + at] == 3 && s[Self.PSAFE + p] == 0) { fold[p] = at + 1; }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (fold[p] > 0) { s[Self.PAGE + fold[p] - 1] = 0; s[p] += 1; s[Self.PSAFE + p] = 30; s[Self.POUCH + p] = 1; }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let row = s[Self.PROW + p] - 1
        if (row >= 0 && pageUnder(row, s[Self.PX + p]) < 0) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 0; s[Self.PY + p] += 1; }
        let y = s[Self.PY + p] - s[Self.SCROLL]
        if (y < 500 || y > 16000) {
          s[p] += 1
          var back = 0
          while (back < Self.ROWS - 1 && back * 3000 - s[Self.SCROLL] < 6500) { back += 1; }
          let col = pageLane(p, back)
          s[Self.PAGE + back * Self.COLS + col] = 1 // 돌아올 자리는 늘 단단합니다.
          s[Self.PROW + p] = back + 1
          s[Self.PY + p] = back * 3000
          s[Self.PX + p] = col * 4000 + 2000
          s[Self.PDY + p] = 0
          s[Self.PSAFE + p] = 36
          s[Self.POUCH + p] = 2
        }
      }
      if (s[0] >= Self.HEARTS || s[1] >= Self.HEARTS) { finish(s[0], s[1], true); }
    }

    // ---- 7 문구 낚시 ----------------------------------------------------------------------------------------------
    static let SWING: Int = 8// 0~440
    static let SDIR: Int = 10
    static let ROD: Int = 12
    static let FMODE: Int = 14// 0 흔들림, 1 내려감, 2 올라옴
    static let LOAD: Int = 16// 물건 번호 + 1
    static let MISS: Int = 18// 겹쳐서 놓친 표시
    static let GOT: Int = 20// 방금 낚은 점수와 보이는 틱
    static let GOTAT: Int = 22
    static let ITEM: Int = 24// 16개 × [x, y, 종류, 다시 나올 틱(-1 끌려가는 중), 헤엄치는 빠르기]
    static let ITEMS: Int = 16
    static let IS: Int = 5
    static let WORTH: [Int] = [0, 1, 3, 5, -2]// 1 클립, 2 금색 집게, 3 지우개 물고기, 4 압정
    static let HEAVY: [Int] = [820, 480, 230, 270, 330]// 끌어 올리는 빠르기
    static let GRAB: [Int] = [0, 800, 1000, 950, 750]
    static let SIN: [Int] = [-914, -891, -866, -839, -809, -777, -743, -707, -669, -629, -588, -545, -500, -454, -407, -358, -309, -259, -208, -156, -105, -52, 0, 52, 105, 156, 208, 259, 309, 358, 407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914]
    static let COS: [Int] = [407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914, 934, 951, 966, 978, 988, 995, 999, 1000, 999, 995, 988, 978, 966, 951, 934, 914, 891, 866, 839, 809, 777, 743, 707, 669, 629, 588, 545, 500, 454, 407]

    /** 각도표 사이를 이어 읽습니다. at은 0~440(-66도~66도)입니다. */
    @discardableResult func lean(_ table: [Int], _ at: Int) -> Int {
      let k = min(43, div(at, 10))
      return table[k] + div((table[k + 1] - table[k]) * (at - k * 10), 10)
    }
    func fishStart() {
      for i in stride(from: 0, to: 8, by: 1) {
        let kind = i < 3 ? 1 : i < 5 ? 2 : i == 5 ? 3 : 4
        let x = 1800 + rnd(130) * 100
        let y = kind == 1 ? 8200 + rnd(40) * 100 : 10500 + rnd(56) * 100
        let v = kind == 1 ? 0 : kind == 3 ? 170 : 35 + rnd(30)
        fishPut(i * 2, x, y, kind, v)
        fishPut(i * 2 + 1, Self.W * 100 - x, y, kind, -v)
      }
      s[Self.SWING + 1] = 440
      s[Self.SDIR] = 1
      s[Self.SDIR + 1] = -1
    }
    func fishPut(_ i: Int, _ x: Int, _ y: Int, _ kind: Int, _ v: Int) {
      let o = Self.ITEM + i * Self.IS
      s[o] = x
      s[o + 1] = y
      s[o + 2] = kind
      s[o + 3] = 0
      s[o + 4] = v
    }
    /** 물건의 높이: 헤엄치는 것은 위아래로 일렁입니다. */
    @discardableResult func fishY(_ i: Int, _ at: Int) -> Int {
      let o = Self.ITEM + i * Self.IS
      if (s[o + 2] == 1) { return s[o + 1]; }
      let w = (at * (s[o + 2] == 3 ? 3 : 1) + div(i, 2) * 23) % 88
      return s[o + 1] + Self.SIN[w < 44 ? w : 88 - w]
    }
    @discardableResult func hookX(_ p: Int, _ swing: Int, _ rod: Int) -> Int { return (p == 0 ? 10500 : 21500) + div(lean(Self.SIN, swing) * rod, 1000); }
    @discardableResult func hookY(_ swing: Int, _ rod: Int) -> Int { return 4000 + div(lean(Self.COS, swing) * rod, 1000); }
    func fishStep() {
      var grab = zeros(2)
      for i in stride(from: 0, to: Self.ITEMS, by: 1) {
        let o = Self.ITEM + i * Self.IS
        if (s[o + 3] > 0) { s[o + 3] -= 1; }
        if (s[o + 3] == 0 && s[o + 4] != 0) {
          s[o] += s[o + 4]
          // 지우개 물고기는 갈수록 빨라지고, 가끔 갑자기 되돌아갑니다.
          let fast = s[o + 2] == 3 ? 170 + div(tick, 20) : abs(s[o + 4])
          var way = s[o + 4] > 0 ? 1 : -1
          if (s[o + 2] == 3 && tick % 45 == div(i, 2) * 7 && rnd(3) == 0) { way = -way; }
          if (s[o] < 1200) { way = 1; }
          if (s[o] > 30800) { way = -1; }
          s[o + 4] = way * fast
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.MISS + p] = max(0, s[Self.MISS + p] - 1)
        s[Self.GOTAT + p] = max(0, s[Self.GOTAT + p] - 1)
        if (s[Self.FMODE + p] == 0) {
          s[Self.ROD + p] = 1200
          s[Self.SWING + p] += s[Self.SDIR + p] * (8 + div(tick, 140))
          if (s[Self.SWING + p] <= 0) { s[Self.SWING + p] = 0; s[Self.SDIR + p] = 1; }
          if (s[Self.SWING + p] >= 440) { s[Self.SWING + p] = 440; s[Self.SDIR + p] = -1; }
          if (pressed(p, Self.SPACE)) { s[Self.FMODE + p] = 1; }
        } else if (s[Self.FMODE + p] == 1) {
          s[Self.ROD + p] += 560
          let x = hookX(p, s[Self.SWING + p], s[Self.ROD + p])
          let y = hookY(s[Self.SWING + p], s[Self.ROD + p])
          for i in stride(from: 0, to: Self.ITEMS, by: 1) {
            let o = Self.ITEM + i * Self.IS
            if (s[o + 3] == 0 && grab[p] == 0 && near(x - s[o], y - fishY(i, tick), Self.GRAB[s[o + 2]])) { grab[p] = i + 1; }
          }
          if (x < 600 || x > 31400 || y > 17600) { s[Self.FMODE + p] = 2; }
        } else {
          let load = s[Self.LOAD + p]
          let kind = load > 0 ? s[Self.ITEM + (load - 1) * Self.IS + 2] : 0
          s[Self.ROD + p] -= Self.HEAVY[kind]
          if (s[Self.ROD + p] <= 1200) {
            s[Self.ROD + p] = 1200
            s[Self.FMODE + p] = 0
            if (load > 0) {
              s[p] = max(0, s[p] + Self.WORTH[kind])
              s[Self.GOT + p] = Self.WORTH[kind]
              s[Self.GOTAT + p] = 30
              let v = (rnd(2) == 0 ? 1 : -1) * (kind == 1 ? 0 : kind == 3 ? 170 : 35 + rnd(30))
              fishPut(load - 1, kind == 3 ? (v > 0 ? 1200 : 30800) : 1800 + rnd(284) * 100, kind == 1 ? 8200 + rnd(80) * 100 : 10500 + rnd(56) * 100, kind, v)
              s[Self.ITEM + (load - 1) * Self.IS + 3] = kind == 3 ? 100 : 50
              s[Self.LOAD + p] = 0
            }
          }
        }
      }
      if (grab[0] != 0 && grab[0] == grab[1]) {
        // 같은 물건을 동시에 잡으면 둘 다 놓치고 물건은 제자리에 남습니다.
        for p in stride(from: 0, to: 2, by: 1) { s[Self.FMODE + p] = 2; s[Self.MISS + p] = 20; }
      } else {
        for p in stride(from: 0, to: 2, by: 1) {
          if (grab[p] != 0) { s[Self.FMODE + p] = 2; s[Self.LOAD + p] = grab[p]; s[Self.ITEM + (grab[p] - 1) * Self.IS + 3] = -1; }
        }
      }
    }

    // ---- 8 땅따먹기 -----------------------------------------------------------------------------------------------
    static let TRAIL: Int = 16// 그리는 중인 선의 길이
    static let LBEAT: Int = 18
    static let LCUT: Int = 20// 방금 선이 끊긴 표시
    static let LGO: Int = 22// 마지막에 실제로 움직인 방향 + 1
    static let LGAIN: Int = 24// 방금 넓힌 칸 수와 보이는 틱
    static let LGAINAT: Int = 26
    static let LAND: Int = 32
    static let PATH: Int = 832
    static let LW: Int = 40
    static let LH: Int = 20
    static let LPACE: Int = 4

    func landStart() {
      s[Self.HX] = 3
      s[Self.HX + 1] = Self.LW - 4
      s[Self.HY] = 10
      s[Self.HY + 1] = 10
      s[Self.DIR] = 4
      s[Self.DIR + 1] = 4
      landPatch(0)
      landPatch(1)
      landCount()
    }
    func landPatch(_ p: Int) {
      for j in stride(from: -1, to: 2, by: 1) {
        for i in stride(from: -1, to: 2, by: 1) {
          let x = s[Self.HX + p] + i
          let y = s[Self.HY + p] + j
          if (x >= 0 && x < Self.LW && y >= 0 && y < Self.LH) { s[Self.LAND + y * Self.LW + x] = p + 1; }
        }
      }
    }
    func landCount() {
      s[0] = 0
      s[1] = 0
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        if (s[Self.LAND + i] > 0) { s[s[Self.LAND + i] - 1] += 1; }
      }
    }
    func landErase(_ p: Int) {
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        if (s[Self.PATH + i] == p + 1) { s[Self.PATH + i] = 0; }
      }
      s[Self.TRAIL + p] = 0
    }
    /** 바깥에서 닿는 칸에 1을 표시합니다. 0으로 남는 칸이 내 땅과 선으로 둘러싸인 곳입니다. */
    @discardableResult func landOutside(_ p: Int) -> [Int] {
      var seen = zeros(Self.LW * Self.LH)
      var queue = zeros(Self.LW * Self.LH)
      var n = 0
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        let x = i % Self.LW
        let y = div(i, Self.LW)
        if ((x == 0 || y == 0 || x == Self.LW - 1 || y == Self.LH - 1) && s[Self.LAND + i] != p + 1 && s[Self.PATH + i] != p + 1) { seen[i] = 1; queue[n] = i; n += 1; }
      }
      var from = 0
      while (from < n) {
        let c = queue[from]
        from += 1
        for d in stride(from: 0, to: 4, by: 1) {
          let x = c % Self.LW + Self.DX4[d]
          let y = div(c, Self.LW) + Self.DY4[d]
          let k = y * Self.LW + x
          if (x >= 0 && x < Self.LW && y >= 0 && y < Self.LH) {
            if (seen[k] == 0 && s[Self.LAND + k] != p + 1 && s[Self.PATH + k] != p + 1) { seen[k] = 1; queue[n] = k; n += 1; }
          }
        }
      }
      return seen
    }
    func landStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.LCUT + p] = max(0, s[Self.LCUT + p] - 1)
        s[Self.LGAINAT + p] = max(0, s[Self.LGAINAT + p] - 1)
        steer(p)
      }
      s[Self.LBEAT] += 1
      if (s[Self.LBEAT] < Self.LPACE) { return; }
      s[Self.LBEAT] = 0
      var cell = zeros(2)
      var moved = zeros(2)
      var closing = zeros(2)
      for p in stride(from: 0, to: 2, by: 1) {
        // 선을 그리는 중에 바로 뒤로 돌면 내 선을 밟으므로 받지 않습니다.
        steerTurn(p, s[Self.TRAIL + p] == 0)
        let d = s[Self.DIR + p]
        s[Self.LGO + p] = 0
        if (d < 4) {
          let x = clamp(s[Self.HX + p] + Self.DX4[d], 0, Self.LW - 1)
          let y = clamp(s[Self.HY + p] + Self.DY4[d], 0, Self.LH - 1)
          moved[p] = x != s[Self.HX + p] || y != s[Self.HY + p] ? 1 : 0
          s[Self.LGO + p] = moved[p] * (d + 1)
          s[Self.HX + p] = x
          s[Self.HY + p] = y
        }
        cell[p] = s[Self.HY + p] * Self.LW + s[Self.HX + p]
        if (moved[p] == 1 && s[Self.TRAIL + p] > 0 && s[Self.LAND + cell[p]] == p + 1) { closing[p] = 1; }
      }
      // 닫기가 끊기보다 먼저입니다. 두 사람이 동시에 닫으면 겹치는 칸은 원래 주인에게 둡니다.
      let outA = closing[0] == 1 ? landOutside(0) : zeros(1)
      let outB = closing[1] == 1 ? landOutside(1) : zeros(1)
      var cut = 0
      for p in stride(from: 0, to: 2, by: 1) {
        if (moved[p] == 1 && s[Self.PATH + cell[p]] != 0) {
          let owner = s[Self.PATH + cell[p]] - 1
          if (closing[owner] == 0) { cut = cut | (owner + 1); }
        }
      }
      let closed = closing[0] == 1 || closing[1] == 1
      if (closed) {
        for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
          let a = closing[0] == 1 ? outA[i] == 0 : false
          let b = closing[1] == 1 ? outB[i] == 0 : false
          if (a != b) { s[Self.LAND + i] = a ? 1 : 2; }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (closing[p] == 1) { landErase(p); }
        if ((cut & (p + 1)) != 0) { landErase(p); s[Self.LCUT + p] = 20; }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (moved[p] == 1 && closing[p] == 0 && s[Self.LAND + cell[p]] != p + 1 && cell[0] != cell[1]) { s[Self.PATH + cell[p]] = p + 1; s[Self.TRAIL + p] += 1; }
      }
      if (closed) {
        var before = zeros(2)
        before[0] = s[0]
        before[1] = s[1]
        landCount()
        for p in stride(from: 0, to: 2, by: 1) {
          if (s[p] == 0) { landPatch(p); }
        }
        landCount()
        for p in stride(from: 0, to: 2, by: 1) {
          if (closing[p] == 1) { s[Self.LGAIN + p] = max(0, s[p] - before[p]); s[Self.LGAINAT + p] = 30; }
        }
      }
    }

    // ---- 9 책장 정리 ----------------------------------------------------------------------------------------------
    static let BKKIND: Int = 8// 떨어지는 묶음의 종류
    static let BKTURN: Int = 10
    static let BKX: Int = 12
    static let BKY: Int = 14
    static let BKFALL: Int = 16
    static let BKLAND: Int = 18// 바닥에 닿아 있던 틱
    static let BKWAY: Int = 20// 옆으로 가는 방향
    static let BKSLIDE: Int = 22// 그 방향으로 누르고 있는 틱
    static let BKNEXT: Int = 24
    static let BKCOMBO: Int = 26
    static let BKFLASH: Int = 28// 다 찬 줄이 빛나는 남은 틱
    static let BKGIVE: Int = 30// 이번 틱에 보낼 줄
    static let BKMOVES: Int = 32// 바닥에서 버틴 횟수
    static let BKFULL: Int = 34// 책장이 넘침
    static let BKGOT: Int = 36// 받은 묶음 수
    static let BKROSE: Int = 38// 마지막으로 밀려 올라간 틱 + 1
    static let BKSENT: Int = 40// 마지막으로 보낸 줄 수와 틱
    static let BKQUEUE: Int = 48// 사람마다 8칸: 곧 올라올 줄
    static let BKDUE: Int = 64
    static let BKBAG: Int = 80
    static let BKBAGS: Int = 280
    static let BKHOLE: Int = 360
    static let BKGRID: Int = 424// 사람 2 × 20줄 × 10칸, 위의 두 줄은 화면 밖
    static let SHELFW: Int = 10
    static let SHELFH: Int = 20
    static let BOOKS: [Int] = [0, 1, 1, 1, 2, 1, 3, 1, 0, 0, 1, 0, 0, 1, 1, 1, 1, 0, 0, 1, 1, 1, 2, 1, 1, 0, 2, 0, 0, 1, 1, 1, 0, 0, 1, 0, 1, 1, 2, 1, 0, 0, 0, 1, 1, 1, 2, 1, 2, 0, 0, 1, 1, 1, 2, 1]// 일곱 묶음 × 네 칸의 (x, y)
    static let BOOKSIZE: [Int] = [4, 2, 3, 3, 3, 3, 3]
    static let BKPACE: [Int] = [25, 19, 14, 10, 7, 4]// 20초마다 빨라짐
    static let GIFT: [Int] = [0, 1, 2, 4, 6]// 한 번에 꽂은 줄 → 상대에게 가는 줄
    static let NUDGEX: [Int] = [0, -1, 1, 0, -2, 2]
    static let NUDGEY: [Int] = [0, 0, 0, -1, 0, 0]

    func booksStart() {
      for i in stride(from: 0, to: Self.BKBAGS, by: 1) { s[Self.BKBAG + i] = i % 7; }
      for i in stride(from: 0, to: Self.BKBAGS, by: 1) {
        let j = i + rnd(7 - i % 7)
        let other = s[Self.BKBAG + j]
        s[Self.BKBAG + j] = s[Self.BKBAG + i]
        s[Self.BKBAG + i] = other
      }
      for i in stride(from: 0, to: 64, by: 1) { s[Self.BKHOLE + i] = rnd(Self.SHELFW); }
      for p in stride(from: 0, to: 2, by: 1) { booksNext(p); }
    }
    /** 돌린 묶음의 i번째 칸: x + y × 4. */
    @discardableResult func bookCell(_ kind: Int, _ turn: Int, _ i: Int) -> Int {
      var x = Self.BOOKS[kind * 8 + i * 2]
      var y = Self.BOOKS[kind * 8 + i * 2 + 1]
      for t in stride(from: 0, to: turn, by: 1) {
        let old = x
        x = Self.BOOKSIZE[kind] - 1 - y
        y = old
      }
      return x + y * 4
    }
    @discardableResult func booksFit(_ p: Int, _ turn: Int, _ x: Int, _ y: Int) -> Bool {
      for i in stride(from: 0, to: 4, by: 1) {
        let c = bookCell(s[Self.BKKIND + p], turn, i)
        let cx = x + c % 4
        let cy = y + div(c, 4)
        if (cx < 0 || cx >= Self.SHELFW || cy >= Self.SHELFH) { return false; }
        if (cy >= 0 && s[Self.BKGRID + (p * Self.SHELFH + cy) * Self.SHELFW + cx] != 0) { return false; }
      }
      return true
    }
    /** 지금 놓으면 내려앉을 줄. */
    @discardableResult func booksFloor(_ p: Int) -> Int {
      var y = s[Self.BKY + p]
      while (booksFit(p, s[Self.BKTURN + p], s[Self.BKX + p], y + 1)) { y += 1; }
      return y
    }
    @discardableResult func booksRowFull(_ p: Int, _ y: Int) -> Bool {
      for x in stride(from: 0, to: Self.SHELFW, by: 1) {
        if (s[Self.BKGRID + (p * Self.SHELFH + y) * Self.SHELFW + x] == 0) { return false; }
      }
      return true
    }
    func booksNext(_ p: Int) {
      let kind = s[Self.BKBAG + s[Self.BKNEXT + p] % Self.BKBAGS]
      s[Self.BKNEXT + p] += 1
      s[Self.BKKIND + p] = kind
      s[Self.BKTURN + p] = 0
      s[Self.BKX + p] = div(Self.SHELFW - Self.BOOKSIZE[kind], 2)
      s[Self.BKY + p] = 0
      s[Self.BKFALL + p] = 0
      s[Self.BKLAND + p] = 0
      s[Self.BKMOVES + p] = 0
      if (!booksFit(p, 0, s[Self.BKX + p], 0)) { s[Self.BKFULL + p] = 1; } else if (booksFit(p, 0, s[Self.BKX + p], 1)) { s[Self.BKY + p] = 1; }
    }
    func booksStep() {
      for p in stride(from: 0, to: 2, by: 1) { booksHand(p); }
      // 같은 틱에 보낸 것은 두 사람을 다 움직인 뒤에 주고받아 순서가 승부에 끼지 않습니다.
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.BKGIVE + p] > 0) {
          var slot = (1 - p) * 8
          while (slot % 8 < 7 && s[Self.BKQUEUE + slot] > 0) { slot += 1; }
          s[Self.BKQUEUE + slot] += s[Self.BKGIVE + p]
          s[Self.BKDUE + slot] = tick + 30
          s[Self.BKSENT + p] = s[Self.BKGIVE + p]
          s[Self.BKSENT + 2 + p] = tick
          s[Self.BKGIVE + p] = 0
        }
      }
      if (s[Self.BKFULL] + s[Self.BKFULL + 1] > 0) { finish(s[Self.BKFULL], s[Self.BKFULL + 1], true); }
    }
    func booksHand(_ p: Int) {
      if (pressed(p, Self.RIGHT)) { s[Self.BKWAY + p] = 1; s[Self.BKSLIDE + p] = 0; }
      if (pressed(p, Self.LEFT)) { s[Self.BKWAY + p] = -1; s[Self.BKSLIDE + p] = 0; }
      if (!held(p, s[Self.BKWAY + p] == 1 ? Self.RIGHT : Self.LEFT)) {
        s[Self.BKWAY + p] = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
        s[Self.BKSLIDE + p] = 0
      }
      let slid = s[Self.BKSLIDE + p]
      s[Self.BKSLIDE + p] += on(s[Self.BKWAY + p] != 0)
      if (s[Self.BKFLASH + p] > 0) {
        s[Self.BKFLASH + p] -= 1
        if (s[Self.BKFLASH + p] == 0) { booksClose(p); booksNext(p); }
        return
      }
      if (s[Self.BKWAY + p] != 0 && (slid == 0 || slid >= 5) && booksFit(p, s[Self.BKTURN + p], s[Self.BKX + p] + s[Self.BKWAY + p], s[Self.BKY + p])) {
        s[Self.BKX + p] += s[Self.BKWAY + p]
        booksTouch(p)
      }
      if (pressed(p, Self.UP)) { booksTurn(p); }
      if (pressed(p, Self.SPACE)) { s[Self.BKY + p] = booksFloor(p); booksPut(p); return; }
      if (booksFit(p, s[Self.BKTURN + p], s[Self.BKX + p], s[Self.BKY + p] + 1)) {
        s[Self.BKFALL + p] += 1
        if (held(p, Self.DOWN) || s[Self.BKFALL + p] >= Self.BKPACE[min(5, div(tick, 600))]) { s[Self.BKY + p] += 1; s[Self.BKFALL + p] = 0; s[Self.BKLAND + p] = 0; }
      } else {
        s[Self.BKLAND + p] += 1
        if (s[Self.BKLAND + p] >= 15) { booksPut(p); }
      }
    }
    /** 바닥에 닿은 뒤에도 움직이면 조금 더 기다려 줍니다(열두 번까지). */
    func booksTouch(_ p: Int) {
      if (s[Self.BKLAND + p] > 0 && s[Self.BKMOVES + p] < 12) { s[Self.BKLAND + p] = 0; s[Self.BKMOVES + p] += 1; }
    }
    func booksTurn(_ p: Int) {
      let turn = (s[Self.BKTURN + p] + 1) % 4
      for i in stride(from: 0, to: 6, by: 1) {
        let x = s[Self.BKX + p] + Self.NUDGEX[i]
        let y = s[Self.BKY + p] + Self.NUDGEY[i]
        if (booksFit(p, turn, x, y)) {
          s[Self.BKTURN + p] = turn
          s[Self.BKX + p] = x
          s[Self.BKY + p] = y
          booksTouch(p)
          return
        }
      }
    }
    func booksPut(_ p: Int) {
      for i in stride(from: 0, to: 4, by: 1) {
        let c = bookCell(s[Self.BKKIND + p], s[Self.BKTURN + p], i)
        let y = s[Self.BKY + p] + div(c, 4)
        if (y >= 0) { s[Self.BKGRID + (p * Self.SHELFH + y) * Self.SHELFW + s[Self.BKX + p] + c % 4] = s[Self.BKKIND + p] + 1; }
      }
      var rows = 0
      for y in stride(from: 0, to: Self.SHELFH, by: 1) { rows += on(booksRowFull(p, y)); }
      if (rows == 0) {
        s[Self.BKCOMBO + p] = 0
        booksRise(p)
        booksNext(p)
        return
      }
      s[p] += rows
      s[Self.BKCOMBO + p] += 1
      s[Self.BKFLASH + p] = 8
      // 내게 올라오던 줄부터 막고, 남은 만큼 보냅니다.
      var give = Self.GIFT[rows] + on(s[Self.BKCOMBO + p] > 1)
      for i in stride(from: 0, to: 8, by: 1) {
        let cut = min(give, s[Self.BKQUEUE + p * 8 + i])
        s[Self.BKQUEUE + p * 8 + i] -= cut
        give -= cut
      }
      s[Self.BKGIVE + p] = give
    }
    func booksClose(_ p: Int) {
      let from = Self.BKGRID + p * Self.SHELFH * Self.SHELFW
      for y in stride(from: 0, to: Self.SHELFH, by: 1) {
        if (booksRowFull(p, y)) {
          var i = from + (y + 1) * Self.SHELFW - 1
          while (i >= from) { s[i] = i - Self.SHELFW >= from ? s[i - Self.SHELFW] : 0; i -= 1; }
        }
      }
    }
    /** 기다리던 줄이 아래에서 올라옵니다. 한 묶음은 같은 자리가 비어 있습니다. 한 번에 네 줄까지. */
    func booksRise(_ p: Int) {
      let from = Self.BKGRID + p * Self.SHELFH * Self.SHELFW
      let cells = Self.SHELFH * Self.SHELFW
      var left = 4
      for q in stride(from: p * 8, to: p * 8 + 8, by: 1) {
        while (left > 0 && s[Self.BKQUEUE + q] > 0 && s[Self.BKDUE + q] <= tick) {
          for i in stride(from: 0, to: cells, by: 1) { s[from + i] = i < cells - Self.SHELFW ? s[from + i + Self.SHELFW] : i % Self.SHELFW == s[Self.BKHOLE + s[Self.BKGOT + p] % 64] ? 0 : 8; }
          s[Self.BKQUEUE + q] -= 1
          s[Self.BKROSE + p] = tick + 1
          s[Self.BKGOT + p] += on(s[Self.BKQUEUE + q] == 0)
          left -= 1
        }
      }
    }

    // ---- 10 몰래 만화책 -------------------------------------------------------------------------------------------
    static let TMODE: Int = 8// 0 칠판에 쓰는 중, 1 분필을 멈춤, 2 돌아봄
    static let TLEFT: Int = 9
    static let TFAKE: Int = 10
    static let CAUGHT: Int = 12
    static let RUN: Int = 14// 이어서 읽은 틱
    static let PAGES: Int = 60// 한 쪽
    static let LOST: Int = 240

    func comicStart() { s[Self.TLEFT] = 75; }
    /** 이어 읽을수록 빨리 넘깁니다: 1~4배. */
    @discardableResult func comicSpeed(_ p: Int) -> Int { return 1 + min(3, div(s[Self.RUN + p], 36)); }
    func comicTeacher() {
      s[Self.TLEFT] -= 1
      if (s[Self.TLEFT] > 0) { return; }
      if (s[Self.TMODE] == 0) {
        // 진짜와 속임수의 시작은 똑같습니다. 멈추는 시간은 0.9초쯤에서 갈수록 짧아져 끝에는 0.2~0.5초입니다.
        s[Self.TMODE] = 1
        s[Self.TFAKE] = on(tick > 200 && rnd(100) < 32)
        s[Self.TLEFT] = max(6, 27 - div(tick, 75)) + rnd(10)
      } else if (s[Self.TMODE] == 1 && s[Self.TFAKE] == 0) {
        s[Self.TMODE] = 2
        s[Self.TLEFT] = 24 + rnd(34)
      } else {
        s[Self.TMODE] = 0
        // 가끔 돌아서자마자 다시 봅니다.
        s[Self.TLEFT] = tick > 300 && rnd(100) < 30 ? 12 + rnd(10) : 45 + rnd(75)
      }
    }
    func comicStep() {
      comicTeacher()
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.CAUGHT + p] = max(0, s[Self.CAUGHT + p] - 1)
        if (held(p, Self.SPACE) && s[Self.CAUGHT + p] == 0) {
          if (s[Self.TMODE] == 2) {
            s[p] = max(0, s[p] - Self.LOST)
            s[Self.CAUGHT + p] = 50
            s[Self.RUN + p] = 0
          } else {
            s[p] += comicSpeed(p)
            s[Self.RUN + p] += 1
          }
        } else {
          s[Self.RUN + p] = 0
        }
      }
    }

    // ---- 11 청소 당번 ---------------------------------------------------------------------------------------------
    // 펫 두 마리를 세 곳에 몰래 보냅니다(한곳에 둘 다 보내도 됩니다). 더 많이 보낸 쪽이 그곳의 먼지를 다 치우고, 비긴 곳의 먼지는 다음 차례에 쌓입니다.
    static let DUST: Int = 8// 세 곳의 먼지
    static let PUT: Int = 12// 사람 × 곳에 보낸 펫 수
    static let TOOK: Int = 18// 그곳을 차지한 사람 1/2, 3 비김, 0 아직
    static let WENT: Int = 21// 사람 × 펫이 간 곳
    static let CREW: Int = 2
    static let SEND: Int = 240
    static let SWEEP: Int = 28// 한 곳씩 차례로 결과가 나오는 틱
    static let SHIFT: Int = 375
    static let SHIFTS: Int = 6

    func cleanDust(_ turn: Int) {
      // 가장 큰 곳도 나머지 둘을 합친 것보다 작습니다. 그래야 한곳에 둘 다 보내는 배치가 늘 이기지 않습니다.
      // 비긴 곳의 먼지는 세 곳에 고루 날려 다음 차례에 얹힙니다.
      var left = 0
      for i in stride(from: 0, to: 3, by: 1) { left += s[Self.TOOK + i] == 3 ? s[Self.DUST + i] : 0; }
      let least = 3 + rnd(3) + div(turn, 2) + div(left + 2, 3)
      let first = rnd(3)
      let way = rnd(2) + 1
      for i in stride(from: 0, to: 3, by: 1) { s[Self.DUST + (first + i * way) % 3] = least + div(i * 3, 2); }
    }
    func cleanStart() { cleanDust(0); }
    func cleanStep() {
      let turn = div(tick, Self.SHIFT)
      let at = tick % Self.SHIFT
      if (at == 0 && turn > 0) {
        cleanDust(turn)
        for i in stride(from: 0, to: 3, by: 1) { s[Self.TOOK + i] = 0; }
      }
      if (at == Self.SEND) {
        for i in stride(from: 0, to: 6, by: 1) { s[Self.PUT + i] = 0; }
        for p in stride(from: 0, to: 2, by: 1) {
          let v = max(0, sealValue[turn * 2 + p] - 1)
          s[Self.WENT + p * 2] = v % 3
          s[Self.WENT + p * 2 + 1] = div(v, 3) % 3
          for k in stride(from: 0, to: Self.CREW, by: 1) { s[Self.PUT + p * 3 + s[Self.WENT + p * 2 + k]] += 1; }
        }
      }
      // 결과는 위에서부터 한 곳씩 나옵니다.
      for i in stride(from: 0, to: 3, by: 1) {
        if (at == Self.SEND + Self.SWEEP * (i + 1)) {
          let more = s[Self.PUT + i] - s[Self.PUT + 3 + i]
          s[Self.TOOK + i] = more > 0 ? 1 : more < 0 ? 2 : 3
          if (more != 0) { s[more > 0 ? 0 : 1] += s[Self.DUST + i]; }
        }
      }
    }

    // ---- 12 기억력 대결 -------------------------------------------------------------------------------------------
    static let SPOT: Int = 8// 문구 8개가 놓인 칸 (0~11)
    static let ANSWER: Int = 16
    static let HANDED: Int = 18// 제출한 틱 + 1, 아직이면 0
    static let DUE: Int = 20// 답을 여는 틱
    static let THINGS: Int = 8
    static let SPOTS: Int = 12
    static let VIEW: Int = 240
    static let PLACE: Int = 1200
    static let SHOWN: Int = 110

    func memoryStart() {
      var used = zeros(Self.SPOTS)
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        var k = rnd(Self.SPOTS)
        while (used[k] != 0) { k = (k + 1) % Self.SPOTS; }
        used[k] = 1
        s[Self.SPOT + i] = k
      }
      s[Self.DUE] = Self.VIEW + Self.PLACE
    }
    /** 다 놓았다고 냈습니다. 둘 다 내면 기다리지 않고 답을 엽니다. */
    func memoryHand(_ p: Int) {
      if (tick < Self.VIEW || s[Self.HANDED + p] > 0 || tick >= s[Self.DUE]) { return; }
      s[Self.HANDED + p] = tick + 1
      if (s[Self.HANDED + 1 - p] > 0) { s[Self.DUE] = min(s[Self.DUE], tick + 15); }
    }
    /** 답은 문구마다 칸 + 1(안 놓았으면 0)을 13진수로 묶은 수입니다. */
    @discardableResult func memoryRight(_ answer: Int) -> Int {
      var right = 0
      var rest = answer
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        if (rest % 13 == s[Self.SPOT + i] + 1) { right += 1; }
        rest = div(rest, 13)
      }
      return right
    }
    /** 맞힌 수가 같으면 먼저 낸 쪽이 이깁니다. */
    @discardableResult func memoryRank(_ p: Int) -> Int { return s[p] * 4096 + (s[Self.HANDED + p] > 0 ? 4000 - s[Self.HANDED + p] : 0); }
    func memoryStep() {
      if (tick == s[Self.DUE]) {
        for p in stride(from: 0, to: 2, by: 1) {
          s[Self.ANSWER + p] = sealValue[p] - 1
          s[p] = memoryRight(s[Self.ANSWER + p])
        }
      }
      if (tick == s[Self.DUE] + Self.SHOWN) { finish(memoryRank(0), memoryRank(1), false); }
    }

    // ---- 13 종이비행기 착륙 ---------------------------------------------------------------------------------------
    static let WIND: Int = 8
    static let AIM: Int = 13// 차례마다 표적의 기준 위치
    static let AX: Int = 18
    static let AY: Int = 20
    static let ADX: Int = 22
    static let ADY: Int = 24
    static let FLY: Int = 26// 0 대기, 1 나는 중, 2 내림
    static let OFF: Int = 28
    static let SENT: Int = 30// 이번 차례의 각도와 힘 (공개 뒤)
    static let SILL: Int = 15600
    static let TOSS: Int = 11700// 던지는 높이
    static let THROW: Int = 270
    static let JUDGE: Int = 382
    static let FLIGHTS: Int = 408
    static let THROWS: Int = 5
    static let BULL: Int = 500// 이 안이면 명중
    static let SWAY: [Int] = [0, 12, 22, 30, 36]

    func planeStart() {
      for i in stride(from: 0, to: Self.THROWS, by: 1) {
        let w = 1 + rnd(2 + i)
        s[Self.WIND + i] = rnd(2) == 0 ? w : -min(w, 4)
        s[Self.AIM + i] = 165 + rnd(s[Self.WIND + i] < -2 ? 45 : 85)
      }
    }
    /** 표적은 첫 차례에는 가만히 있고, 갈수록 크게 오갑니다. */
    @discardableResult func planeTarget(_ at: Int) -> Int {
      let turn = min(Self.THROWS - 1, div(at, Self.FLIGHTS))
      let phase = at % Self.FLIGHTS % 120
      let swing = phase < 60 ? phase - 30 : 90 - phase
      return s[Self.AIM + turn] * 100 + div(swing * Self.SWAY[turn] * 100, 30)
    }
    @discardableResult func planeRight(_ aim: Int) -> Int { return div(div(aim, 128) * 7 * lean(Self.COS, 220 + div(aim % 128 * 10, 3)), 1000); }
    @discardableResult func planeUp(_ aim: Int) -> Int { return div(div(aim, 128) * -7 * lean(Self.SIN, 220 + div(aim % 128 * 10, 3)), 1000); }
    func planeStep() {
      let turn = div(tick, Self.FLIGHTS)
      let at = tick % Self.FLIGHTS
      if (at == 0) {
        for p in stride(from: 0, to: 2, by: 1) { s[Self.FLY + p] = 0; s[Self.OFF + p] = 0; s[Self.AX + p] = 2600; s[Self.AY + p] = Self.TOSS; s[Self.SENT + p] = 0; }
      }
      if (at == Self.THROW) {
        for p in stride(from: 0, to: 2, by: 1) {
          let v = sealValue[turn * 2 + p] - 1
          s[Self.FLY + p] = 1
          s[Self.SENT + p] = v
          s[Self.ADX + p] = planeRight(v)
          s[Self.ADY + p] = planeUp(v)
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.FLY + p] == 1) {
          s[Self.ADX + p] += s[Self.WIND + turn]
          s[Self.ADY + p] += 14
          s[Self.AX + p] += s[Self.ADX + p]
          s[Self.AY + p] += s[Self.ADY + p]
          if (s[Self.AY + p] >= Self.SILL) {
            s[Self.AY + p] = Self.SILL
            s[Self.FLY + p] = 2
            s[Self.OFF + p] = abs(s[Self.AX + p] - planeTarget(tick))
          }
        }
      }
      if (at == Self.JUDGE) {
        // 가까운 쪽이 1점, 한가운데에 꽂으면 누구든 1점 더.
        if (s[Self.OFF] < s[Self.OFF + 1]) { s[0] += 1; }
        if (s[Self.OFF + 1] < s[Self.OFF]) { s[1] += 1; }
        for p in stride(from: 0, to: 2, by: 1) { s[p] += on(s[Self.OFF + p] <= Self.BULL); }
      }
    }

    // ---- 14 포스터 수선 -------------------------------------------------------------------------------------------
    // 찢어진 선은 2칸 간격의 점들입니다: 큰 줄기 STEM개, 갈라진 가지 TWIG개. 테이프 롤을 방향키로 끌고 다니며 붙입니다.
    static let TX: Int = 8// 1/100칸
    static let TY: Int = 10
    static let TVX: Int = 12
    static let TVY: Int = 14
    static let TAPE: Int = 16
    static let STRIPS: Int = 18// 붙인 자국의 수
    static let MENDED: Int = 20
    static let HIDDEN: Int = 22
    static let STUCK: Int = 24// 마지막 자국 뒤로 움직인 거리
    static let TEAR: Int = 32// 점마다 x, y
    static let COVER: Int = 392// 점마다 덮은 사람 비트
    static let WORD: Int = 572// 글자 8개의 x, y, 가린 사람 비트
    static let STRIP: Int = 600// 사람마다 자국 320개 (x + y × 256)
    static let STEM: Int = 120
    static let TWIG: Int = 34
    static let WORDS: Int = 8
    static let TAPES: Int = 37000
    static let MARKS: Int = 320

    func posterStart() {
      var x = 900
      var y = 5000 + rnd(4000)
      var tilt = 220
      var bend = 0
      for i in stride(from: 0, to: Self.STEM + Self.TWIG, by: 1) {
        if (i == Self.STEM) {
          // 가지는 큰 줄기 가운데에서 넓은 쪽으로 갈라집니다.
          let from = 50 + rnd(24)
          x = s[Self.TEAR + from * 2] * 100
          y = s[Self.TEAR + from * 2 + 1] * 100
          tilt = 120 + rnd(200)
          bend = y < 7000 ? 1 : -1
        }
        let twig = i >= Self.STEM
        s[Self.TEAR + i * 2] = div(x, 100)
        s[Self.TEAR + i * 2 + 1] = div(y, 100)
        if (i % 9 == 0 && !twig) { bend = rnd(9) - 4; }
        if (!twig) {
          if (y < 2200) { bend = 4; }
          if (y > 11800) { bend = -4; }
          tilt = clamp(tilt + bend * 9 + rnd(21) - 10, 20, 420)
          // 곧게 뻗어도 종이 안에서 끝나는 간격입니다.
          x += div(lean(Self.COS, tilt) * 10, 64)
          y += div(lean(Self.SIN, tilt) * 10, 64)
        } else {
          tilt = clamp(tilt + rnd(61) - 30, 40, 400)
          x = clamp(x + div(lean(Self.SIN, tilt), 5), 600, 19400)
          y = clamp(y + bend * div(lean(Self.COS, tilt), 5), 600, 13400)
        }
      }
      for i in stride(from: 0, to: Self.WORDS, by: 1) {
        // 글자는 찢어진 선 바로 위아래에 번갈아 있습니다.
        let at = Self.TEAR + (9 + i * 15) * 2
        s[Self.WORD + i * 3] = s[at]
        s[Self.WORD + i * 3 + 1] = clamp(s[at + 1] + (i % 2 == 0 ? -1 : 1) * (11 + rnd(3)), 7, 133)
      }
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.TX + p] = s[Self.TEAR] * 100
        s[Self.TY + p] = s[Self.TEAR + 1] * 100
        s[Self.TAPE + p] = Self.TAPES
        s[Self.STUCK + p] = 999
      }
    }
    func posterStick(_ p: Int) {
      let n = s[Self.STRIPS + p]
      if (n >= Self.MARKS) { return; }
      let x = div(s[Self.TX + p], 100)
      let y = div(s[Self.TY + p], 100)
      s[Self.STRIP + p * Self.MARKS + n] = x + y * 256
      s[Self.STRIPS + p] = n + 1
      s[Self.STUCK + p] = 0
      for i in stride(from: 0, to: Self.STEM + Self.TWIG, by: 1) {
        if ((s[Self.COVER + i] & (p + 1)) == 0 && near(x - s[Self.TEAR + i * 2], y - s[Self.TEAR + i * 2 + 1], 3)) { s[Self.COVER + i] = s[Self.COVER + i] | (p + 1); s[Self.MENDED + p] += 1; }
      }
      for i in stride(from: 0, to: Self.WORDS, by: 1) {
        let w = Self.WORD + i * 3
        if ((s[w + 2] & (p + 1)) == 0 && abs(x - s[w]) < 7 && abs(y - s[w + 1]) < 7) { s[w + 2] = s[w + 2] | (p + 1); s[Self.HIDDEN + p] += 1; }
      }
    }
    func posterStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        let stick = held(p, Self.SPACE) && s[Self.TAPE + p] > 0
        // 붙일 때는 천천히, 들고 옮길 때는 빨리. 방향을 바꾸면 조금 미끄러집니다.
        var speed = stick ? 72 : 170
        let dx = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
        let dy = on(held(p, Self.DOWN)) - on(held(p, Self.UP))
        if (dx != 0 && dy != 0) { speed = div(speed * 7, 10); }
        s[Self.TVX + p] += div((dx * speed - s[Self.TVX + p]) * 3, 10)
        s[Self.TVY + p] += div((dy * speed - s[Self.TVY + p]) * 3, 10)
        if (dx == 0 && abs(s[Self.TVX + p]) < 4) { s[Self.TVX + p] = 0; }
        if (dy == 0 && abs(s[Self.TVY + p]) < 4) { s[Self.TVY + p] = 0; }
        s[Self.TX + p] = clamp(s[Self.TX + p] + s[Self.TVX + p], 300, 19700)
        s[Self.TY + p] = clamp(s[Self.TY + p] + s[Self.TVY + p], 300, 13700)
        if (stick) {
          let gone = isqrt(s[Self.TVX + p] * s[Self.TVX + p] + s[Self.TVY + p] * s[Self.TVY + p])
          s[Self.TAPE + p] = max(0, s[Self.TAPE + p] - gone)
          s[Self.STUCK + p] += gone
          if (s[Self.STUCK + p] >= 150) { posterStick(p); }
        } else {
          s[Self.STUCK + p] = 999
        }
        // 0.1점 단위: 고친 만큼에서 가린 글자마다 5점을 빼고, 거의 다 고쳤으면 아낀 테이프를 조금 더합니다.
        s[p] = max(0, div(s[Self.MENDED + p] * 1000, Self.STEM + Self.TWIG) - s[Self.HIDDEN + p] * 50 + (s[Self.MENDED + p] > 120 ? div(s[Self.TAPE + p], 600) : 0))
      }
      if (s[Self.TAPE] == 0 && s[Self.TAPE + 1] == 0) { finish(s[0], s[1], false); }
    }

    // ---- 15 펫 세기 -----------------------------------------------------------------------------------------------
    // 많은 펫이 돌아다니는 가운데 정해 준 목도리를 한 펫만 셉니다. 딱 맞히면 2점, 하나 차이면 1점입니다.
    static let CLASS: Int = 8// 차례마다 찾을 목도리
    static let RIGHTS: Int = 12// 차례마다 정답
    static let COUNTED: Int = 16
    static let USED: Int = 18// 답을 내는 데 걸린 틱의 합
    static let CROWD: Int = 20// 30마리 × [x, y, 가로 빠르기, 세로 빠르기, 목도리]
    static let FLOCK: Int = 30
    static let ROLL: Int = 510
    static let CALL: Int = 390// 13초 동안 세고 고칩니다
    static let ROLLS: Int = 4

    @discardableResult func rollCrowd(_ turn: Int) -> Int { return 18 + turn * 4; }
    func rollStart() {
      for r in stride(from: 0, to: Self.ROLLS, by: 1) {
        s[Self.CLASS + r] = r > 0 && rnd(3) > 0 ? (s[Self.CLASS + r - 1] + 1 + rnd(2)) % 3 : rnd(3)
        s[Self.RIGHTS + r] = 4 + r + rnd(4)
      }
      rollGather(0)
    }
    /** 이번 차례의 펫들을 흩어 놓습니다. 앞의 몇 마리가 찾을 목도리를 했습니다. */
    func rollGather(_ turn: Int) {
      for i in stride(from: 0, to: rollCrowd(turn), by: 1) {
        let o = Self.CROWD + i * 5
        s[o] = 2200 + rnd(277) * 100
        s[o + 1] = 9100 + rnd(82) * 100
        s[o + 2] = (rnd(2) == 0 ? 1 : -1) * (50 + turn * 22 + rnd(50))
        s[o + 3] = (rnd(2) == 0 ? 1 : -1) * (15 + turn * 6 + rnd(35))
        s[o + 4] = i < s[Self.RIGHTS + turn] ? s[Self.CLASS + turn] : (s[Self.CLASS + turn] + 1 + rnd(2)) % 3
      }
    }
    func rollStep() {
      let turn = div(tick, Self.ROLL)
      let at = tick % Self.ROLL
      if (turn >= Self.ROLLS) { return; }
      if (at == 0 && turn > 0) { rollGather(turn); }
      if (at < Self.CALL) {
        for i in stride(from: 0, to: rollCrowd(turn), by: 1) {
          let o = Self.CROWD + i * 5
          // 가끔 마음을 바꿔 되돌아갑니다.
          if ((tick + i * 7) % 60 == 0 && rnd(3) == 0) { s[o + 2] = -s[o + 2]; }
          s[o] += s[o + 2]
          s[o + 1] += s[o + 3]
          if (s[o] < 2000) { s[o + 2] = abs(s[o + 2]); }
          if (s[o] > 30000) { s[o + 2] = -abs(s[o + 2]); }
          if (s[o + 1] < 9000) { s[o + 3] = abs(s[o + 3]); }
          if (s[o + 1] > 17400) { s[o + 3] = -abs(s[o + 3]); }
        }
      }
      if (at == Self.CALL) {
        for p in stride(from: 0, to: 2, by: 1) {
          let v = max(0, sealValue[turn * 2 + p] - 1)
          s[Self.COUNTED + p] = v % 64
          s[Self.USED + p] += min(Self.CALL, div(v, 64))
          let off = abs(s[Self.COUNTED + p] - s[Self.RIGHTS + turn])
          s[p] += off == 0 ? 2 : off == 1 ? 1 : 0
        }
      }
    }
    /** 점수가 같으면 답을 빨리 낸 쪽이 이깁니다. */
    @discardableResult func rollRank(_ p: Int) -> Int { return s[p] * 4096 + 4000 - s[Self.USED + p]; }

    // ---- 16 지우개 따먹기 -----------------------------------------------------------------------------------------
    static let RUBS: Int = 3
    static let EX: Int = 8// 사람 2 × 지우개 3
    static let EY: Int = 14
    static let EDX: Int = 20
    static let EDY: Int = 26
    static let EOUT: Int = 32// 떨어진 뒤 지난 틱, 책상 위에 있으면 0
    static let EPICK: Int = 38// 고른 지우개
    static let EAIM: Int = 40// 방향(도). 오른쪽이 0이고 시계 방향으로 늡니다
    static let ETURN: Int = 42
    static let ECLOCK: Int = 43// 이번 차례에 남은 틱
    static let EMOVE: Int = 44// 튕긴 뒤 지난 틱, 겨누는 중이면 0
    static let ECHARGE: Int = 45// 힘을 모은 틱
    static let EHOLD: Int = 46// 좌우 키를 누르고 있는 틱
    static let EHIT: Int = 48// 마지막으로 부딪힌 자리(x, y)와 틱
    static let ELAY: Int = 51
    static let FLICK: Int = 300// 한 차례
    static let DESKL: Int = 4000
    static let DESKR: Int = 28000
    static let DESKT: Int = 3700
    static let DESKB: Int = 17100
    static let RUBBER: Int = 800// 반지름
    static let MUG: Int = 1000
    static let GRIP: Int = 28// 한 틱에 줄어드는 빠르기
    static let SNAP: Int = 6// 힘 1마다 더하는 빠르기
    static let MUGX: [Int] = [160, 0, 160, 160, 56, 264, 0, 0]// 책상 넷 × 컵 둘
    static let MUGY: [Int] = [104, 0, 58, 150, 104, 104, 0, 0]

    func rubberStart() {
      s[Self.ETURN] = rnd(2)
      s[Self.ECLOCK] = Self.FLICK
      s[Self.EPICK] = 1
      s[Self.EPICK + 1] = 1
      s[Self.EAIM + 1] = 180
      s[Self.ELAY] = rnd(4)
      // 두 사람의 지우개를 번갈아 둥글게 섞어 놓습니다. 편을 갈라 놓으면 먼저 튕긴 쪽이 되받아칠 자리를 내주어 불리합니다.
      for i in stride(from: 0, to: Self.RUBS, by: 1) {
        let x = (i == 1 ? 9000 : 19500) + rnd(13) * 100 - 600
        let y = 6600 + i * 3800 + rnd(13) * 100 - 600
        for p in stride(from: 0, to: 2, by: 1) {
          s[Self.EX + p * Self.RUBS + i] = p == 0 ? x : Self.W * 100 - x
          s[Self.EY + p * Self.RUBS + i] = y
        }
      }
    }
    /** 방향의 가로·세로(1000이 1). 좌우로 뒤집어도 값이 정확히 같습니다. */
    @discardableResult func sideways(_ deg: Int) -> Int {
      let q = div((deg + 45) % 360, 90)
      let r = (deg + 45) % 90 - 45
      let k = 22 + div(abs(r), 3)
      let rest = abs(r) % 3
      let c = Self.COS[k] + div((Self.COS[k + 1] - Self.COS[k]) * rest, 3)
      let n = (r < 0 ? -1 : 1) * (Self.SIN[k] + div((Self.SIN[k + 1] - Self.SIN[k]) * rest, 3))
      return q == 0 ? c : q == 1 ? -n : q == 2 ? -c : n
    }
    @discardableResult func downward(_ deg: Int) -> Int { return sideways((deg + 270) % 360); }
    /** 힘은 0에서 100까지 찼다가 다시 줄어듭니다. */
    @discardableResult func gauge(_ charge: Int) -> Int { let c = charge % 80; return div((c <= 40 ? c : 80 - c) * 5, 2); }
    func rubberStep() {
      for k in stride(from: 0, to: Self.RUBS * 2, by: 1) { s[Self.EOUT + k] += on(s[Self.EOUT + k] > 0); }
      for p in stride(from: 0, to: 2, by: 1) { rubberAim(p); }
      if (s[Self.EMOVE] > 0) { rubberSlide(); return; }
      let now = s[Self.ETURN]
      s[Self.ECLOCK] -= 1
      if (s[Self.ECHARGE] > 0) {
        if (held(now, Self.SPACE) && s[Self.ECLOCK] > 0) { s[Self.ECHARGE] += 1; } else {
          let k = now * Self.RUBS + s[Self.EPICK + now]
          let v = 250 + gauge(s[Self.ECHARGE]) * Self.SNAP
          s[Self.EDX + k] = div(v * sideways(s[Self.EAIM + now]), 1000)
          s[Self.EDY + k] = div(v * downward(s[Self.EAIM + now]), 1000)
          s[Self.ECHARGE] = 0
          s[Self.EMOVE] = 1
        }
      } else if (pressed(now, Self.SPACE)) { s[Self.ECHARGE] = 1; } else if (s[Self.ECLOCK] <= 0) { rubberNext(); }
    }
    /** 고르고 겨누기는 상대 차례에도 됩니다. 힘을 모으는 동안에는 그대로 멈춥니다. */
    func rubberAim(_ p: Int) {
      let mine = p * Self.RUBS
      if (s[Self.EOUT + mine + s[Self.EPICK + p]] > 0) {
        for i in stride(from: 0, to: Self.RUBS, by: 1) {
          if (s[Self.EOUT + mine + s[Self.EPICK + p]] > 0) { s[Self.EPICK + p] = i; }
        }
      }
      if (s[Self.ETURN] == p && s[Self.ECHARGE] > 0) { return; }
      if (pressed(p, Self.UP)) { rubberPick(p, -1); }
      if (pressed(p, Self.DOWN)) { rubberPick(p, 1); }
      let way = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
      s[Self.EHOLD + p] = way == 0 ? 0 : s[Self.EHOLD + p] + 1
      let h = s[Self.EHOLD + p]
      s[Self.EAIM + p] = (s[Self.EAIM + p] + way * (h == 1 ? 1 : h < 8 ? 0 : h < 18 ? 2 : 4) + 360) % 360
    }
    /** 화면에서 바로 위(-1)나 아래(1)에 있는 내 지우개. 끝이면 반대쪽 끝으로 갑니다. */
    func rubberPick(_ p: Int, _ way: Int) {
      let mine = Self.EY + p * Self.RUBS
      let now = s[mine + s[Self.EPICK + p]]
      var best = s[Self.EPICK + p]
      var far = 99999
      for i in stride(from: 0, to: Self.RUBS, by: 1) {
        var gap = (s[mine + i] - now) * way
        if (gap <= 0) { gap += 40000; }
        if (s[Self.EOUT + p * Self.RUBS + i] == 0 && i != s[Self.EPICK + p] && gap < far) { best = i; far = gap; }
      }
      s[Self.EPICK + p] = best
    }
    func rubberNext() {
      for k in stride(from: 0, to: Self.RUBS * 2, by: 1) { s[Self.EDX + k] = 0; s[Self.EDY + k] = 0; }
      s[Self.EMOVE] = 0
      s[Self.ETURN] = 1 - s[Self.ETURN]
      s[Self.ECLOCK] = Self.FLICK
    }
    func rubberHit(_ x: Int, _ y: Int) {
      s[Self.EHIT] = x
      s[Self.EHIT + 1] = y
      s[Self.EHIT + 2] = tick
    }
    func rubberSlide() {
      s[Self.EMOVE] += 1
      for half in stride(from: 0, to: 2, by: 1) {
        for k in stride(from: 0, to: Self.RUBS * 2, by: 1) {
          if (s[Self.EOUT + k] < 14) { s[Self.EX + k] += div(s[Self.EDX + k], 2); s[Self.EY + k] += div(s[Self.EDY + k], 2); }
        }
        for a in stride(from: 0, to: Self.RUBS * 2, by: 1) {
          for b in stride(from: a + 1, to: Self.RUBS * 2, by: 1) {
            if (s[Self.EOUT + a] == 0 && s[Self.EOUT + b] == 0) { rubberBump(a, b); }
          }
          if (s[Self.EOUT + a] == 0) { rubberMug(a); }
        }
      }
      var moving = false
      for k in stride(from: 0, to: Self.RUBS * 2, by: 1) {
        let v = isqrt(s[Self.EDX + k] * s[Self.EDX + k] + s[Self.EDY + k] * s[Self.EDY + k])
        if (v <= Self.GRIP) { s[Self.EDX + k] = 0; s[Self.EDY + k] = 0; } else {
          s[Self.EDX + k] -= div(s[Self.EDX + k] * Self.GRIP, v)
          s[Self.EDY + k] -= div(s[Self.EDY + k] * Self.GRIP, v)
          moving = moving || s[Self.EOUT + k] < 14
        }
        if (s[Self.EOUT + k] == 0 && (s[Self.EX + k] < Self.DESKL || s[Self.EX + k] > Self.DESKR || s[Self.EY + k] < Self.DESKT || s[Self.EY + k] > Self.DESKB)) {
          s[Self.EOUT + k] = 1
          s[k < Self.RUBS ? 1 : 0] += 1
          moving = true
        }
      }
      if (s[0] == Self.RUBS || s[1] == Self.RUBS) { finish(s[0], s[1], false); } else if (!moving) { rubberNext(); }
    }
    /** 두 지우개가 부딪히면 마주 보는 방향의 빠르기를 거의 다 주고받습니다. */
    func rubberBump(_ a: Int, _ b: Int) {
      let dx = s[Self.EX + b] - s[Self.EX + a]
      let dy = s[Self.EY + b] - s[Self.EY + a]
      if (abs(dx) >= Self.RUBBER * 2 || abs(dy) >= Self.RUBBER * 2) { return; }
      let far = max(1, isqrt(dx * dx + dy * dy))
      if (far >= Self.RUBBER * 2) { return; }
      let push = div((s[Self.EDX + a] - s[Self.EDX + b]) * dx + (s[Self.EDY + a] - s[Self.EDY + b]) * dy, far)
      if (push > 0) {
        let jx = div(div(push * 90, 100) * dx, far)
        let jy = div(div(push * 90, 100) * dy, far)
        s[Self.EDX + a] -= jx
        s[Self.EDY + a] -= jy
        s[Self.EDX + b] += jx
        s[Self.EDY + b] += jy
        rubberHit(s[Self.EX + a] + div(dx, 2), s[Self.EY + a] + div(dy, 2))
      }
      let over = div(Self.RUBBER * 2 - far + 1, 2)
      s[Self.EX + a] -= div(dx * over, far)
      s[Self.EY + a] -= div(dy * over, far)
      s[Self.EX + b] += div(dx * over, far)
      s[Self.EY + b] += div(dy * over, far)
    }
    func rubberMug(_ k: Int) {
      for i in stride(from: 0, to: 2, by: 1) {
        let mx = Self.MUGX[s[Self.ELAY] * 2 + i] * 100
        let dx = s[Self.EX + k] - mx
        let dy = s[Self.EY + k] - Self.MUGY[s[Self.ELAY] * 2 + i] * 100
        if (mx > 0 && abs(dx) < Self.RUBBER + Self.MUG && abs(dy) < Self.RUBBER + Self.MUG) {
          let far = max(1, isqrt(dx * dx + dy * dy))
          if (far < Self.RUBBER + Self.MUG) {
            let push = div(s[Self.EDX + k] * dx + s[Self.EDY + k] * dy, far)
            if (push < 0) {
              s[Self.EDX + k] -= div(div(push * 18, 10) * dx, far)
              s[Self.EDY + k] -= div(div(push * 18, 10) * dy, far)
              rubberHit(s[Self.EX + k] - div(dx * Self.RUBBER, far), s[Self.EY + k] - div(dy * Self.RUBBER, far))
            }
            s[Self.EX + k] += div(dx * (Self.RUBBER + Self.MUG - far), far)
            s[Self.EY + k] += div(dy * (Self.RUBBER + Self.MUG - far), far)
          }
        }
      }
    }

    // ---- 이 기기의 조작 -------------------------------------------------------------------------------------------
    // 모두 키보드로 합니다. 보낼 입력은 outValue에 쌓입니다. outTurn이 0보다 크면 비공개 선택(차례 + 1)입니다.
    var outCount: Int = 0
    var outValue: [Int] = []
    var outTurn: [Int] = []
    var sealedTurns: Int = 0
    var myTick: Int = 0

    static let UMASK: Int = 0
    static let ULANE: Int = 2// 청소 당번에서 고른 펫
    static let UCOUNT: Int = 3
    static let UHAND: Int = 4// 들고 있는 문구 + 1
    static let UCURSOR: Int = 5// 기억력: 0~11 칸, 12~19 필통, 20 제출
    static let USENT: Int = 6// 제출함
    static let UUSED: Int = 7// 제출하기까지 걸린 틱
    static let UHELD: Int = 8// 방향키 넷을 누르고 있는 틱
    static let UANGLE: Int = 12
    static let UPOWER: Int = 13
    static let UBACK: Int = 14// 필통에서 돌아갈 칸
    static let UPLACE: Int = 16// 문구를 놓은 칸 + 1
    static let UPUT: Int = 24// 펫마다 보낼 곳
    static let SUBMIT: Int = 20

    func uiStart() {
      outCount = 0
      outValue = zeros(64)
      outTurn = zeros(64)
      sealedTurns = 0
      myTick = -1
      u = zeros(64)
      u[Self.UANGLE] = 45
      u[Self.UPOWER] = 65
      u[Self.UHAND] = 1
      u[Self.UPUT + 1] = 1
    }
    func emit(_ value: Int, _ turn: Int) {
      if (outCount < 64) { outValue[outCount] = value; outTurn[outCount] = turn; outCount += 1; }
    }
    /** 방향키와 스페이스는 1·2·4·8·16입니다. */
    func uiKey(_ code: Int, _ down: Bool) {
      var key = code
      if (me == 1 && (Self.MIRROR[game] == 1 || game == 0)) { key = code == Self.LEFT ? Self.RIGHT : code == Self.RIGHT ? Self.LEFT : code; }
      let mask = down ? u[Self.UMASK] | key : u[Self.UMASK] & (31 - key)
      if (mask == u[Self.UMASK]) { return; }
      u[Self.UMASK] = mask
      if (Self.OPENLY[game] == 1) { emit(mask, 0); } else if (down && key == Self.SPACE) { uiPress(); } else if (down) { uiMove(key); }
    }
    /** 방향키를 누르고 있으면 0.3초 뒤부터 되풀이하고, 오래 누를수록 빨라집니다. 펫 세기는 한 마리씩 맞추기 쉽게 느립니다. */
    func uiRepeat() {
      for k in stride(from: 0, to: 4, by: 1) {
        let key = 1 << k
        if ((u[Self.UMASK] & key) != 0) {
          u[Self.UHELD + k] += 1
          if (u[Self.UHELD + k] > 8 && (game == 15 ? u[Self.UHELD + k] % 6 == 0 : u[Self.UHELD + k] > 30 || u[Self.UHELD + k] % 3 == 0)) { uiMove(key); }
        } else {
          u[Self.UHELD + k] = 0
        }
      }
    }
    func uiMove(_ key: Int) {
      if (game == 11 && myTick % Self.SHIFT < Self.SEND) {
        if (key == Self.LEFT) { u[Self.ULANE] = 0; }
        if (key == Self.RIGHT) { u[Self.ULANE] = 1; }
        if (key == Self.UP) { u[Self.UPUT + u[Self.ULANE]] = max(0, u[Self.UPUT + u[Self.ULANE]] - 1); }
        if (key == Self.DOWN) { u[Self.UPUT + u[Self.ULANE]] = min(2, u[Self.UPUT + u[Self.ULANE]] + 1); }
      }
      if (game == 12) { memoryMove(key); }
      if (game == 13) {
        if (key == Self.UP) { u[Self.UANGLE] = min(65, u[Self.UANGLE] + 1); }
        if (key == Self.DOWN) { u[Self.UANGLE] = max(20, u[Self.UANGLE] - 1); }
        if (key == Self.RIGHT) { u[Self.UPOWER] = min(100, u[Self.UPOWER] + 1); }
        if (key == Self.LEFT) { u[Self.UPOWER] = max(30, u[Self.UPOWER] - 1); }
      }
      if (game == 15 && u[Self.USENT] == 0 && myTick % Self.ROLL < Self.CALL) {
        if (key == Self.UP) { u[Self.UCOUNT] = min(30, u[Self.UCOUNT] + 1); }
        if (key == Self.DOWN) { u[Self.UCOUNT] = max(0, u[Self.UCOUNT] - 1); }
      }
    }
    func uiPress() {
      if (game == 12) { memoryPress(); }
      if (game == 15 && u[Self.USENT] == 0 && u[Self.UCOUNT] > 0 && myTick % Self.ROLL < Self.CALL) { u[Self.USENT] = 1; u[Self.UUSED] = max(0, myTick) % Self.ROLL; }
    }
    func memoryMove(_ key: Int) {
      if (myTick < Self.VIEW || u[Self.USENT] > 0) { return; }
      let c = u[Self.UCURSOR]
      var to = c
      if (c < Self.SPOTS) {
        if (key == Self.LEFT && c % 6 > 0) { to = c - 1; }
        if (key == Self.RIGHT && c % 6 < 5) { to = c + 1; }
        if (key == Self.UP && c >= 6) { to = c - 6; }
        if (key == Self.DOWN) { to = c < 6 ? c + 6 : Self.SPOTS + div(c % 6 * 7, 5); }
        u[Self.UBACK] = to < Self.SPOTS ? to : c
      } else if (c < Self.SUBMIT) {
        if (key == Self.LEFT) { to = max(Self.SPOTS, c - 1); }
        if (key == Self.RIGHT) { to = min(Self.SUBMIT - 1, c + 1); }
        if (key == Self.UP) { to = u[Self.UBACK]; }
        if (key == Self.DOWN) { to = Self.SUBMIT; }
      } else if (key == Self.UP) {
        to = memoryFree() > 0 ? Self.SPOTS + memoryFree() - 1 : u[Self.UBACK]
      }
      u[Self.UCURSOR] = to
    }
    /** 아직 놓지 않은 첫 문구 + 1, 다 놓았으면 0. */
    @discardableResult func memoryFree() -> Int {
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        if (u[Self.UPLACE + i] == 0) { return i + 1; }
      }
      return 0
    }
    /** 그 칸에 놓은 문구 + 1. */
    @discardableResult func memoryAt(_ cell: Int) -> Int {
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        if (u[Self.UPLACE + i] == cell + 1) { return i + 1; }
      }
      return 0
    }
    func memoryPress() {
      let c = u[Self.UCURSOR]
      if (myTick < Self.VIEW || u[Self.USENT] > 0) { return; }
      if (c == Self.SUBMIT) { u[Self.USENT] = 1; emit(100, 0); return; }
      if (c >= Self.SPOTS) {
        // 필통에서 고른 문구를 들고 놓던 자리로 돌아갑니다.
        if (u[Self.UPLACE + c - Self.SPOTS] == 0) { u[Self.UHAND] = c - Self.SPOTS + 1; u[Self.UCURSOR] = u[Self.UBACK]; }
        return
      }
      let there = memoryAt(c)
      if (there > 0) { u[Self.UPLACE + there - 1] = 0; }
      if (u[Self.UHAND] > 0) {
        u[Self.UPLACE + u[Self.UHAND] - 1] = c + 1
        u[Self.UHAND] = there > 0 ? there : memoryFree()
        if (u[Self.UHAND] == 0) { u[Self.UCURSOR] = Self.SUBMIT; }
      } else {
        u[Self.UHAND] = there
      }
    }
    /** 화면을 그릴 때마다 부릅니다. now는 공통 시계의 틱입니다. 마감이 되면 고른 답을 비공개로 냅니다. */
    func uiTick(_ now: Int) {
      let before = myTick
      if (now <= before) { return; }
      myTick = now
      for i in stride(from: max(before, now - 6), to: now, by: 1) { uiRepeat(); }
      if (game == 15 && now < duration) {
        if (before < 0 || div(before, Self.ROLL) != div(now, Self.ROLL)) { u[Self.UCOUNT] = 0; }
      }
      var due = sealTick(sealedTurns)
      while (due >= 0 && now >= due) {
        emit(uiAnswer(), sealedTurns + 1)
        sealedTurns += 1
        if (game == 15) { u[Self.USENT] = 0; }
        due = sealTick(sealedTurns)
      }
    }
    @discardableResult func uiAnswer() -> Int {
      if (game == 11) { return u[Self.UPUT] + u[Self.UPUT + 1] * 3; }
      if (game == 13) { return u[Self.UANGLE] + u[Self.UPOWER] * 128; }
      if (game == 15) { return u[Self.UCOUNT] + (u[Self.USENT] > 0 ? u[Self.UUSED] : Self.CALL) * 64; }
      if (game == 12) {
        var answer = 0
        for i in stride(from: 0, to: Self.THINGS, by: 1) { answer = answer * 13 + u[Self.UPLACE + Self.THINGS - 1 - i]; }
        return answer
      }
      return 0
    }
    /** 멈췄다 이어 갈 때 이미 낸 차례 수를 맞추고, 누르고 있던 키는 모두 놓은 것으로 합니다. */
    func uiResume(_ now: Int, _ turns: Int) {
      myTick = now
      sealedTurns = turns
      outCount = 0
      u[Self.UMASK] = 0
      if (Self.OPENLY[game] == 1) { emit(0, 0); }
    }

    // ---- 연습 상대이자 검사용 무작위 조작 -------------------------------------------------------------------------
    var botSeed: Int = 1
    var botMask: Int = 0
    @discardableResult func botRnd(_ n: Int) -> Int {
      botSeed = 48271 * (botSeed % 44488) - 3399 * div(botSeed, 44488)
      if (botSeed <= 0) { botSeed += 2147483647; }
      return div(botSeed, 16) % n
    }
    /** 연습 상대가 이 틱에 낼 입력. 낼 것이 없으면 -1입니다. */
    @discardableResult func botInput(_ side: Int, _ at: Int) -> Int {
      if (game == 12) { return at == Self.VIEW + 501 + side * 39 ? 100 : -1; }
      if (Self.OPENLY[game] == 0 || botRnd(9) != 0) { return -1; }
      let next = botRnd(32)
      if (next == botMask) { return -1; }
      botMask = next
      return next
    }
    @discardableResult func botSeal(_ turn: Int) -> Int {
      if (game == 11) { return botRnd(9); }
      if (game == 13) { return 35 + botRnd(20) + (60 + botRnd(30)) * 128; }
      if (game == 15) { return max(0, s[Self.RIGHTS + turn] + botRnd(3) - 1) + (150 + botRnd(Self.CALL - 150)) * 64; }
      var answer = 0
      for i in stride(from: 0, to: Self.THINGS, by: 1) { answer = answer * 13 + (botRnd(2) == 0 ? s[Self.SPOT + Self.THINGS - 1 - i] + 1 : 0); }
      return answer
    }
    /** 씨앗 하나로 두 사람을 무작위로 움직여 끝까지 돌린 결과. 두 플랫폼의 계산이 같은지 견줍니다. */
    @discardableResult func rehearse(_ which: Int, _ seed: Int, _ until: Int, _ side: Int) -> Int {
      start(which, seed * 7919 + 13, side)
      botSeed = seed * 104729 + 7
      var masks = zeros(2)
      var turn = 0
      while (result() == 0 && tick < until) {
        let at = tick
        for p in stride(from: 0, to: 2, by: 1) {
          botMask = masks[p]
          let v = botInput(p, at)
          if (v >= 0) { feed(p, at, v); }
          masks[p] = botMask
        }
        if (sealTick(turn) == at) {
          let a = botSeal(turn)
          let b = botSeal(turn)
          unseal(0, turn, a)
          unseal(1, turn, b)
          turn += 1
        }
        run(at + 1)
      }
      return digest() * 4 + result()
    }

    // ---- 종목 순서와 연전 -----------------------------------------------------------------------------------------
    var round: Int = 0// 지금 판 (0부터)
    var winsA: Int = 0
    var winsB: Int = 0
    var playing: Int = 0// 이번에 겨룰 종목, 끝났으면 -1
    var replay: Int = 0// 이번 판의 동점 재경기 번호

    @discardableResult func mix(_ seed: Int, _ n: Int) -> Int {
      let y = (seed % 2147000000) + n * 97
      let x = 48271 * (y % 44488) - 3399 * div(y, 44488)
      return x > 0 ? x : x + 2147483647
    }
    @discardableResult func matchSeed(_ seed: Int, _ match: Int) -> Int { return mix(seed, 1000 + match); }
    /** 지금까지의 결과(1·2 승, 3 비김)로 연전의 위치를 정합니다. 두 기기가 같은 씨앗을 쓰므로 재경기 종목도 같습니다. */
    func series(_ order: [Int], _ best: Int, _ seed: Int, _ results: [Int], _ count: Int) {
      round = 0
      winsA = 0
      winsB = 0
      replay = 0
      playing = order[0]
      let need = div(best, 2) + 1
      var used = zeros(Self.GAMES)
      var planned = zeros(Self.GAMES)
      for i in stride(from: 0, to: best, by: 1) { used[order[i]] = 1; planned[order[i]] = 1; }
      for i in stride(from: 0, to: count, by: 1) {
        if (results[i] == 3) {
          var left = 0
          for g in stride(from: 0, to: Self.GAMES, by: 1) { left += 1 - used[g]; }
          if (left == 0) {
            // 재경기 후보를 다 쓰면 처음 순서표와 방금 겨룬 종목만 뺍니다.
            for g in stride(from: 0, to: Self.GAMES, by: 1) {
              used[g] = planned[g] == 1 || g == playing ? 1 : 0
              left += 1 - used[g]
            }
          }
          var skip = div(mix(seed, i + 1), 16) % left
          var pick = -1
          for g in stride(from: 0, to: Self.GAMES, by: 1) {
            if (used[g] == 0) {
              if (skip == 0) { pick = g; }
              skip -= 1
            }
          }
          playing = pick
          used[pick] = 1
          replay += 1
        } else {
          if (results[i] == 1) { winsA += 1; } else { winsB += 1; }
          round += 1
          replay = 0
          if (winsA >= need || winsB >= need) { playing = -1; return; }
          playing = order[round]
        }
      }
    }
    /** 고정하지 않은 판(-1)을 서로 겹치지 않게 뽑아 채웁니다. */
    @discardableResult func draft(_ chosen: [Int], _ count: Int, _ seed: Int) -> [Int] {
      var order = zeros(count)
      var used = zeros(Self.GAMES)
      for i in stride(from: 0, to: count, by: 1) {
        order[i] = chosen[i]
        if (chosen[i] >= 0) { used[chosen[i]] = 1; }
      }
      botSeed = max(1, seed % 2147483646)
      for i in stride(from: 0, to: count, by: 1) {
        if (order[i] < 0) {
          var g = botRnd(Self.GAMES)
          while (used[g] != 0) { g = (g + 1 + botRnd(3)) % Self.GAMES; }
          used[g] = 1
          order[i] = g
        }
      }
      return order
    }

    // ---- 그림 도구 ------------------------------------------------------------------------------------------------
    // 320 × 224 칸의 색 배열(px)에 직접 그립니다. 위 180줄이 경기장이고 아래 44줄은 조작법을 적는 안내판입니다. 글자는 text*에 모아 두고 플랫폼이 그 위에 씁니다.
    static let DEEP: Int = 224
    var px: [Int] = []
    /** 여기부터 아래에는 그리지 않습니다. 안내판을 그릴 때만 맨 아래까지 엽니다. */
    var floorY: Int = 180
    /** 지금 틱에서 다음 틱까지 온 만큼(%). 화면은 1초에 60번, 규칙은 30번 돕니다. */
    var part: Int = 100
    /** 두 사람의 책상 펫: 사람 2 × 자세 5(앉기·걷기·걷기·기쁨·엎드림) × 19줄 × 21칸, 빈칸은 -1. 펫은 17×12이고 모자가 나올 자리를 위로 7줄, 양옆으로 2칸 둡니다. */
    static let PETW: Int = 21
    static let PETH: Int = 19
    static let PETDX: Int = 2
    static let PETDY: Int = 7
    var petPx: [Int] = []
    var names: [String] = []
    var textCount: Int = 0
    var textX: [Int] = []
    var textY: [Int] = []
    var textColor: [Int] = []
    var textAlign: [Int] = []// 0 왼쪽, 1 가운데, 2 오른쪽
    var textBig: [Int] = []
    var textWhat: [String] = []

    static let INK: Int = 0x4a3426
    static let PAPER: Int = 0xf6ebd3
    static let CARD: Int = 0xfff9ec
    static let WHITE: Int = 0xfffdf5
    static let GOLD: Int = 0xffd34d
    static let REDC: Int = 0xd9534f
    static let BLUE: Int = 0x4a7fb5
    static let GREEN: Int = 0x5a9a5f
    static let CHALK: Int = 0x2f5d50
    static let WOOD: Int = 0xc99668
    static let DARKWOOD: Int = 0xa8744a
    static let MINE: Int = 0xffd34d// 내 색은 노랑, 상대는 하늘색
    static let THEIRS: Int = 0x8fc3ea

    static let NOTEART: [Int] = [9, 7, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 4863014, 4863014, 16776693, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let BALLART: [Int] = [10, 10, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 16776693, 16776693, 16776693, 13620182, 4863014, 4863014, -1, -1, 4863014, 16776693, 16776693, 13620182, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 13620182, 4863014, 4863014, 16776693, 13620182, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 13620182, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 4863014, -1, 4863014, 16776693, 16776693, 13620182, 16776693, 16776693, 13620182, 4863014, -1, -1, 4863014, 4863014, 13620182, 16776693, 16776693, 16776693, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1]
    static let CASEART: [Int] = [20, 12, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4882357, 4882357, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 4863014, 4863014, 4863014, 4863014, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let MAGNETART: [Int] = [14, 11, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 4863014, 4863014, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, -1, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1]
    static let CROWNART: [Int] = [11, 8, 4863014, -1, -1, -1, -1, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, 4863014, 16765773, 4863014, -1, -1, 4863014, 4863014, 4863014, 16765773, 4863014, -1, 4863014, 16765773, 4863014, -1, 4863014, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, 16765773, 16765773, 16765773, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 14242639, 16765773, 16765773, 4882357, 16765773, 16765773, 14242639, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014]
    static let CLIPART: [Int] = [6, 9, -1, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 16776693, 16776693, 4882357, 4863014, 4863014, 4882357, 16776693, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4863014, 4863014, 4863014, -1]
    static let CLAMPART: [Int] = [12, 10, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 4863014, -1, -1, 4863014, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 16776693, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 15241530, 4863014, 4863014, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let COMICART: [Int] = [15, 8, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 14242639, 14242639, 16776693, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 16776693, 14242639, 14242639, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let DUSTART: [Int] = [16, 8, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 4863014, -1, -1, -1, -1, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 4863014, 4863014, 4863014, -1, 4863014, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let BROOMART: [Int] = [9, 10, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 15241530, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 16765773, 15241530, 16765773, 15241530, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let TEACHFRONT: [Int] = [18, 26, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 5978666, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 5978666, 5978666, -1, -1, -1, -1, 5978666, 16307120, 4863014, 4863014, 4863014, 16307120, 16307120, 16307120, 16307120, 4863014, 4863014, 4863014, 16307120, 5978666, -1, -1, -1, -1, 5978666, 16307120, 16307120, 16307120, 4863014, 4863014, 16307120, 16307120, 4863014, 4863014, 16307120, 16307120, 16307120, 5978666, -1, -1, -1, -1, 5978666, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 5978666, -1, -1, -1, -1, 5978666, 16307120, 4863014, 16776693, 14242639, 4863014, 4863014, 4863014, 4863014, 14242639, 16776693, 4863014, 16307120, 5978666, -1, -1, -1, -1, 5978666, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 5978666, -1, -1, -1, -1, -1, 16307120, 16033456, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16033456, 16307120, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 16307120, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 16307120, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 4863014, 14242639, 14242639, 14242639, 14242639, 4863014, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 4863014, 4863014, 4863014, 4863014, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 16776693, 16776693, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 5991344, 16776693, 16776693, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 16776693, 16776693, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 16776693, 16776693, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 16765773, 16765773, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 16307120, 16307120, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 16307120, 16307120, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1]
    static let TEACHBACK: [Int] = [18, 26, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 8016448, 8016448, 8016448, 8016448, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 8016448, 8016448, 8016448, 8016448, 8016448, 8016448, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 8016448, 8016448, 8016448, 8016448, 8016448, 8016448, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 8016448, 8016448, 8016448, 8016448, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, 16307120, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 16307120, -1, -1, -1, -1, 16307120, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 16307120, -1, -1, -1, -1, 16307120, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 16307120, -1, -1, -1, -1, -1, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, -1, -1, -1, -1, -1, -1, 16307120, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 16307120, -1, -1, -1, -1, -1, -1, -1, 16307120, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 5978666, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 16307120, 16307120, 16307120, 16307120, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 5991344, 5991344, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 5991344, 5991344, -1, -1, -1, -1, 16307120, 16307120, 4609167, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 5991344, 4609167, 16307120, 16307120, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1, -1, -1, -1, -1, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, 4609167, -1, -1, -1, -1]
    static let FISHART: [Int] = [16, 9, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4863014, 4863014, -1, -1, 4863014, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4863014, 4863014, 16033456, 16776693, 4863014, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 4863014, 4863014, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4863014, -1, -1, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4863014, 4863014, -1, -1, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1]
    static let TACKART: [Int] = [9, 9, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 16776693, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 13620182, -1, -1, -1, -1, -1, -1, -1, -1, 13620182, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, -1, -1, -1, -1]
    static let PLANEART: [Int] = [13, 8, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 13620182, 13620182, 13620182, 13620182, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 13620182, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let ERASERART: [Int] = [10, 5, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let PENCILART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16033456, 16033456, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 13620182, 16033456, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let RULERART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 11129838, 11129838, 4863014, 11129838, 4863014, 11129838, 11129838, 4863014, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 4863014, 11129838, 4863014, 11129838, 11129838, 4863014, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let SCISSORSART: [Int] = [12, 12, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, -1, 4863014, 13620182, -1, -1, -1, -1, -1, -1, -1, 13620182, 4863014, -1, -1, 4863014, 13620182, -1, -1, -1, -1, -1, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, -1, -1, -1, 13620182, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 13620182, -1, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 13620182, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, 4863014, 14242639, -1, 14242639, 4863014, -1, 4863014, 14242639, -1, 14242639, 4863014, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1]
    static let GLUEART: [Int] = [12, 12, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1]
    static let TAPEART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 16765773, 16765773, 16776693, 16776693, 16776693, 16776693, 16765773, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, 4863014, -1, 4863014, 16765773, 16765773, 16776693, 16776693, 16776693, 16776693, 16765773, 16765773, 16765773, 4863014, -1, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let CUPART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 14242639, 16033456, 14242639, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 14242639, 16033456, 16033456, 16033456, 4863014, 4863014, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, -1, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let STAPLERART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 10124480, 10124480, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 10124480, 10124480, 10124480, 10124480, 10124480, 4863014, -1, -1, 4863014, 10124480, 10124480, 10124480, 10124480, 10124480, 10124480, 10124480, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]

    func clear(_ c: Int) {
      if (px.count == 0) { px = zeros(Self.W * Self.DEEP); }
      floorY = Self.H
      rect(0, 0, Self.W, Self.H, c)
      textCount = 0
      if (textX.count == 0) {
        textX = zeros(80)
        textY = zeros(80)
        textColor = zeros(80)
        textAlign = zeros(80)
        textBig = zeros(80)
        textWhat = blank(80)
      }
    }
    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int) {
      let x0 = max(0, x)
      let x1 = min(Self.W, x + w)
      let y0 = max(0, y)
      let y1 = min(floorY, y + h)
      var j = y0
      while (j < y1) {
        var i = x0 + j * Self.W
        let end = x1 + j * Self.W
        while (i < end) { px[i] = c; i += 1; }
        j += 1
      }
    }
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int, _ edge: Int) {
      rect(x, y, w, h, edge)
      rect(x + 1, y + 1, w - 2, h - 2, c)
    }
    func pic(_ a: [Int], _ x: Int, _ y: Int, _ scale: Int, _ flip: Bool) {
      let w = a[0]
      for j in stride(from: 0, to: a[1], by: 1) {
        for i in stride(from: 0, to: w, by: 1) {
          let c = a[2 + j * w + (flip ? w - 1 - i : i)]
          if (c >= 0) { rect(x + i * scale, y + j * scale, scale, scale, c); }
        }
      }
    }
    /** 펫의 가운데 아래를 (x, y)에 놓습니다. frame: 0 앉기, 1·2 걷기, 3 기쁨, 4 엎드림. 걷는 그림은 원래 왼쪽을 봅니다. */
    func pet(_ p: Int, _ frame: Int, _ x: Int, _ y: Int, _ scale: Int, _ right: Bool) {
      if (petPx.count < Self.PETW * Self.PETH * 10) { rect(x - 6 * scale, y - 9 * scale, 12 * scale, 9 * scale, p == me ? Self.GOLD : Self.BLUE); return; }
      let from = (p * 5 + frame) * Self.PETW * Self.PETH
      for j in stride(from: 0, to: Self.PETH, by: 1) {
        for i in stride(from: 0, to: Self.PETW, by: 1) {
          let c = petPx[from + j * Self.PETW + (right ? Self.PETW - 1 - i : i)]
          if (c >= 0) { rect(x + (i - 10) * scale, y + (j - Self.PETH) * scale, scale, scale, c); }
        }
      }
    }
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ size: Int, _ c: Int) {
      let n = max(1, max(abs(x1 - x0), abs(y1 - y0)))
      for i in stride(from: 0, through: n, by: 1) { rect(x0 + div((x1 - x0) * i, n) - div(size, 2), y0 + div((y1 - y0) * i, n) - div(size, 2), size, size, c); }
    }
    func text(_ what: String, _ x: Int, _ y: Int, _ c: Int, _ align: Int, _ big: Int) {
      if (textCount >= 80) { return; }
      textWhat[textCount] = what
      textX[textCount] = x
      textY[textCount] = y
      textColor[textCount] = c
      textAlign[textCount] = align
      textBig[textCount] = big
      textCount += 1
    }
    /** 지금까지 그린 것을 좌우로 뒤집습니다. 글자는 자리만 옮깁니다. */
    func mirror() {
      for j in stride(from: 0, to: Self.H, by: 1) {
        for i in stride(from: 0, to: 160, by: 1) {
          let a = px[j * Self.W + i]
          px[j * Self.W + i] = px[j * Self.W + Self.W - 1 - i]
          px[j * Self.W + Self.W - 1 - i] = a
        }
      }
      for i in stride(from: 0, to: textCount, by: 1) {
        textX[i] = Self.W - textX[i]
        textAlign[i] = 2 - textAlign[i]
      }
    }
    /** 한 틱 사이를 매끄럽게 이은 상태 값. 멀리 건너뛴 것(새 자리)은 잇지 않습니다. */
    @discardableResult func glide(_ k: Int) -> Int {
      let d = s[k] - was[k]
      return abs(d) > 4000 ? s[k] : was[k] + div(d * part, 100)
    }
    @discardableResult func tint(_ p: Int) -> Int { return p == me ? Self.MINE : Self.THEIRS; }
    @discardableResult func gait(_ moving: Bool) -> Int { return moving ? 1 + div(tick, 5) % 2 : 0; }

    // ---- 한 장면 --------------------------------------------------------------------------------------------------
    func draw(_ now: Int) {
      clear(Self.PAPER)
      // 점수판을 먼저 그려야 맨 위로 올라간 펫의 머리와 모자가 가려지지 않습니다. 책갈피는 판이 점수판 밑으로 사라지므로 나중에 그립니다.
      if (game != 6) { hudBar(now); }
      if (game == 0) { dodgeDraw(); }
      if (game == 1) { volleyDraw(); }
      if (game == 2) { magnetDraw(); }
      if (game == 3) { crownDraw(); }
      if (game == 4) { raceDraw(); }
      if (game == 5) { chalkDraw(); }
      if (game == 6) { pageDraw(); }
      if (game == 7) { fishDraw(); }
      if (game == 8) { landDraw(); }
      if (game == 9) { booksDraw(); }
      if (game == 10) { comicDraw(); }
      if (game == 11) { cleanDraw(now); }
      if (game == 12) { memoryDraw(now); }
      if (game == 13) { planeDraw(now); }
      if (game == 14) { posterDraw(); }
      if (game == 15) { rollDraw(now); }
      if (game == 16) { rubberDraw(); }
      if (Self.MIRROR[game] == 1 && me == 1) { mirror(); }
      if (game == 6) { hudBar(now); }
      hud(now)
      board()
      guide()
    }
    @discardableResult func secondsLeft(_ now: Int) -> Int { return shownKeys >= 0 ? 99 : clamp(div(duration - now + Self.TPS - 1, Self.TPS), 0, Self.SECONDS[game]); }
    func hudBar(_ now: Int) {
      rect(0, 0, Self.W, 19, Self.CHALK)
      rect(0, 19, Self.W, 2, Self.DARKWOOD)
      box(145, 2, 30, 15, secondsLeft(now) <= 5 ? Self.REDC : Self.CARD, Self.INK)
    }
    func hud(_ now: Int) {
      rect(4, 4, 4, 11, Self.MINE)
      rect(Self.W - 8, 4, 4, 11, Self.THEIRS)
      if (names.count > 1) {
        text(names[0], 11, 3, Self.WHITE, 0, 0)
        text(names[1], Self.W - 11, 3, Self.WHITE, 2, 0)
      }
      let points = game == 0 || game == 1 || game == 5
      text(points ? str(firm(me, now)) : scoreText(me), 132, 3, Self.MINE, 2, 1)
      text(points ? str(firm(1 - me, now)) : scoreText(1 - me), 188, 3, Self.THEIRS, 0, 1)
      let left = secondsLeft(now)
      if (shownKeys >= 0) { text(str(lessonStep + 1) + "/" + str(Self.STEPS), 160, 3, Self.INK, 1, 1); return; }
      text(str(left), 160, 3, left <= 5 ? Self.WHITE : Self.INK, 1, 1)
    }

    // ---- 안내판 ---------------------------------------------------------------------------------------------------
    // 경기장 아래에 늘 이 종목의 키를 보여 줍니다. 누른 키에는 불이 들어옵니다.
    static let KEYROW: [Int] = [3, 16, 0, 3, 16, 0, 16, 0, 0, 15, 16, 0, 4, 8, 16, 15, 0, 0, 3, 8, 0, 16, 0, 0, 15, 0, 0, 3, 4, 16, 16, 0, 0, 3, 12, 0, 15, 16, 0, 12, 3, 0, 15, 16, 0, 12, 16, 0, 3, 12, 16]
    static let KEYSAY: [String] = ["옮기기", "던지기", "", "옮기기", "눌렀다 떼서 치기", "", "누르면 당기기, 떼면 식히기", "", "", "움직이기", "돌진", "", "뛰기", "미끄러지기", "질주", "방향 꺾기", "", "", "걷기", "내려가기", "", "자석 내리기", "", "", "선 긋기", "", "", "옮기기", "돌리기", "꽂기", "누르는 동안 읽기", "", "", "펫 고르기", "청소할 곳 고르기", "", "칸 고르기", "놓기, 집기", "", "각도", "힘", "", "움직이기", "누르는 동안 붙이기", "", "수 맞추기", "결정", "", "방향", "고르기", "눌렀다 떼기"]
    /** 위 글의 너비(칸). duel.test.mjs가 글자 수와 견줍니다. */
    static let KEYLONG: [Int] = [30, 30, 0, 30, 78, 0, 126, 0, 0, 40, 20, 0, 20, 50, 20, 44, 0, 0, 20, 40, 0, 54, 0, 0, 34, 0, 0, 30, 30, 20, 78, 0, 0, 44, 78, 0, 44, 48, 0, 20, 10, 0, 40, 88, 0, 44, 20, 0, 20, 30, 54]
    static let TIPS: [String] = ["종이가 코앞까지 왔을 때 던지면 되받아쳐요", "오래 누르면 강타, ↓와 함께 떼면 짧은 공", "게이지가 끝까지 차면 2초 동안 못 당겨요", "왕관을 쓴 쪽은 조금 느려요. 부딪히기만 하면 뺏어요", "빨간 것은 ↑, 파란 것은 ↓, 높은 책탑은 ↑ 두 번", "선이나 벽에 닿으면 상대 점수! 앞을 막아 보세요", "노란 금 간 책갈피는 ↓로 내려가고, 붉은 압정은 피해요", "클립 1점, 금색 집게 3점, 물고기 5점, 압정은 -2점", "내 땅 밖으로 선을 긋고 돌아오면 그 안이 내 땅이 돼요", "한 번에 여러 줄을 채우면 상대 책장이 밀려 올라가요", "분필이 멈추면 선생님이 곧 돌아봐요. 얼른 떼세요!", "한곳에 더 많이 보낸 쪽이 그곳의 먼지를 다 가져가요", "다 놓았으면 맨 아래의 이렇게 제출하기를 누르세요", "시간이 다 되면 저절로 날아가요. 바람을 보고 겨누세요", "찢어진 선을 따라 붙이되 글자는 가리지 마세요", "위에 나온 목도리만 세요. 딱 맞히면 2점, 하나 차이는 1점", "상대 지우개를 책상 밖으로! 너무 세면 나도 떨어져요"]
    /** 이 기기에서 누르고 있는 키. 튜토리얼에서는 시범을 보이는 키입니다. */
    var shownKeys: Int = -1
    @discardableResult func keyMask() -> Int {
      if (shownKeys >= 0) { return shownKeys; }
      // 둘째 사람의 화면이 뒤집히는 종목은 눌린 키도 뒤집어 저장됩니다.
      let mask = u[Self.UMASK]
      if (me == 0 || (Self.MIRROR[game] == 0 && game != 0)) { return mask; }
      return (mask & 28) + (mask & Self.LEFT) * 2 + div(mask & Self.RIGHT, 2)
    }
    /** 자판 한 개. 누르면 불이 들어오고 한 칸 내려갑니다. */
    func cap(_ key: Int, _ x: Int, _ y: Int, _ lit: Bool) {
      let w = key == Self.SPACE ? 46 : 14
      let down = lit ? 1 : 0
      rect(x, y + 1, w, 14, Self.INK)
      rect(x + 1, y + 2 + down, w - 2, 11 - down, lit ? Self.GOLD : Self.WHITE)
      if (!lit) { rect(x + 1, y + 12, w - 2, 2, 0xcdbf9f); }
      text(key == Self.SPACE ? "스페이스" : key == Self.LEFT ? "←" : key == Self.RIGHT ? "→" : key == Self.UP ? "↑" : "↓", x + div(w, 2), y + 2 + down, Self.INK, 1, 0)
    }
    /** 자판 묶음을 그리고 너비를 돌려줍니다. */
    @discardableResult func caps(_ keys: Int, _ x: Int, _ y: Int, _ pressedKeys: Int) -> Int {
      var wide = 0
      for k in stride(from: 0, to: 5, by: 1) {
        // 화면에서는 ← ↓ ↑ → 스페이스 차례입니다.
        let key = k == 0 ? Self.LEFT : k == 1 ? Self.DOWN : k == 2 ? Self.UP : k == 3 ? Self.RIGHT : Self.SPACE
        if ((keys & key) != 0) {
          if (y >= 0) { cap(key, x + wide, y, (pressedKeys & key) != 0); }
          wide += key == Self.SPACE ? 48 : 15
        }
      }
      return wide
    }
    func board() {
      floorY = Self.DEEP
      rect(0, Self.H, Self.W, Self.DEEP - Self.H, Self.CARD)
      rect(0, Self.H, Self.W, 2, Self.DARKWOOD)
      floorY = Self.H
    }
    func guide() {
      if (shownKeys >= 0) { return; }
      floorY = Self.DEEP
      let mask = keyMask()
      var whole = -14
      for i in stride(from: 0, to: 3, by: 1) {
        let keys = Self.KEYROW[game * 3 + i]
        if (keys > 0) { whole += caps(keys, 0, -1, 0) + 3 + Self.KEYLONG[game * 3 + i] + 14; }
      }
      var x = 160 - div(whole, 2)
      for i in stride(from: 0, to: 3, by: 1) {
        let keys = Self.KEYROW[game * 3 + i]
        if (keys > 0) {
          x += caps(keys, x, 185, mask) + 3
          text(Self.KEYSAY[game * 3 + i], x, 187, Self.INK, 0, 0)
          x += Self.KEYLONG[game * 3 + i] + 14
        }
      }
      text(Self.TIPS[game], 160, 207, 0x7a6350, 1, 0)
      floorY = Self.H
    }
    // 상대가 막 받아친 입력이 늦게 오면 점수가 났다가 되돌아갑니다. 점수판에는 0.2초 동안 그대로인 점수만 올립니다.
    var firmScore: [Int] = [0, 0]
    var firmTick: [Int] = [0, 0]
    var firmGame: Int = -1
    var firmLast: Int = 0
    @discardableResult func firm(_ p: Int, _ now: Int) -> Int {
      if (game != firmGame || now < firmLast || s[Self.OVER] != 0) { firmGame = game; firmScore[0] = s[0]; firmScore[1] = s[1]; firmTick[0] = now; firmTick[1] = now; }
      firmLast = now
      if (s[p] == firmScore[p]) { firmTick[p] = now; } else if (now - firmTick[p] >= 6) { firmScore[p] = s[p]; }
      return firmScore[p]
    }
    @discardableResult func scoreText(_ p: Int) -> String {
      if (game == 2) { return str(clamp(50 + div((p == 0 ? -s[Self.ROPE] : s[Self.ROPE]) * 50, Self.LINE), 0, 100)) + "%"; }
      if (game == 3) { return str(div(s[p], 30)) + "초"; }
      if (game == 4) { return str(s[p]) + "%"; }
      if (game == 6) { return "♥" + str(max(0, Self.HEARTS - s[p])); }
      if (game == 8) { return str(s[p]) + "칸"; }
      if (game == 9) { return str(s[p]) + "줄"; }
      if (game == 10) { return str(div(s[p], Self.PAGES)) + "쪽"; }
      if (game == 14) { return str(div(s[p], 10)) + "점"; }
      if (game == 15) { return str(s[p]) + "점"; }
      if (game == 16) { return str(s[p]) + "개"; }
      return str(s[p])
    }
    /** 결과 화면에 적는 이 경기의 점수. */
    @discardableResult func finalText(_ p: Int) -> String {
      // 한 틱 차이로 갈린 승부도 같은 수로 보이지 않게 잘게 적습니다.
      if (game == 3 || game == 10) {
        let one = game == 3 ? 30 : Self.PAGES
        let rest = div(s[p] % one * 100, one)
        return str(div(s[p], one)) + (rest < 10 ? ".0" : ".") + str(rest) + (game == 3 ? "초" : "쪽")
      }
      if (game == 4) { let far = min(10000, div(s[Self.DIST + p], div(Self.COURSE, 100))); return str(div(far, 100)) + "." + str(div(far % 100, 10)) + str(far % 10) + "%"; }
      if (game == 6) { return "놓침 " + str(s[p]) + "번"; }
      if (game == 14) { return str(div(s[p], 10)) + "." + str(s[p] % 10) + "점"; }
      if (game == 12 || game == 15) {
        // 같은 수로 갈렸으면 걸린 시간도 적습니다.
        let spent = game == 15 ? s[Self.USED + p] : s[Self.HANDED + p] > 0 ? s[Self.HANDED + p] - Self.VIEW : Self.PLACE
        let count = str(s[p]) + (game == 15 ? "점" : "개")
        return s[0] == s[1] ? count + " · " + str(div(spent, 30)) + "." + str(div(spent % 30, 3)) + "초" : count
      }
      if (game == 2) {
        let pull = p == 0 ? -s[Self.ROPE] : s[Self.ROPE]
        let away = min(500, div(max(pull, -pull) * 500 + Self.LINE - 1, Self.LINE))
        let shown = pull < 0 ? 500 - away : 500 + away
        return str(div(shown, 10)) + "." + str(shown % 10) + "%"
      }
      if (game == 9 && s[Self.BKFULL + p] > 0) { return str(s[p]) + "줄 · 책장 넘침"; }
      return scoreText(p)
    }

    @discardableResult func dodgeX(_ lane: Int) -> Int { return 160 + (me == 0 ? lane - 1 : 1 - lane) * 84; }
    func dodgeDraw() {
      rect(0, 21, Self.W, 159, 0xe9d3ab)
      for i in stride(from: 0, to: 8, by: 1) { rect(0, 40 + i * 20, Self.W, 1, 0xdcc190); }
      for i in stride(from: 0, to: 3, by: 1) {
        let x = 160 + (i - 1) * 84
        rect(x - 34, 21, 68, 159, 0xf1dfbd)
        rect(x - 34, 100, 68, 2, 0xd9bd8b)
        box(x - 30, 160, 60, 14, Self.WOOD, Self.INK)
        box(x - 30, 27, 60, 12, Self.WOOD, Self.INK)
      }
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] == 2 - me && s[n + 2] <= Self.CATCH) { box(dodgeX(s[n + 1]) - 30, 160, 60, 14, s[n + 1] == s[Self.DLANE + me] ? Self.GOLD : Self.WOOD, Self.INK); }
      }
      let them = 1 - me
      pet(them, s[Self.DHIT + them] > 0 ? 4 : s[Self.DARM + them] > 0 ? 3 : 0, dodgeX(s[Self.DLANE + them]), 60, 2, false)
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] != 0) {
          let mine = s[n] == me + 1
          let gone = max(0, (s[n + 3] - s[n + 2]) * 100 - 100 + part)
          let y = mine ? 142 - div(gone * 90, s[n + 3] * 100) : 52 + div(gone * 92, s[n + 3] * 100)
          let x = dodgeX(s[n + 1])
          rect(x - 9, y + 14, 18, 2, 0xd2b584)
          pic(Self.NOTEART, x - 9, y - 6, 2, div(tick, 4) % 2 == 0)
          rect(x - 9, y - 9, 18, 2, mine ? Self.MINE : Self.THEIRS)
        }
      }
      pet(me, s[Self.DHIT + me] > 0 ? 4 : s[Self.DARM + me] > 0 ? 3 : 0, dodgeX(s[Self.DLANE + me]), 162, 2, false)
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.DHIT + p] > 0) { text("맞았다!", dodgeX(s[Self.DLANE + p]), p == me ? 122 : 64, Self.REDC, 1, 1); }
      }
    }
    func volleyDraw() {
      rect(0, 21, Self.W, 137, 0xdfe9e2)
      for i in stride(from: 0, to: 5, by: 1) { box(14 + i * 62, 34, 44, 34, 0xbfe0f2, 0x9fb7b0); }
      rect(0, 158, Self.W, 22, Self.WOOD)
      rect(0, 158, Self.W, 2, Self.INK)
      rect(0, 166, Self.W, 1, Self.DARKWOOD)
      box(157, 128, 6, 31, 0xd9534f, Self.INK)
      rect(158, 134, 4, 2, Self.WHITE)
      rect(158, 144, 4, 2, Self.WHITE)
      if (s[Self.VWAIT] == 0) {
        // 내 쪽으로 오는 공은 떨어질 자리를 바닥에 보여 줍니다.
        var x = s[Self.BX]
        var y = s[Self.BY]
        var v = s[Self.BDY]
        while (y < Self.FLOOR) { v += Self.FALL; y += v; x += s[Self.BDX]; }
        if (s[Self.VSIDE] == me) { rect(div(x, 100) - 12, 159, 24, 3, Self.GOLD); }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let x = div(glide(Self.VX + p), 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT)
        pet(p, s[Self.VSWING + p] > 0 ? 3 : gait(moving), x, 159, 2, held(p, Self.RIGHT))
        if (s[Self.VHOLD + p] > 0) {
          box(x - 14, 113, 28, 5, Self.CARD, Self.INK)
          rect(x - 13, 114, div(min(8, s[Self.VHOLD + p]) * 26, 8), 3, s[Self.VHOLD + p] >= 8 ? Self.REDC : Self.GOLD)
        }
      }
      let bx = div(glide(Self.BX), 100)
      rect(bx - 6, 156, 12, 2, 0xb5815a)
      pic(Self.BALLART, bx - 8, div(glide(Self.BY), 100) - 18, 2, div(tick, 6) % 2 == 0)
      if (s[Self.VWAIT] > 8 && s[0] + s[1] > 0) { text(s[Self.VLAST] == me + 1 ? "내 점수!" : "상대 점수", 160, 82, s[Self.VLAST] == me + 1 ? Self.BLUE : Self.REDC, 1, 1); }
    }
    func magnetDraw() {
      rect(0, 21, Self.W, 159, 0xe7d8bd)
      box(12, 92, 296, 50, Self.WOOD, Self.INK)
      rect(13, 93, 294, 4, 0xe0b98f)
      rect(159, 86, 2, 60, Self.INK)
      for p in stride(from: 0, to: 2, by: 1) {
        let goal = p == 0 ? 90 : 230
        line(goal, 94, goal, 138, 2, tint(p))
        let x = p == 0 ? 34 : 286
        pet(p, s[Self.COLD + p] > 0 ? 4 : held(p, Self.SPACE) ? 3 : 0, x, 90, 2, p == 0)
        pic(Self.MAGNETART, p == 0 ? 40 : 252, 106, 2, false)
        box(x - 24, 148, 48, 10, Self.CARD, Self.INK)
        let heat = div(min(200, s[Self.HEAT + p]) * 46, 200)
        rect(x - 23, 149, heat, 8, s[Self.COLD + p] > 0 ? 0x9fb7c4 : s[Self.HEAT + p] > 120 ? Self.REDC : 0xf0a04b)
        rect(x - 23 + 27, 149, 1, 8, Self.INK)
        if (s[Self.COLD + p] > 0) { text("과열! 식히는 중", clamp(x, 44, 276), 162, Self.REDC, 1, 0); }
      }
      let cx = 160 + div(glide(Self.ROPE), 100)
      for p in stride(from: 0, to: 2, by: 1) {
        if (held(p, Self.SPACE) && s[Self.COLD + p] == 0) {
          for i in stride(from: 0, to: 4, by: 1) {
            let a = p == 0 ? 72 : 248
            let at = a + div((cx - a) * ((i * 10 + tick * 2) % 40), 40)
            rect(at, 114 + i % 2 * 6, 4, 2, tint(p))
          }
        }
      }
      pic(Self.CASEART, cx - 20, 104, 2, false)
    }
    func crownDraw() {
      rect(0, 21, Self.W, 159, 0xe9d3ab)
      for i in stride(from: 0, to: 10, by: 1) { rect(i * 32, 21, 1, 159, 0xdcc190); }
      for i in stride(from: 0, to: 6, by: 1) { rect(0, 26 + i * 28, Self.W, 1, 0xdcc190); }
      for i in stride(from: 0, to: 4, by: 1) {
        let d = i * 4
        rect(Self.DESKS[d] + 2, Self.DESKS[d + 1] + 4, Self.DESKS[d + 2], Self.DESKS[d + 3], 0xcdb07e)
        box(Self.DESKS[d], Self.DESKS[d + 1], Self.DESKS[d + 2], Self.DESKS[d + 3], Self.WOOD, Self.INK)
        rect(Self.DESKS[d] + 1, Self.DESKS[d + 1] + 1, Self.DESKS[d + 2] - 2, 3, 0xe0b98f)
      }
      // 점수판 바로 밑의 막대가 끝까지 차면 이깁니다.
      for p in stride(from: 0, to: 2, by: 1) {
        let fill = div(min(Self.REIGN, s[p]) * 156, Self.REIGN)
        rect(p == 0 ? 0 : 162, 21, 158, 5, Self.INK)
        rect(p == 0 ? 1 : 163, 22, 156, 3, 0x6b5a48)
        rect(p == 0 ? 1 : 319 - fill, 22, fill, 3, tint(p))
      }
      if (s[Self.CROWNED] == 0) { pic(Self.CROWNART, div(s[Self.KX], 100) - 11, div(s[Self.KY], 100) - 8 - div(tick, 8) % 2 * 2, 2, false); }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = s[Self.CY] <= s[Self.CY + 1] ? k : 1 - k
        let x = div(glide(Self.CX + p), 100)
        let y = div(glide(Self.CY + p), 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT) || held(p, Self.UP) || held(p, Self.DOWN)
        rect(x - 12, y + 7, 24, 3, tint(p))
        // 돌진을 다시 쓸 때까지 발밑의 띠가 차오릅니다.
        if (s[Self.REST + p] > 0) { rect(x + 12 - div(s[Self.REST + p] * 24, Self.AGAIN), y + 7, div(s[Self.REST + p] * 24, Self.AGAIN), 3, 0xa58f6a); }
        if (s[Self.DASH + p] > 0) {
          for i in stride(from: 1, to: 4, by: 1) { rect(x - s[Self.FACEX + p] * i * 9 - 3, y - s[Self.FACEY + p] * i * 9 - 3, 6, 6, 0xf7ecd6); }
        }
        pet(p, s[Self.STUN + p] > 0 ? 4 : s[Self.DASH + p] > 0 ? 3 : gait(moving), x, y + 9, 2, s[Self.FACEX + p] > 0)
        if (s[Self.STUN + p] > 0) {
          for i in stride(from: 0, to: 3, by: 1) { rect(x - 13 + (i * 11 + tick) % 27, y - 16 + (i + div(tick, 4)) % 2 * 2, 3, 3, Self.GOLD); }
        }
        if (s[Self.CROWNED] == p + 1) {
          pic(Self.CROWNART, x - 11, y - 30, 2, false)
          if (s[Self.GUARD] > 0 && div(tick, 3) % 2 == 0) { rect(x - 16, y - 12, 2, 18, Self.WHITE); rect(x + 14, y - 12, 2, 18, Self.WHITE); }
        }
      }
      if (s[Self.STUN + 1 - me] > 0) { text("뺏었다!", 160, 28, 0xb5552b, 1, 1); } else if (s[Self.STUN + me] > 0) { text("뺏겼다!", 160, 28, Self.REDC, 1, 1); } else { text(s[Self.CROWNED] == 0 ? "왕관을 먼저 집으세요!" : s[Self.CROWNED] == me + 1 ? "도망치세요!" : "쫓아가서 부딪히세요!", 160, 28, Self.INK, 1, 1); }
    }
    func raceBlock(_ i: Int, _ x: Int, _ top: Int, _ floor: Int, _ open: Bool) {
      let kind = s[Self.BLOCKKIND + i]
      // 뛰어넘을 것은 붉은색, 아래로 지나갈 것은 푸른색입니다.
      if (kind == 0) { pic(Self.CASEART, x - 10, floor - 12, 1, false); rect(x - 7, floor - 9, 14, 2, Self.REDC); }
      if (kind == 1) {
        box(x - 7, top, 14, floor - top - 17, 0xa9d3ee, Self.INK)
        for k in stride(from: 0, to: 6, by: 1) { rect(x - 6, top + 4 + k * 7, k % 2 == 0 ? 7 : 4, 1, Self.INK); }
        rect(x - 7, floor - 19, 14, 2, Self.BLUE)
      }
      if (kind == 2) {
        for k in stride(from: 0, to: 4, by: 1) {
          box(x - 11 + k % 2 * 2, floor - 7 - k * 7, 21 - k % 2 * 2, 8, k == 0 ? Self.REDC : k == 1 ? 0xe8913a : k == 2 ? 0xc96b8a : 0xd9534f, Self.INK)
          rect(x - 9 + k % 2 * 2, floor - 3 - k * 7, 17 - k % 2 * 2, 2, Self.WHITE)
        }
      }
      if (kind == 3) {
        pic(Self.BALLART, x - 6, floor - 11, 1, div(tick, 3) % 2 == 0)
        for k in stride(from: 0, to: 3, by: 1) { rect(x + 8 + k * 6, floor - 3 - k * 3, 8, 1, Self.WHITE); }
      }
      if (kind == 4) {
        pic(Self.PLANEART, x - 13, floor - 34, 2, true)
        for k in stride(from: 0, to: 3, by: 1) { rect(x + 16 + k * 7, floor - 30 + k * 4, 9, 1, Self.WHITE); }
      }
      if (kind > 4) {
        if (!open) {
          box(x - 9, floor - 17, 18, 18, Self.GOLD, Self.INK)
          rect(x - 1, floor - 16, 3, 16, 0xe8913a)
          rect(x - 8, floor - 10, 16, 3, 0xe8913a)
        } else if (kind == 5) {
          box(x - 9, floor - 9, 18, 10, Self.REDC, Self.INK)
          for k in stride(from: 0, to: 4, by: 1) { rect(x - 7 + k * 4, floor - 13, 2, 4, Self.INK); }
        } else {
          for k in stride(from: 0, to: 5, by: 1) { rect(x - 3 + k % 2 * 3, top + k * 4, 5, 2, 0x7d8489); }
          box(x - 9, top + 19, 18, floor - top - 36, Self.BLUE, Self.INK)
          rect(x - 6, floor - 24, 12, 3, Self.WHITE)
        }
      }
    }
    func raceDraw() {
      for row in stride(from: 0, to: 2, by: 1) {
        let p = row == 1 ? me : 1 - me
        let top = row == 1 ? 104 : 22
        let floor = top + 60
        let at = div(glide(Self.DIST + p), 100)
        let from = at - 70
        let rush = s[Self.RUSH + p] > 0
        rect(0, top, Self.W, 62, row == 1 ? 0xdcebf5 : 0xe4eee6)
        for i in stride(from: 0, to: 9, by: 1) {
          let w = i * 48 - ((div(from, 2) % 48 + 48) % 48)
          box(w, top + 6, 30, 22, 0xc4def0, 0xa9bcc4)
          rect(w + 14, top + 7, 2, 20, 0xa9bcc4)
        }
        rect(0, floor, Self.W, 14, Self.WOOD)
        rect(0, floor, Self.W, 2, Self.INK)
        for i in stride(from: 0, to: 12, by: 1) { rect(i * 32 - ((from % 32 + 32) % 32), floor + 7, 18, 1, Self.DARKWOOD); }
        let flag = Self.COURSE - from
        if (flag < Self.W + 20) {
          for i in stride(from: 0, to: 10, by: 1) { rect(flag + i % 2 * 5, top + 2 + i * 6, 5, 6, Self.INK); rect(flag + 5 - i % 2 * 5, top + 2 + i * 6, 5, 6, Self.WHITE); }
        }
        for i in stride(from: 0, to: Self.BLOCKS, by: 1) {
          let far = s[Self.BLOCK + i] - at
          let kind = s[Self.BLOCKKIND + i]
          // 공과 비행기는 이쪽으로 다가와서 더 늦게 나타나고 더 빨리 옵니다.
          let x = 70 + (kind == 3 || kind == 4 ? div(far * 17, 10) : far)
          if (x > -30 && x < Self.W + 30) {
            raceBlock(i, x, top, floor, far <= Self.PEEK)
            if (row == 1 && i < 8 && x > 0 && x < Self.W - 14 && (kind < 5 || far <= Self.PEEK)) {
              let twice = kind == 2
              box(x - (twice ? 13 : 7), floor + 2, twice ? 27 : 15, 12, Self.GOLD, Self.INK)
              text(twice ? "↑↑" : kind == 0 || kind == 3 || kind == 5 ? "↑" : "↓", x, floor + 3, Self.INK, 1, 0)
            }
          }
        }
        let up = div(glide(Self.RISE + p), 100)
        rect(60, floor - 1, 20, 2, Self.DARKWOOD)
        if (rush) { for i in stride(from: 1, to: 4, by: 1) { rect(62 - i * 13, floor - 6 - (tick + i * 5) % 18, 12, 2, tint(p)); } }
        pet(p, s[Self.TRIP + p] > 0 || s[Self.SLIDE + p] > 0 ? 4 : s[Self.LEAPS + p] > 0 ? 3 : 1 + div(tick, rush ? 2 : 4) % 2, 70, floor + 1 - up, 2, true)
        if (s[Self.LEAPS + p] > 1) { rect(62, floor + 3 - up, 5, 1, Self.WHITE); rect(73, floor + 3 - up, 5, 1, Self.WHITE); }
        if (s[Self.TRIP + p] > 0) { text("꽈당!", 70, top + 10, Self.REDC, 1, 1); } else if (s[Self.NICE + p] > 0) { text("아슬아슬!", 70, top + 8 + div(s[Self.NICE + p], 4), Self.BLUE, 1, 0); }
        box(6, top + 3, 52, 7, Self.CARD, Self.INK)
        rect(7, top + 4, div(s[Self.CHARGE + p], 2), 5, s[Self.CHARGE + p] >= 100 ? (div(tick, 4) % 2 == 0 ? Self.GOLD : 0xe8913a) : 0x8fc3ea)
        if (row == 1 && s[Self.CHARGE + p] >= 100) { text("스페이스 질주!", 64, top + 2, 0xb5552b, 0, 0); }
      }
      box(60, 97, 200, 8, Self.CARD, Self.INK)
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        rect(61 + div(min(Self.COURSE, div(s[Self.DIST + p], 100)) * 192, Self.COURSE), 95, 6, 12, Self.INK)
        rect(62 + div(min(Self.COURSE, div(s[Self.DIST + p], 100)) * 192, Self.COURSE), 96, 4, 10, tint(p))
      }
    }
    /** 한 칸을 가는 동안의 자리: 아직 못 온 거리(칸 크기 size의 1/100). */
    @discardableResult func lag(_ beat: Int, _ pace: Int, _ size: Int) -> Int { return size * 100 - div((beat * 100 + part) * size, pace); }
    func chalkDraw() {
      rect(0, 21, Self.W, 159, 0x2c574b)
      for i in stride(from: 1, to: 8, by: 1) { rect(i * 40, 21, 1, 159, 0x33604f); }
      for i in stride(from: 1, to: 4, by: 1) { rect(0, 20 + i * 40, Self.W, 1, 0x33604f); }
      for y in stride(from: 0, to: Self.CH, by: 1) {
        for x in stride(from: 0, to: Self.CW, by: 1) {
          let c = s[Self.BOARD + y * Self.CW + x]
          let head = (x == s[Self.HX] && y == s[Self.HY]) || (x == s[Self.HX + 1] && y == s[Self.HY + 1])
          if (c == 3) { rect(x * 5, 20 + y * 5, 5, 5, (x + y) % 2 == 0 ? 0xc99668 : 0xbd895a); } else if (c > 0 && !head) { rect(x * 5, 20 + y * 5, 5, 5, tint(c - 1)); rect(x * 5 + 1, 21 + y * 5, 2, 2, Self.WHITE); }
        }
      }
      // 가장자리가 곧 지워질 자리를 미리 깜빡입니다.
      if (s[Self.AGE] > Self.CLOSING - 60 && s[Self.PAUSE] == 0 && s[Self.RING] < 15 && div(tick, 5) % 2 == 0) {
        let r = s[Self.RING] * 5
        rect(r, 20 + r, Self.W - r * 2, 2, Self.REDC)
        rect(r, 178 - r, Self.W - r * 2, 2, Self.REDC)
        rect(r, 20 + r, 2, 160 - r * 2, Self.REDC)
        rect(Self.W - 2 - r, 20 + r, 2, 160 - r * 2, Self.REDC)
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let late = s[Self.PAUSE] > 0 ? 0 : div(max(0, lag(s[Self.BEAT], chalkPace(), 5)), 100)
        let d = s[Self.DIR + p]
        let x = s[Self.HX + p] * 5 + 2 - Self.DX4[d] * late
        let y = 22 + s[Self.HY + p] * 5 - Self.DY4[d] * late
        let hit = (s[Self.CRASH] & (p + 1)) != 0
        line(s[Self.HX + p] * 5 + 2 - Self.DX4[d] * 5, 22 + s[Self.HY + p] * 5 - Self.DY4[d] * 5, x, y, 5, tint(p))
        pet(p, hit ? 4 : gait(s[Self.PAUSE] == 0), x, y + 7, 1, d == 1)
        if (hit) { text("쿵!", clamp(x, 14, 306), max(24, y - 20), Self.WHITE, 1, 1); }
      }
      if (s[Self.PAUSE] > 0 && s[Self.CRASH] == 3) { text("동시에 쿵! 무득점", 160, 90, Self.WHITE, 1, 1); }
      if (s[Self.PAUSE] > 0 && s[Self.CRASH] == 0) { text("준비…", 160, 90, Self.WHITE, 1, 1); }
    }
    func heart(_ x: Int, _ y: Int, _ c: Int) {
      rect(x, y + 1, 7, 2, c)
      rect(x + 1, y, 2, 1, c)
      rect(x + 4, y, 2, 1, c)
      rect(x + 1, y + 3, 5, 1, c)
      rect(x + 2, y + 4, 3, 1, c)
      rect(x + 3, y + 5, 1, 1, c)
    }
    func pageDraw() {
      let scroll = glide(Self.SCROLL)
      rect(0, 21, Self.W, 159, 0xf4ead2)
      for i in stride(from: 0, to: 9, by: 1) { rect(0, 30 + (i * 20 - div(scroll, 200) % 20 + 20) % 180, Self.W, 1, 0xe3d6b8); }
      rect(159, 21, 2, 159, 0xe3d6b8)
      for r in stride(from: 0, to: Self.ROWS, by: 1) {
        let y = 20 + r * 30 - div(scroll, 100)
        if (y > 16 && y < Self.H) {
          for k in stride(from: 0, to: Self.COLS, by: 1) {
            let kind = s[Self.PAGE + r * Self.COLS + k]
            let old = s[Self.CREAK + r * Self.COLS + k]
            let x = k * 40 + 2
            if (kind == 1) { box(x, y, 36, 7, Self.BLUE, Self.INK); rect(x + 2, y + 1, 32, 1, 0x86b2de); }
            if (kind == 2 && (old < 12 || div(old, 3) % 2 == 0)) {
              box(x, y, 36, 5, old > 0 ? 0xf0a04b : 0xe8c88f, Self.INK)
              line(x + 11, y, x + 14, y + 4, 1, Self.INK)
              line(x + 24, y + 4, x + 26, y, 1, Self.INK)
            }
            if (kind == 3) {
              box(x, y + 3, 36, 4, Self.REDC, Self.INK)
              for n in stride(from: 0, to: 6, by: 1) { rect(x + 3 + n * 6, y - 3, 1, 6, Self.INK); rect(x + 2 + n * 6, y, 3, 3, 0xcfd3d6); }
            }
          }
        }
      }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        let x = div(glide(Self.PX + p), 100)
        let y = 20 + div(glide(Self.PY + p) - scroll, 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT)
        if (s[Self.PSAFE + p] == 0 || div(tick, 3) % 2 == 0) { pet(p, s[Self.PSAFE + p] > 18 ? 4 : s[Self.PROW + p] == 0 ? 3 : gait(moving), x, y + 1, 2, held(p, Self.RIGHT)); }
        rect(x - 5, y - 26, 10, 2, tint(p))
        if (s[Self.PSAFE + p] > 14) { text(s[Self.POUCH + p] == 1 ? "따끔!" : "놓쳤다!", clamp(x, 24, 296), clamp(y - 42, 32, 150), Self.REDC, 1, 1); }
      }
      rect(0, 21, Self.W, 5, 0x8c4a3a)
      for i in stride(from: 0, to: 20, by: 1) { rect(i * 16, 26, 8, 3, 0x8c4a3a); }
      rect(0, 177, Self.W, 3, 0x6d5a45)
    }
    func fishThing(_ kind: Int, _ x: Int, _ y: Int, _ right: Bool) {
      if (kind == 1) { pic(Self.CLIPART, x - 3, y - 4, 1, false); }
      if (kind == 2) { pic(Self.CLAMPART, x - 6, y - 5, 1, false); }
      if (kind == 3) { pic(Self.FISHART, x - 8, y - 5, 1, right); }
      if (kind == 4) { pic(Self.TACKART, x - 4, y - 5, 1, false); }
    }
    func fishDraw() {
      rect(0, 21, Self.W, 32, 0xe7d8bd)
      box(4, 52, 312, 126, 0xcfe4ea, Self.INK)
      rect(5, 53, 310, 6, 0xe3f1f4)
      for i in stride(from: 0, to: 14, by: 1) { rect(5 + (i * 23 + div(tick, 3)) % 308, 57 + i % 3, 9, 1, Self.WHITE); }
      rect(5, 160, 310, 17, 0xbcd6de)
      for i in stride(from: 0, to: 9, by: 1) {
        let rise = (tick + i * 31) % 100
        rect(20 + i * 34 + div(rise, 16) % 2, 158 - rise, 2, 2, 0xe9f6f9)
      }
      for i in stride(from: 0, to: Self.ITEMS, by: 1) {
        let o = Self.ITEM + i * Self.IS
        if (s[o + 3] == 0 || (s[o + 3] > 0 && s[o + 3] < 15)) { fishThing(s[o + 2], div(glide(o), 100), div(fishY(i, tick), 100), s[o + 4] > 0); }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let ax = p == 0 ? 105 : 215
        let swing = glide(Self.SWING + p)
        let rod = glide(Self.ROD + p)
        let x = div(hookX(p, swing, rod), 100)
        let y = div(hookY(swing, rod), 100)
        pet(p, s[Self.GOTAT + p] > 0 && s[Self.GOT + p] < 0 ? 4 : s[Self.FMODE + p] == 0 ? 0 : 3, p == 0 ? 72 : 248, 52, 2, p == 0)
        box(p == 0 ? 86 : 212, 38, 22, 5, Self.WOOD, Self.INK)
        line(ax, 40, x, y - 4, 1, Self.INK)
        let load = s[Self.LOAD + p]
        if (load > 0) { fishThing(s[Self.ITEM + (load - 1) * Self.IS + 2], x, y + 8, p == 0); }
        box(x - 5, y - 4, 10, 6, Self.REDC, Self.INK)
        rect(x - 4, y + 1, 3, 3, 0xcfd3d6)
        rect(x + 1, y + 1, 3, 3, 0xcfd3d6)
        rect(x - 5, y - 6, 10, 2, tint(p))
        if (s[Self.MISS + p] > 0) { text("같이 잡아서 놓쳤다!", 160, 62, Self.REDC, 1, 1); }
        if (s[Self.GOTAT + p] > 0) { text(s[Self.GOT + p] > 0 ? "+" + str(s[Self.GOT + p]) : "따끔! " + str(s[Self.GOT + p]), p == 0 ? 29 : 291, 24 + div(s[Self.GOTAT + p], 5), s[Self.GOT + p] > 0 ? Self.BLUE : Self.REDC, 1, 1); }
      }
    }
    @discardableResult func landHead(_ path: Int, _ x: Int, _ y: Int) -> Bool { return x == s[Self.HX + path - 1] && y == s[Self.HY + path - 1]; }
    func landDraw() {
      rect(0, 20, Self.W, 160, 0xf1e6cf)
      for y in stride(from: 0, to: Self.LH, by: 1) {
        for x in stride(from: 0, to: Self.LW, by: 1) {
          let i = y * Self.LW + x
          let land = s[Self.LAND + i]
          let path = s[Self.PATH + i]
          let px0 = x * 8
          let py0 = 20 + y * 8
          if (land > 0) {
            let mine = land == me + 1
            let edge = mine ? 0xd9a62e : 0x5f9bc9
            rect(px0, py0, 8, 8, mine ? ((x + y) % 2 == 0 ? 0xffe08a : 0xffd970) : ((x + y) % 2 == 0 ? 0xb9dcf5 : 0xa9d3ee))
            if (x == 0 || s[Self.LAND + i - 1] != land) { rect(px0, py0, 1, 8, edge); }
            if (x == Self.LW - 1 || s[Self.LAND + i + 1] != land) { rect(px0 + 7, py0, 1, 8, edge); }
            if (y == 0 || s[Self.LAND + i - Self.LW] != land) { rect(px0, py0, 8, 1, edge); }
            if (y == Self.LH - 1 || s[Self.LAND + i + Self.LW] != land) { rect(px0, py0 + 7, 8, 1, edge); }
          } else if ((x + y) % 2 == 0) { rect(px0, py0, 8, 8, 0xeadcc0); }
          // 앞서 그린 왼쪽·위 칸과 이어서 선이 끊겨 보이지 않게 합니다. 머리는 아래에서 따로 그립니다.
          if (path > 0 && !landHead(path, x, y)) {
            let c = path == me + 1 ? 0xe8913a : Self.BLUE
            let a = x > 0 && s[Self.PATH + i - 1] == path && !landHead(path, x - 1, y)
            let b = y > 0 && s[Self.PATH + i - Self.LW] == path && !landHead(path, x, y - 1)
            rect(a ? px0 - 2 : px0 + 2, py0 + 2, a ? 8 : 4, 4, c)
            if (b) { rect(px0 + 2, py0 - 2, 4, 6, c); }
          }
        }
      }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        let go = s[Self.LGO + p]
        let late = go > 0 ? div(max(0, lag(s[Self.LBEAT], Self.LPACE, 8)), 100) : 0
        let d = max(0, go - 1)
        let x = s[Self.HX + p] * 8 + 4 - Self.DX4[d] * late
        let y = 24 + s[Self.HY + p] * 8 - Self.DY4[d] * late
        if (s[Self.TRAIL + p] > 0 && go > 0) { line(s[Self.HX + p] * 8 + 4 - Self.DX4[d] * 8, 24 + s[Self.HY + p] * 8 - Self.DY4[d] * 8, x, y, 4, p == me ? 0xe8913a : Self.BLUE); }
        pet(p, s[Self.LCUT + p] > 0 ? 4 : s[Self.LGAINAT + p] > 0 ? 3 : gait(go > 0), x, y + 5, 1, s[Self.DIR + p] == 1)
        if (s[Self.LCUT + p] > 0) { text("선이 끊겼다!", clamp(x, 40, 280), max(24, y - 22), Self.REDC, 1, 1); }
        if (s[Self.LGAINAT + p] > 0 && s[Self.LGAIN + p] > 0) { text("+" + str(s[Self.LGAIN + p]) + "칸", clamp(x, 24, 296), max(24, y - 28 + div(s[Self.LGAINAT + p], 4)), p == me ? 0xb5552b : Self.BLUE, 1, 1); }
      }
    }
    /** 고르는 시간이 얼마나 남았는지. */
    func pickBar(_ left: Int, _ whole: Int, _ y: Int) {
      box(110, y, 100, 6, Self.CARD, Self.INK)
      rect(111, y + 1, div(clamp(left, 0, whole) * 98, whole), 4, left < 45 ? Self.REDC : Self.GOLD)
    }
    /** 말풍선. 꼬리는 아래에 있습니다. */
    func bubble(_ what: String, _ x: Int, _ y: Int, _ w: Int, _ c: Int) {
      box(x - div(w, 2), y, w, 17, c, Self.INK)
      rect(x - 2, y + 16, 5, 3, Self.INK)
      rect(x - 1, y + 15, 3, 3, c)
      text(what, x, y + 3, Self.INK, 1, 0)
    }
    func teacher(_ x: Int, _ y: Int) {
      let mode = s[Self.TMODE]
      if (mode == 2) {
        pic(Self.TEACHFRONT, x - 27, y - 78, 3, false)
        line(x + 20, y - 34, x + 44, y - 48, 6, 0x5b6bb0)
        box(x + 42, y - 53, 7, 7, 0xf8d3b0, Self.INK)
        return
      }
      let sway = mode == 1 ? (div(tick, 2) % 2 == 0 ? 2 : -2) : 0
      pic(Self.TEACHBACK, x - 27 + sway, y - 78, 3, false)
      if (mode == 0) {
        // 분필을 든 손이 움직이면 쓰는 중입니다.
        let w = tick % 24
        let hx = x + 34 + (w < 12 ? w : 24 - w)
        let hy = y - 66 + w % 6
        line(x + 18, y - 36, hx, hy, 6, 0x5b6bb0)
        box(hx - 3, hy - 4, 7, 7, 0xf8d3b0, Self.INK)
        rect(hx + 1, hy - 8, 2, 5, Self.WHITE)
      } else {
        line(x + 18 + sway, y - 36, x + 26 + sway, y - 20, 6, 0x5b6bb0)
        box(x + 23 + sway, y - 21, 7, 7, 0xf8d3b0, Self.INK)
      }
    }
    func comicDraw() {
      let mode = s[Self.TMODE]
      rect(0, 21, Self.W, 159, 0xefe6cf)
      box(34, 28, 252, 70, Self.CHALK, Self.DARKWOOD)
      rect(35, 97, 250, 3, 0xc99668)
      // 칠판 글씨는 쓰는 만큼 늘어납니다.
      let wrote = div(tick, 9) % 60
      for i in stride(from: 0, to: wrote, by: 1) {
        if (i % 10 < 9) { rect(44 + i % 20 * 11 + (i % 20 > 9 ? 10 : 0), 38 + div(i, 20) * 16, 6 + i % 3 * 2, 2, 0x9fc4b5); }
      }
      rect(0, 112, Self.W, 68, 0xd9bd8b)
      rect(0, 112, Self.W, 1, 0xb99a68)
      if (mode == 2) {
        for i in stride(from: 0, to: 24, by: 1) { rect(160 - 20 - i * 6, 84 + i * 4, 40 + i * 12, 4, i % 2 == 0 ? 0xffe39a : 0xffeab3); }
      }
      teacher(160, 114)
      if (mode == 1) { bubble("…?", 112, 38, 26, Self.CARD); }
      if (mode == 2) { bubble("거기 !!", 104, 34, 46, 0xffb3a8); }
      for p in stride(from: 0, to: 2, by: 1) {
        let mine = p == me
        let x = mine ? 70 : 250
        let caught = s[Self.CAUGHT + p] > 0
        let reading = held(p, Self.SPACE) && !caught
        let fast = comicSpeed(p)
        pet(p, caught ? 4 : reading ? 3 : 0, x, 152, 3, mine)
        box(x - 52, 150, 104, 13, Self.WOOD, Self.INK)
        rect(x - 51, 151, 102, 3, 0xe0b98f)
        rect(x - 44, 163, 8, 17, Self.DARKWOOD)
        rect(x + 36, 163, 8, 17, Self.DARKWOOD)
        if (reading) {
          pic(Self.COMICART, x - 15, 139, 2, div(tick, 9 - fast * 2) % 2 == 0)
          for i in stride(from: 0, to: fast, by: 1) { heart(x + 24 + i * 9, 122 - (tick + i * 6) % 10, Self.REDC); }
        } else if (!caught) { box(x - 17, 134, 34, 18, Self.GREEN, Self.INK); rect(x - 12, 139, 24, 2, Self.WHITE); rect(x - 12, 143, 16, 2, Self.WHITE); }
        // 읽은 쪽은 책상 위에 쌓입니다.
        let pile = min(16, div(s[p], Self.PAGES * 4))
        for i in stride(from: 0, to: pile, by: 1) { rect(x - 48, 149 - i * 2, 18, 1, i % 2 == 0 ? Self.REDC : Self.WHITE); rect(x - 48, 148 - i * 2, 18, 1, Self.INK); }
        if (caught) { box(x - 38, 86, 76, 16, Self.WHITE, Self.REDC); text("들켰다! -4쪽", x, 88, Self.REDC, 1, 1); } else if (reading) { text("×" + str(fast), x - 38, 104, 0xb5552b, 1, 1); }
      }
      if (s[Self.CAUGHT + me] > 34) { rect(0, 21, Self.W, 3, Self.REDC); rect(0, 177, Self.W, 3, Self.REDC); rect(0, 21, 3, 159, Self.REDC); rect(Self.W - 3, 21, 3, 159, Self.REDC); }
    }
    static let ZONES: [String] = ["칠판", "창문", "바닥"]
    @discardableResult func cleanColor(_ i: Int) -> Int { return i == 0 ? 0x3d6d60 : i == 1 ? 0xbfe0f2 : 0xdcb88a; }
    func cleanDraw(_ now: Int) {
      let turn = min(Self.SHIFTS - 1, div(tick, Self.SHIFT))
      let at = tick - turn * Self.SHIFT
      let shown = at > Self.SEND
      let run = at - Self.SEND
      rect(0, 21, Self.W, 159, 0xe9e2cf)
      for i in stride(from: 0, to: 3, by: 1) {
        let y = 23 + i * 44
        let took = shown && run > Self.SWEEP * (i + 1) ? s[Self.TOOK + i] : 0
        let since = run - Self.SWEEP * (i + 1)
        let looking = shown && run > Self.SWEEP * i && since <= 0
        box(4, y, 312, 42, cleanColor(i), Self.INK)
        if (looking || (shown && since > 0 && since < 10)) { box(5, y + 1, 310, 40, cleanColor(i), Self.GOLD); }
        if (i == 1) { rect(108, y + 2, 2, 38, 0xe8f5fb); rect(210, y + 2, 2, 38, 0xe8f5fb); }
        if (i == 2) { rect(6, y + 14, 308, 1, 0xc9a273); rect(6, y + 28, 308, 1, 0xc9a273); }
        let ink = i == 0 ? Self.WHITE : Self.INK
        text(Self.ZONES[i], 10, y + 15, ink, 0, 1)
        // 먼지는 차지한 쪽으로 쓸려 갑니다.
        let dust = s[Self.DUST + i]
        let pull = took == 0 || took == 3 ? 0 : min(58, since * 6) * (took == me + 1 ? -1 : 1)
        if (took == 0 || took == 3 || since < 14) {
          for k in stride(from: 0, to: min(7, div(dust + 1, 2)), by: 1) { pic(Self.DUSTART, 152 + pull + (k % 3 - 1) * 13, y + 30 - div(k, 3) * 5, 1, k % 2 == 0); }
        }
        if (took == 1 || took == 2) {
          let mine = took == me + 1
          text((mine ? "내가 +" : "상대 +") + str(dust), 160, y + 14, mine ? (i == 0 ? Self.GOLD : 0xb5552b) : (i == 0 ? Self.THEIRS : Self.BLUE), 1, 1)
        } else {
          let none = s[Self.PUT + i] + s[Self.PUT + 3 + i] == 0
          let wide = took == 3 ? (none ? 62 : 92) : 52
          box(160 - div(wide, 2), y + 3, wide, 15, took == 3 ? 0xf5c6bf : Self.CARD, Self.INK)
          text(took == 3 ? (none ? "다음에 쌓임" : "비김! 다음에 쌓임") : "먼지 " + str(dust), 160, y + 5, Self.INK, 1, 0)
        }
        if (!shown) { text("?", 268, y + 10, ink, 1, 2); }
      }
      for i in stride(from: 0, to: 3, by: 1) {
        let y = 23 + i * 44
        let took = shown && run > Self.SWEEP * (i + 1) ? s[Self.TOOK + i] : 0
        for p in stride(from: 0, to: 2, by: 1) {
          let mine = p == me
          for k in stride(from: 0, to: Self.CREW, by: 1) {
            let place = shown ? s[Self.WENT + p * 2 + k] : mine ? u[Self.UPUT + k] : -1
            if (place == i) {
              // 상대의 펫은 공개될 때 옆에서 걸어 들어옵니다.
              let walk = mine || !shown ? 0 : max(0, 90 - run * 6)
              let x = 62 + k * 32 - walk
              if (mine && !shown && u[Self.ULANE] == k) {
                rect(x - 15, y + 37, 30, 4, Self.REDC)
                rect(x - 14, y + 38, 28, 2, Self.GOLD)
              }
              pet(p, took == p + 1 ? 3 : took > 0 && took != 3 ? 4 : walk > 0 ? gait(true) : 0, mine ? x : Self.W - x, y + 39, 2, mine)
            }
          }
        }
      }
      text(str(turn + 1) + "/" + str(Self.SHIFTS), 8, 158, Self.INK, 0, 0)
      if (shown) { text(run <= Self.SWEEP * 3 ? "누가 더 많이 보냈을까?" : "이번에 나 +" + str(cleanGot(me)) + " · 상대 +" + str(cleanGot(1 - me)), 160, 159, Self.INK, 1, 1); } else {
        text("펫 두 마리를 어디로 보낼까?", 160, 156, Self.INK, 1, 1)
        pickBar(Self.SEND - now % Self.SHIFT, Self.SEND, 172)
      }
    }
    /** 이번 차례에 얻은 먼지. */
    @discardableResult func cleanGot(_ p: Int) -> Int {
      var got = 0
      for i in stride(from: 0, to: 3, by: 1) { got += s[Self.TOOK + i] == p + 1 ? s[Self.DUST + i] : 0; }
      return got
    }
    func thing(_ i: Int, _ x: Int, _ y: Int, _ scale: Int) {
      if (i == 0) { pic(Self.PENCILART, x, y, scale, false); }
      if (i == 1) { pic(Self.ERASERART, x + scale, y + 4 * scale, scale, false); }
      if (i == 2) { pic(Self.RULERART, x, y, scale, false); }
      if (i == 3) { pic(Self.SCISSORSART, x, y, scale, false); }
      if (i == 4) { pic(Self.GLUEART, x, y, scale, false); }
      if (i == 5) { pic(Self.TAPEART, x, y, scale, false); }
      if (i == 6) { pic(Self.CUPART, x, y, scale, false); }
      if (i == 7) { pic(Self.STAPLERART, x, y, scale, false); }
    }
    @discardableResult func memoryCellX(_ k: Int) -> Int { return 23 + k % 6 * 46; }
    @discardableResult func memoryCellY(_ k: Int) -> Int { return 27 + div(k, 6) * 46; }
    func memoryDraw(_ now: Int) {
      rect(0, 21, Self.W, 159, 0xe7d8bd)
      box(18, 23, 284, 97, Self.WOOD, Self.INK)
      let looking = now < Self.VIEW
      let done = tick > s[Self.DUE]
      let c = u[Self.UCURSOR]
      var answer = s[Self.ANSWER + me] // 채점할 때는 낸 답을 보입니다: 다시 들어와 놓던 자리가 비어 있어도 같습니다.
      for k in stride(from: 0, to: Self.SPOTS, by: 1) { box(memoryCellX(k), memoryCellY(k), 44, 44, 0xf3e4c6, Self.DARKWOOD); }
      var placed = 0
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        let spot = s[Self.SPOT + i]
        if (looking) { thing(i, memoryCellX(spot) + 10, memoryCellY(spot) + 10, 2); } else {
          let at = (done ? answer % 13 : u[Self.UPLACE + i]) - 1
          answer = div(answer, 13)
          if (at >= 0) {
            placed += 1
            if (done) { box(memoryCellX(at), memoryCellY(at), 44, 44, at == spot ? 0xcfe8c4 : 0xf5c6bf, Self.INK); }
            thing(i, memoryCellX(at) + 10, memoryCellY(at) + 10, 2)
          } else if (!done) {
            box(32 + i * 32, 122, 31, 28, u[Self.UHAND] == i + 1 ? Self.GOLD : Self.CARD, Self.INK)
            thing(i, 36 + i * 32, 124, 2)
          }
        }
      }
      if (looking) {
        text("자리를 외우세요!", 160, 128, Self.INK, 1, 1)
        text(str(div(Self.VIEW - now + 29, 30)), 160, 144, Self.REDC, 1, 2)
        return
      }
      if (done) {
        text("나 " + str(s[me]) + "개 · 상대 " + str(s[1 - me]) + "개", 160, 130, Self.INK, 1, 1)
        if (s[me] == s[1 - me]) { text(s[Self.HANDED] == s[Self.HANDED + 1] ? "똑같아요!" : memoryRank(me) > memoryRank(1 - me) ? "같은 수! 내가 먼저 냈어요" : "같은 수! 상대가 먼저 냈어요", 160, 150, Self.REDC, 1, 1); }
        return
      }
      let sent = u[Self.USENT] > 0
      if (!sent && c < Self.SPOTS) {
        let x = memoryCellX(c)
        let y = memoryCellY(c)
        for k in stride(from: 0, to: 3, by: 1) { rect(x + k, y + k, 44 - k * 2, 1, Self.REDC); rect(x + k, y + 43 - k, 44 - k * 2, 1, Self.REDC); rect(x + k, y + k, 1, 44 - k * 2, Self.REDC); rect(x + 43 - k, y + k, 1, 44 - k * 2, Self.REDC); }
        if (u[Self.UHAND] > 0) { thing(u[Self.UHAND] - 1, x + 18, y - 4 - div(tick, 8) % 2, 2); }
      }
      if (!sent && c >= Self.SPOTS && c < Self.SUBMIT) { box(30 + (c - Self.SPOTS) * 32, 120, 35, 32, u[Self.UPLACE + c - Self.SPOTS] == 0 ? Self.GOLD : Self.CARD, Self.REDC); if (u[Self.UPLACE + c - Self.SPOTS] == 0) { thing(c - Self.SPOTS, 36 + (c - Self.SPOTS) * 32, 124, 2); } }
      let here = c == Self.SUBMIT && !sent
      if (here) { box(82, 151, 156, 22, Self.REDC, Self.INK); }
      box(84, 153, 152, 18, sent ? 0xcfe8c4 : here ? Self.GOLD : Self.CARD, Self.INK)
      text(sent ? "냈어요! 상대를 기다려요" : placed < Self.THINGS ? "이렇게 제출하기 (" + str(Self.THINGS - placed) + "개 남음)" : "이렇게 제출하기", 160, 157, Self.INK, 1, 0)
      if (s[Self.HANDED + 1 - me] > 0) { text("상대는 냈어요!", 310, 157, Self.REDC, 2, 0); }
      pickBar(s[Self.DUE] - now, Self.PLACE, 173)
    }
    func planeDraw(_ now: Int) {
      let turn = min(Self.THROWS - 1, div(tick, Self.FLIGHTS))
      let at = tick - turn * Self.FLIGHTS
      rect(0, 21, Self.W, 135, 0xcfe7f5)
      rect(0, 21, Self.W, 30, 0xb9dcf0)
      let w = s[Self.WIND + turn]
      // 구름과 바람개비가 바람 쪽으로 흐릅니다.
      for i in stride(from: 0, to: 4, by: 1) {
        let x = ((i * 97 + div(tick * w, 5)) % 380 + 380) % 380 - 30
        rect(x, 58 + i % 2 * 18, 26, 6, Self.WHITE)
        rect(x + 6, 54 + i % 2 * 18, 14, 4, Self.WHITE)
      }
      rect(0, 156, Self.W, 24, 0xe8dcc6)
      rect(0, 156, Self.W, 2, Self.INK)
      box(0, 146, 44, 12, Self.WOOD, Self.INK)
      text("바람 " + (w > 0 ? "→" : "←") + " " + str(abs(w)), 160, 24, Self.INK, 1, 1)
      for i in stride(from: 0, to: abs(w), by: 1) {
        let x = w > 0 ? 164 + i * 14 : 148 - i * 14
        line(x, 43, x + 8, 43, 2, Self.BLUE)
        line(w > 0 ? x + 8 : x, 43, x + 4, 39, 2, Self.BLUE)
        line(w > 0 ? x + 8 : x, 43, x + 4, 47, 2, Self.BLUE)
      }
      let t = div(planeTarget(min(tick, duration - 1)), 100)
      box(t - 17, 154, 34, 6, Self.REDC, Self.INK)
      rect(t - 11, 155, 22, 4, Self.WHITE)
      rect(t - 5, 155, 10, 4, Self.REDC)
      rect(t, 134, 1, 20, Self.INK)
      rect(t + 1, 134, 10, 7, Self.GOLD)
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.FLY + p] > 0) {
          var x = 2600
          var y = Self.TOSS
          var vx = planeRight(s[Self.SENT + p])
          var vy = planeUp(s[Self.SENT + p])
          var n = 0
          while (y < Self.SILL && n <= at - Self.THROW) {
            vx += w
            vy += 14
            x += vx
            y += vy
            n += 1
            if (n % 3 == 0 && y > 2200) { rect(div(x, 100), div(y, 100), 2, 2, tint(p)); }
          }
          let ax = div(glide(Self.AX + p), 100)
          let ay = div(glide(Self.AY + p), 100)
          if (ay > 26) { pic(Self.PLANEART, ax - 12, ay - 12, 2, false); rect(ax - 6, ay + 2, 12, 2, tint(p)); } else { rect(ax - 3, 26, 7, 2, tint(p)); rect(ax - 1, 23, 3, 3, tint(p)); }
        }
        if (s[Self.FLY + p] == 2) { text((p == me ? "나 " : "상대 ") + (s[Self.OFF + p] <= Self.BULL ? "명중! " : "") + str(div(s[Self.OFF + p], 100)) + "칸", p == me ? 64 : 256, 163, p == me ? Self.INK : Self.BLUE, 1, 1); }
      }
      if (now - turn * Self.FLIGHTS < Self.THROW) {
        // 바람을 뺀 처음 부분만 보여 줍니다. 나머지는 바람을 보고 어림합니다.
        var x = 2600
        var y = Self.TOSS
        let vx = planeRight(u[Self.UANGLE] + u[Self.UPOWER] * 128)
        var vy = planeUp(u[Self.UANGLE] + u[Self.UPOWER] * 128)
        for i in stride(from: 0, to: 26, by: 1) {
          vy += 14
          x += vx
          y += vy
          if (i % 3 == 2 && y > 2200) { rect(div(x, 100) - 1, div(y, 100) - 1, 3, 3, i < 14 ? 0xb5552b : 0xe8b48a); }
        }
        pic(Self.PLANEART, 14, 105, 2, false)
        box(52, 160, 88, 17, Self.CARD, Self.INK)
        text("↑↓ 각도 " + str(u[Self.UANGLE]) + "도", 96, 164, Self.INK, 1, 0)
        box(180, 160, 88, 17, Self.CARD, Self.INK)
        rect(181, 161, div(u[Self.UPOWER] * 86, 100), 15, 0xffe08a)
        text("←→ 힘 " + str(u[Self.UPOWER]), 224, 164, Self.INK, 1, 0)
        pickBar(Self.THROW - (now - turn * Self.FLIGHTS), Self.THROW, 50)
      }
      pet(me, at >= Self.THROW && at < Self.THROW + 20 ? 3 : 0, 22, 147, 2, true)
      text(str(turn + 1) + "/" + str(Self.THROWS), 8, 24, Self.INK, 0, 0)
    }
    /** 포스터 한 장. 내 것은 그대로, 상대 것은 절반 크기입니다. */
    func posterSheet(_ p: Int, _ left: Int, _ top: Int, _ half: Int) {
      let wide = div(200, half)
      let tall = div(140, half)
      box(left - 2, top - 2, wide + 4, tall + 4, Self.WHITE, Self.INK)
      rect(left + div(10, half), top + div(8, half), div(180, half), div(16, half), 0xf7c9a9)
      rect(left + div(30, half), top + div(36, half), div(60, half), div(70, half), 0xd9ecf6)
      rect(left + div(108, half), top + div(36, half), div(62, half), div(44, half), 0xe3efd9)
      rect(left + div(108, half), top + div(90, half), div(62, half), div(6, half), 0xe4dccb)
      rect(left + div(108, half), top + div(102, half), div(44, half), div(6, half), 0xe4dccb)
      rect(left + div(10, half), top + div(118, half), div(180, half), div(14, half), 0xeadff5)
      let size = half == 1 ? 7 : 4
      for i in stride(from: 0, to: s[Self.STRIPS + p], by: 1) {
        let v = s[Self.STRIP + p * Self.MARKS + i]
        rect(left + div(v % 256, half) - div(size, 2), top + div(div(v, 256), half) - div(size, 2), size, size, p == me ? 0xffe28a : 0xb9dcf0)
      }
      for i in stride(from: 0, to: Self.STEM + Self.TWIG, by: 1) {
        let x = left + div(s[Self.TEAR + i * 2], half)
        let y = top + div(s[Self.TEAR + i * 2 + 1], half)
        let mended = (s[Self.COVER + i] & (p + 1)) != 0
        // 찢어진 가장자리는 들쭉날쭉합니다.
        if (mended) { rect(x, y, div(2, half), div(2, half), p == me ? 0xc9962e : 0x5f9bc9); } else if (half == 1) { rect(x - 1, y - 1 + i % 2, 4, 3, 0x5c4636); rect(x + i % 3 - 1, y - 2 + i % 2 * 4, 2, 1, 0xb8a48c); } else { rect(x, y, 2, 1, 0x5c4636); }
      }
      for i in stride(from: 0, to: Self.WORDS, by: 1) {
        let w = Self.WORD + i * 3
        let x = left + div(s[w], half)
        let y = top + div(s[w + 1], half)
        let hidden = (s[w + 2] & (p + 1)) != 0
        if (half == 1) {
          if (hidden) { box(x - 7, y - 7, 14, 14, 0xf5c6bf, Self.REDC); }
          text(Self.LETTERS[i], x, y - 6, hidden ? Self.REDC : Self.INK, 1, 0)
        } else { rect(x - 2, y - 2, 4, 4, hidden ? Self.REDC : 0x9a8b78); }
      }
      let tx = left + div(div(glide(Self.TX + p), half), 100)
      let ty = top + div(div(glide(Self.TY + p), half), 100)
      if (half == 1) {
        let stick = held(p, Self.SPACE) && s[Self.TAPE + p] > 0
        pic(Self.TAPEART, tx + 3, ty - 17, 1, false)
        line(tx, ty, tx + 6, ty - 8, 1, Self.INK)
        box(tx - 3, ty - 3, 7, 7, stick ? Self.GOLD : Self.WHITE, stick ? 0xb5552b : Self.INK)
        rect(tx, ty, 1, 1, Self.REDC)
      } else { box(tx - 2, ty - 2, 5, 5, Self.THEIRS, Self.INK); }
    }
    func posterDraw() {
      rect(0, 21, Self.W, 159, 0xcdb99a)
      let them = 1 - me
      posterSheet(me, 8, 26, 1)
      posterSheet(them, 214, 40, 2)
      text("상대 " + finalText(them), 264, 116, Self.INK, 1, 0)
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? me : them
        let left = k == 0 ? 6 : 212
        let wide = k == 0 ? 204 : 104
        let y = k == 0 ? 170 : 130
        box(left, y, wide, 8, Self.CARD, Self.INK)
        rect(left + 1, y + 1, div(div(s[Self.TAPE + p], 100) * (wide - 2), div(Self.TAPES, 100)), 6, tint(p))
      }
      text("남은 테이프", 264, 142, Self.INK, 1, 0)
      if (s[Self.HIDDEN + me] > 0) { text("글자 " + str(s[Self.HIDDEN + me]) + "개 가림", 264, 158, Self.REDC, 1, 0); }
    }
    static let LETTERS: [String] = ["우", "리", "반", "공", "부", "친", "구", "들"]
    /** 목도리: 0 민무늬, 1 줄무늬, 2 방울무늬. 색뿐 아니라 무늬로도 구별됩니다. */
    func scarf(_ kind: Int, _ x: Int, _ y: Int, _ scale: Int) {
      let cloth = kind == 0 ? Self.REDC : kind == 1 ? Self.BLUE : Self.GREEN
      rect(x - 6 * scale, y, 12 * scale, 2 * scale, cloth)
      rect(x + 2 * scale, y + 2 * scale, 3 * scale, 3 * scale, cloth)
      for i in stride(from: 0, to: 3, by: 1) {
        if (kind == 1) { rect(x + (i * 4 - 5) * scale, y, scale, 2 * scale, Self.WHITE); }
        if (kind == 2) { rect(x + (i * 4 - 5) * scale, y + scale * (i % 2), scale, scale, Self.GOLD); }
      }
    }
    func rollDraw(_ now: Int) {
      let turn = min(Self.ROLLS - 1, div(tick, Self.ROLL))
      let at = tick - turn * Self.ROLL
      let want = s[Self.CLASS + turn]
      let many = rollCrowd(turn)
      let showing = at > Self.CALL
      rect(0, 21, Self.W, 159, 0xe4ecd2)
      for i in stride(from: 0, to: 40, by: 1) { rect((i * 83 + 11) % 316, 58 + (i * 47) % 118, 4, 1, 0xcfdcb6); }
      // 아래쪽 펫이 앞에 옵니다.
      var line2 = zeros(Self.FLOCK)
      for i in stride(from: 0, to: many, by: 1) {
        var k = i
        while (k > 0 && s[Self.CROWD + line2[k - 1] * 5 + 1] > s[Self.CROWD + i * 5 + 1]) { line2[k] = line2[k - 1]; k -= 1; }
        line2[k] = i
      }
      for pass in stride(from: 0, to: 2, by: 1) {
        if (pass == 1 && showing) {
          // 정답이 아닌 펫은 흐려지고 정답인 펫만 또렷이 남습니다.
          for y in stride(from: 21, to: Self.H, by: 1) {
            for x in stride(from: y % 2, to: Self.W, by: 1) {
              if ((x + y) % 2 == 0) { px[y * Self.W + x] = 0xe4ecd2; }
            }
          }
        }
        var n = 0
        for k in stride(from: 0, to: many, by: 1) {
          let i = line2[k]
          let o = Self.CROWD + i * 5
          let right = s[o + 4] == want
          if (pass == (showing && right ? 1 : 0)) {
            let x = div(glide(o), 100)
            let y = div(glide(o + 1), 100)
            rect(x - 10, y - 1, 20, 2, 0xc3d1a8)
            pet(i % 2, showing ? (right ? 3 : 0) : 1 + div(tick + i * 3, 5) % 2, x, y, 2, s[o + 2] > 0)
            scarf(s[o + 4], x, y - 9, 2)
            if (showing && right) {
              n += 1
              if (at - Self.CALL > n * 7) { box(x - 9, y - 46, 18, 16, Self.GOLD, Self.INK); text(str(n), x, y - 44, Self.INK, 1, 1); }
            }
          }
        }
      }
      box(4, 23, 116, 29, Self.CARD, Self.INK)
      scarf(want, 24, 32, 3)
      text("이 목도리만", 80, 26, Self.INK, 1, 0)
      text("세어 보세요!", 80, 38, Self.INK, 1, 0)
      let sent = u[Self.USENT] > 0
      box(126, 23, 112, 22, sent || showing ? Self.CARD : Self.GOLD, Self.INK)
      text(showing ? "정답 " + str(s[Self.RIGHTS + turn]) + "마리" : str(u[Self.UCOUNT]) + "마리" + (sent ? " 결정!" : ""), 182, 28, showing ? Self.REDC : Self.INK, 1, 1)
      text(str(turn + 1) + "/" + str(Self.ROLLS), 312, 25, Self.INK, 2, 0)
      if (showing) {
        box(60, 156, 200, 20, Self.CARD, Self.INK)
        text("나 " + str(s[Self.COUNTED + me]) + rollGain(me, turn) + " · 상대 " + str(s[Self.COUNTED + 1 - me]) + rollGain(1 - me, turn), 160, 160, Self.INK, 1, 1)
      } else {
        box(126, 46, 112, 6, Self.CARD, Self.INK)
        let left = Self.CALL - (now - turn * Self.ROLL)
        rect(127, 47, div(clamp(left, 0, Self.CALL) * 110, Self.CALL), 4, left < 90 ? Self.REDC : Self.GOLD)
      }
    }
    @discardableResult func rollGain(_ p: Int, _ turn: Int) -> String {
      let off = abs(s[Self.COUNTED + p] - s[Self.RIGHTS + turn])
      return off == 0 ? "(+2)" : off == 1 ? "(+1)" : "(0)"
    }

    // ---- 종목 그림 ------------------------------------------------------------------------------------------------
    /** 목록에 쓰는 48 × 30칸 그림을 px의 왼쪽 위에 그립니다. */
    /** 채운 동그라미. */
    func disc(_ x: Int, _ y: Int, _ r: Int, _ c: Int) {
      for j in stride(from: -r, through: r, by: 1) {
        let w = isqrt(r * r - j * j + r)
        rect(x - w, y + j, w * 2 + 1, 1, c)
      }
    }
    /** 위에서 본 네모 지우개. half는 반쪽 크기, 띠 색으로 주인을 압니다. */
    func rubber(_ x: Int, _ y: Int, _ half: Int, _ band: Int) {
      if (half < 2) { return; }
      rect(x - half + 1, y - half, half * 2 - 2, half * 2, Self.INK)
      rect(x - half, y - half + 1, half * 2, half * 2 - 2, Self.INK)
      rect(x - half + 1, y - half + 1, half * 2 - 2, half * 2 - 2, Self.WHITE)
      rect(x - half + 1, y - div(half, 2), half * 2 - 2, half + 1, band)
      rect(x - half + 1, y + half - 2, half * 2 - 2, 1, 0xd8cdb8)
    }
    func rubberDraw() {
      rect(0, 21, Self.W, 159, 0xd9c7a6)
      for i in stride(from: 0, to: 8, by: 1) { rect(0, 40 + i * 20, Self.W, 1, 0xcbb791); }
      rect(38, 41, 246, 136, 0xb59d73)
      box(37, 34, 246, 140, 0xdfae72, Self.INK)
      rect(38, 35, 244, 2, 0xeec690)
      for i in stride(from: 0, to: 6, by: 1) { rect(38, 55 + i * 21, 244, 1, 0xd3a065); }
      rect(159, 37, 2, 134, 0xd3a065)
      let turn = s[Self.ETURN]
      let aiming = s[Self.EMOVE] == 0 && s[Self.OVER] == 0
      for i in stride(from: 0, to: 2, by: 1) {
        let x = Self.MUGX[s[Self.ELAY] * 2 + i]
        let y = Self.MUGY[s[Self.ELAY] * 2 + i]
        if (x > 0) {
          disc(x + 1, y + 2, 10, 0xb98a52)
          disc(x, y, 10, Self.INK)
          disc(x, y, 9, 0xe9f1f4)
          disc(x, y, 6, 0x7b5138)
          rect(x - 3, y - 4, 4, 1, 0xa57a5c)
        }
      }
      // 겨누는 선: 내 것은 늘 보이고, 상대 것은 상대 차례에만 보입니다.
      for p in stride(from: 0, to: 2, by: 1) {
        let k = p * Self.RUBS + s[Self.EPICK + p]
        if (s[Self.EOUT + k] == 0 && s[Self.OVER] == 0 && (p == me || turn == p && aiming)) {
          let x = div(s[Self.EX + k], 100)
          let y = div(s[Self.EY + k], 100)
          let now = turn == p && aiming
          for i in stride(from: 0, to: 6, by: 1) {
            let far = 13 + i * 6
            rect(x + div(far * sideways(s[Self.EAIM + p]), 1000) - 1, y + div(far * downward(s[Self.EAIM + p]), 1000) - 1, 3, 3, now ? p == me ? Self.REDC : Self.BLUE : 0xbf8f58)
          }
          if (now) { disc(x, y, 11, p == me ? Self.REDC : Self.BLUE); disc(x, y, 10, 0xf3cf9c); }
        }
      }
      for k in stride(from: 0, to: Self.RUBS * 2, by: 1) {
        let p = div(k, Self.RUBS)
        let gone = s[Self.EOUT + k]
        if (gone < 14) { rubber(div(glide(Self.EX + k), 100), div(glide(Self.EY + k), 100) + div(gone, 2), 8 - div(gone, 2), tint(p)); }
      }
      if (s[Self.EHIT + 2] > 0 && tick - s[Self.EHIT + 2] < 6) {
        let x = div(s[Self.EHIT], 100)
        let y = div(s[Self.EHIT + 1], 100)
        let r = 4 + tick - s[Self.EHIT + 2]
        line(x - r, y, x - r + 3, y, 1, Self.WHITE)
        line(x + r - 3, y, x + r, y, 1, Self.WHITE)
        line(x, y - r, x, y - r + 3, 1, Self.WHITE)
        line(x, y + r - 3, x, y + r, 1, Self.WHITE)
      }
      // 양옆에는 펫과 따먹은 지우개.
      for p in stride(from: 0, to: 2, by: 1) {
        let x = p == 0 ? 18 : Self.W - 18
        pet(p, s[Self.OVER] == p + 1 ? 3 : 0, x, 172, 2, p == 0)
        for i in stride(from: 0, to: Self.RUBS, by: 1) {
          box(x - 9, 113 - i * 21, 18, 18, 0xcbb791, 0xb59d73)
          if (i < s[p]) { rubber(x, 122 - i * 21, 8, tint(1 - p)); }
        }
      }
      if (aiming) {
        let x = turn == 0 ? 38 : 182
        rect(x, 26, div(100 * s[Self.ECLOCK], Self.FLICK), 4, s[Self.ECLOCK] < 75 ? Self.REDC : tint(turn))
        text(turn == me ? "내 차례" : "상대 차례", turn == 0 ? 150 : 170, 22, Self.INK, turn == 0 ? 0 : 2, 0)
        if (s[Self.ECHARGE] > 0) {
          let k = turn * Self.RUBS + s[Self.EPICK + turn]
          let g = gauge(s[Self.ECHARGE])
          let y = div(s[Self.EY + k], 100)
          let bar = div(s[Self.EX + k], 100) - 17
          box(bar, y > 60 ? y - 23 : y + 15, 34, 8, Self.CARD, Self.INK)
          let fill = div(g * 32, 100) // 둘째 사람 화면은 뒤집히므로 늘 왼쪽부터 차게 합니다
          rect(me == 1 ? bar + 33 - fill : bar + 1, (y > 60 ? y - 23 : y + 15) + 1, fill, 6, g > 80 ? Self.REDC : g > 45 ? 0xe8913a : Self.GREEN)
        }
      }
    }

    static let BOOKC: [Int] = [0xfbf1dc, 0x6fb7dd, 0xf2c23e, 0x9a7cc0, 0x5fa566, 0xd9605a, 0x4a72b8, 0xe58a35, 0xb3a796]
    /** 책등 한 칸. */
    func spine(_ x: Int, _ y: Int, _ c: Int) {
      let dark = (c >> 17 & 127) * 65536 + (c >> 9 & 127) * 256 + (c >> 1 & 127)
      rect(x, y, 8, 8, dark)
      rect(x, y, 7, 7, c)
      rect(x + 1, y + 1, 5, 1, Self.WHITE)
      rect(x + 1, y + 4, 5, 1, dark)
    }
    func booksPiece(_ kind: Int, _ turn: Int, _ x: Int, _ y: Int, _ c: Int, _ ghost: Bool) {
      for i in stride(from: 0, to: 4, by: 1) {
        let cell = bookCell(kind, turn, i)
        let cx = x + cell % 4 * 8
        let cy = y + div(cell, 4) * 8
        if (cy >= 25) {
          if (ghost) { rect(cx, cy, 7, 7, c); rect(cx + 1, cy + 1, 5, 5, Self.BOOKC[0]); } else { spine(cx, cy, c); }
        }
      }
    }
    @discardableResult func booksComing(_ p: Int) -> Int {
      var come = 0
      for i in stride(from: 0, to: 8, by: 1) { come += s[Self.BKQUEUE + p * 8 + i]; }
      return come
    }
    func booksShelf(_ p: Int, _ left: Int) {
      let top = 27
      let shaken = s[Self.BKROSE + p] > 0 && tick - s[Self.BKROSE + p] < 5 ? tick % 2 : 0
      box(left - 5, top - 4, 90, 153, Self.DARKWOOD, Self.INK)
      rect(left - 4, top - 3, 88, 1, Self.WOOD)
      rect(left - 1, top - 1, 82, 146, Self.INK)
      rect(left, top, 80, 144, Self.BOOKC[0])
      for y in stride(from: 0, to: 18, by: 1) { rect(left, top + y * 8 + 7, 80, 1, 0xeee0c2); }
      for y in stride(from: 2, to: Self.SHELFH, by: 1) {
        let bright = s[Self.BKFLASH + p] > 0 && booksRowFull(p, y)
        for x in stride(from: 0, to: Self.SHELFW, by: 1) {
          let c = s[Self.BKGRID + (p * Self.SHELFH + y) * Self.SHELFW + x]
          if (c > 0) { spine(left + x * 8, top + (y - 2) * 8 - shaken, bright && s[Self.BKFLASH + p] % 4 < 2 ? Self.WHITE : Self.BOOKC[c]); }
        }
      }
      if (s[Self.BKFLASH + p] == 0 && s[Self.BKFULL + p] == 0) {
        let x = left + s[Self.BKX + p] * 8
        if (p == me) { booksPiece(s[Self.BKKIND + p], s[Self.BKTURN + p], x, top + (booksFloor(p) - 2) * 8, 0xb9a88c, true); }
        booksPiece(s[Self.BKKIND + p], s[Self.BKTURN + p], x, top + (s[Self.BKY + p] - 2) * 8, Self.BOOKC[s[Self.BKKIND + p] + 1], false)
      }
      if (s[Self.BKFULL + p] > 0) { box(left - 4, 84, 88, 20, Self.REDC, Self.INK); text("책장이 넘쳤어요", left + 40, 88, Self.WHITE, 1, 0); }
      // 곧 올라올 줄: 책장 안쪽 기둥에 붉은 눈금으로 쌓입니다.
      let come = booksComing(p)
      let post = p == me ? left + 87 : left - 12
      box(post, top + 72, 6, 74, 0xe4d3b3, Self.INK)
      for i in stride(from: 0, to: min(come, 9), by: 1) { rect(post + 1, top + 138 - i * 8, 4, 7, Self.REDC); }
    }
    func booksDraw() {
      rect(0, 21, Self.W, 159, 0xe9dcc3)
      for i in stride(from: 0, to: 16, by: 1) { rect(i * 20 + 10, 21, 1, 159, 0xdfcfb1); }
      booksShelf(me, 12)
      booksShelf(1 - me, 228)
      text("다음", 124, 24, Self.INK, 1, 0)
      text("다음", 196, 24, Self.INK, 1, 0)
      for p in stride(from: 0, to: 2, by: 1) {
        let x = p == me ? 108 : 180
        box(x, 37, 32, p == me ? 62 : 24, Self.CARD, Self.INK)
        for i in stride(from: 0, to: (p == me ? 3 : 1), by: 1) {
          let kind = s[Self.BKBAG + (s[Self.BKNEXT + p] + i) % Self.BKBAGS]
          for k in stride(from: 0, to: 4, by: 1) {
            rect(x + 16 + Self.BOOKS[kind * 8 + k * 2] * 6 - Self.BOOKSIZE[kind] * 3, 42 + i * 19 + Self.BOOKS[kind * 8 + k * 2 + 1] * 6, 5, 5, Self.BOOKC[kind + 1])
          }
        }
        pet(p, s[Self.BKFLASH + p] > 0 || s[Self.OVER] == p + 1 ? 3 : 0, p == me ? 134 : 186, 172, 2, p == me)
        if (s[Self.BKSENT + p] > 0 && tick - s[Self.BKSENT + 2 + p] < 45) {
          box(p == me ? 109 : 175, 102, 36, 15, p == me ? Self.GOLD : Self.THEIRS, Self.INK)
          text("+" + str(s[Self.BKSENT + p]) + "줄", p == me ? 127 : 193, 104, Self.INK, 1, 0)
        }
      }
      let come = booksComing(me)
      if (come > 0 && s[Self.OVER] == 0) {
        box(112, 122, 96, 16, Self.REDC, Self.INK)
        text("곧 " + str(come) + "줄 올라와요", 160, 125, Self.WHITE, 1, 0)
      }
    }
    func icon(_ which: Int) {
      clear(Self.PAPER)
      let g = category(which)
      rect(0, 0, 48, 30, g == 0 ? 0xfbdcc4 : g == 1 ? 0xd7ebd3 : g == 2 ? 0xe5dcf3 : 0xd3e6f5)
      if (which == 0) { pic(Self.NOTEART, 6, 4, 2, false); pic(Self.NOTEART, 26, 13, 2, true); }
      if (which == 1) { pic(Self.BALLART, 4, 4, 2, false); box(30, 10, 5, 20, Self.REDC, Self.INK); }
      if (which == 2) { pic(Self.MAGNETART, 2, 5, 1, false); pic(Self.MAGNETART, 32, 5, 1, false); pic(Self.CASEART, 14, 15, 1, false); }
      if (which == 3) { pic(Self.CROWNART, 13, 7, 2, false); }
      if (which == 4) { pic(Self.CASEART, 4, 17, 1, false); box(32, 0, 8, 17, 0xa9d3ee, Self.INK); rect(0, 28, 48, 2, Self.INK); }
      if (which == 5) { rect(0, 0, 48, 30, Self.CHALK); line(4, 6, 24, 6, 3, Self.MINE); line(24, 6, 24, 22, 3, Self.MINE); line(44, 14, 32, 14, 3, Self.THEIRS); line(32, 14, 32, 26, 3, Self.THEIRS); }
      if (which == 6) { box(4, 6, 24, 5, Self.BLUE, Self.INK); box(22, 15, 22, 5, 0xe8c88f, Self.INK); box(6, 24, 20, 5, Self.BLUE, Self.INK); }
      if (which == 7) { line(24, 0, 16, 12, 1, Self.INK); box(11, 11, 10, 6, Self.REDC, Self.INK); pic(Self.FISHART, 28, 15, 1, true); pic(Self.CLAMPART, 6, 19, 1, false); }
      if (which == 8) { rect(4, 4, 18, 14, 0xffd970); rect(28, 12, 16, 14, 0xa9d3ee); line(22, 10, 27, 10, 2, 0xe8913a); line(27, 10, 27, 4, 2, 0xe8913a); }
      if (which == 9) {
        rect(0, 27, 48, 3, Self.DARKWOOD)
        for i in stride(from: 0, to: 6, by: 1) {
          if (i != 3) { spine(i * 8, 19, Self.BOOKC[1 + i]); }
        }
        spine(24, 3, Self.BOOKC[2])
        spine(24, 11, Self.BOOKC[2])
        spine(16, 3, Self.BOOKC[2])
        spine(8, 11, Self.BOOKC[6])
      }
      if (which == 10) { pic(Self.TEACHFRONT, 2, 3, 1, false); pic(Self.COMICART, 26, 14, 1, false); }
      if (which == 11) { pic(Self.BROOMART, 2, 5, 2, false); pic(Self.DUSTART, 27, 6, 1, false); pic(Self.DUSTART, 30, 18, 1, true); }
      if (which == 12) { thing(0, 4, 3, 1); thing(3, 20, 14, 1); thing(6, 33, 4, 1); }
      if (which == 13) { pic(Self.PLANEART, 6, 4, 2, false); box(30, 25, 14, 4, Self.REDC, Self.INK); }
      if (which == 14) { box(9, 2, 30, 26, Self.WHITE, Self.INK); line(12, 8, 24, 20, 2, 0x5c4636); line(24, 20, 36, 10, 2, 0x5c4636); line(12, 8, 22, 18, 4, 0xffe28a); pic(Self.TAPEART, 24, 6, 1, false); }
      if (which == 15) { box(2, 2, 21, 13, Self.GOLD, Self.INK); box(25, 15, 21, 13, Self.GOLD, Self.INK); scarf(1, 12, 5, 1); scarf(1, 35, 18, 1); scarf(0, 35, 5, 1); scarf(2, 12, 18, 1); }
      if (which == 16) { rect(0, 25, 48, 5, Self.WOOD); rect(0, 25, 48, 1, Self.INK); rubber(12, 17, 8, Self.MINE); rubber(34, 12, 8, Self.THEIRS); line(21, 15, 25, 14, 1, Self.INK); line(21, 19, 24, 20, 1, Self.INK); }
    }
    /** 그림이 두 플랫폼에서 같은지 견주는 값. */
    @discardableResult func inkDigest() -> Int {
      var h = 7
      for i in stride(from: 0, to: Self.W * Self.DEEP, by: 1) { h = (h * 31 + px[i]) % 1000003; }
      return h
    }

    // ---- 두 기기 잇기 ---------------------------------------------------------------------------------------------
    // 서버의 duels/<대결>을 그대로 옮겨 담은 뒤, 그 내용만으로 지금 장면과 보낼 것을 정합니다. 그래서 앱을 다시 켜도 이어집니다.
    //   now                      지금 구간 번호 n
    //   seg/s<n>                 구간: k 몇 번째 경기, tick 이어 갈 틱, by 기다린 사람(1/2), at 멈춘 때, r0·r1 준비한 때
    //   in/s<n>/p<사람>/i<번호>   입력: 틱 + 4096 × 값
    //   beat/p<사람>              살아 있음: at, seg, tick 여기까지는 입력을 다 보냈음, n 그 구간에서 보낸 입력 수
    //   lock/m<k>/t<차례>/p<사람>  비공개 답을 냈다는 표시. 답은 duelSecrets에 있고 내 답을 낸 뒤에만 읽힙니다
    //   out/m<k>/p<사람>          경기 결과 × 확인값. 둘이 같아야 인정합니다
    //   final                    w 이긴 사람(0 보류), why 까닭, a·b 이긴 판 수
    // 두 사람이 준비하면 3초 뒤 시작합니다. 상대가 3초 넘게 조용하면 새 구간을 만들어 마지막으로 확인한 틱에서 멈추고 30초를 기다립니다.
    // 시각은 모두 대결을 만든 때부터 잰 밀리초(서버 시계)입니다.
    static let KINDS: [String] = ["now", "seg", "in", "beat", "out", "lock", "final", "accept"]
    static let FIELDS: [String] = ["k", "tick", "by", "at", "r0", "r1", "seg", "n", "w", "why", "a", "b", "v", "dev"]
    static let FK: Int = 0
    static let FTICK: Int = 1
    static let FBY: Int = 2
    static let FAT: Int = 3
    static let FREADY: Int = 4
    static let FSEG: Int = 6
    static let FCOUNT: Int = 7
    static let FW: Int = 8
    static let FWHY: Int = 9
    static let FWINSA: Int = 10
    static let PLAYED: Int = 1
    static let QUIT: Int = 2
    static let GONE: Int = 3
    static let CANCEL: Int = 4
    static let CLASH: Int = 5
    static let BOTHGONE: Int = 6
    static let STAMP: String = "{\".sv\":\"timestamp\"}"
    static let PLUSONE: String = "{\".sv\":{\"increment\":1}}"
    static let COUNTDOWN: Int = 3000
    static let SILENT: Int = 3000
    static let WAIT: Int = 30000
    static let LAG: Int = 3
    static let SEGS: Int = 300
    static let MATCHES: Int = 64
    static let LOGS: Int = 9000
    static let RESULT: Int = 3500// 판 결과를 보여 주는 시간. 그다음은 다음 종목의 조작법입니다
    static let READYBY: Int = 25000// 결과 뒤 이만큼 지나면 저절로 준비합니다(조작법 세 단계를 한 번 다 볼 수 있는 시간)

    var duelId: String = ""
    var hostId: String = ""
    var guestId: String = ""
    var best: Int = 1
    var order: [Int] = []
    var seriesSeed: Int = 1
    var accepted: Bool = false
    var nowSeg: Int = 0
    var sg: [Int] = []
    var bt: [Int] = []
    var ot: [Int] = []
    var lk: [Int] = []
    var fn: [Int] = []
    var logCount: Int = 0
    var logSeg: [Int] = []
    var logSide: [Int] = []
    var logSeq: [Int] = []
    var logTick: [Int] = []
    var logValue: [Int] = []
    var logSeen: Int = 0
    var loaded: Int = -1
    var loadedSeg: Int = -1
    var answers: [Int] = []
    var sealSent: [Int] = []
    var mySeq: Int = 0
    var mark: Int = 0
    var pendSeq: [Int] = []
    var pendTick: [Int] = []
    var pendValue: [Int] = []
    var pendState: [Int] = []// 0 보낼 것, 1 보내는 중, 2 서버가 받음, 3 버림
    var pendCount: Int = 0
    var settledCount: Int = 0
    var clash: Bool = false
    var wantReady: Bool = false
    var wantQuit: Bool = false
    var settledAt: Int = 0
    var beatAt: Int = 0
    var overBeat: Bool = false
    var heardAt: Int = 0
    var asked: Int = 0
    var askedWhat: Int = 0
    var message: Int = 0
    var messageKind: [Int] = []
    var messageFrom: [Int] = []
    var messageTo: [Int] = []
    var flying: Int = 0
    var body: String = ""

    func linkStart(_ id: String, _ host: String, _ guest: String, _ side: Int, _ rounds: Int, _ games: [Int], _ seed: Int) {
      duelId = id
      hostId = host
      guestId = guest
      best = rounds
      order = games
      seriesSeed = seed
      me = side
      loaded = -1
      loadedSeg = -1
      wantReady = false
      wantQuit = false
      message = 0
      messageKind = zeros(64)
      messageFrom = zeros(64)
      messageTo = zeros(64)
      flying = 0
      heardAt = 0
      beatAt = 0
      asked = 0
      askedWhat = 0
      answers = zeros(64)
      sealSent = zeros(64)
      pendCount = 0
      linkClear()
    }
    /** 서버가 전체 내용을 다시 보내기 직전에 부릅니다. */
    func linkClear() {
      accepted = false
      nowSeg = 0
      sg = zeros(Self.SEGS * 8)
      bt = zeros(16)
      ot = zeros(Self.MATCHES * 2)
      lk = zeros(Self.MATCHES * 64)
      fn = zeros(16)
      logCount = 0
      logSeen = 0
      if (logSeg.count == 0) {
        logSeg = zeros(Self.LOGS)
        logSide = zeros(Self.LOGS)
        logSeq = zeros(Self.LOGS)
        logTick = zeros(Self.LOGS)
        logValue = zeros(Self.LOGS)
      }
      settledCount = 0
      clash = false
      loadedSeg = -1
    }
    /** 서버의 값 하나. 경로의 이름은 KINDS·FIELDS의 번호로, s3·p0 같은 이름은 뒤의 수로 바꿔 넣습니다. */
    func put(_ kind: Int, _ a: Int, _ b: Int, _ c: Int, _ value: Int, _ at: Int) {
      if (kind == 0) { nowSeg = min(Self.SEGS - 2, value); }
      if (kind == 1 && a < Self.SEGS && b < 8) { sg[a * 8 + b] = value; }
      if (kind == 2 && b < 2) { logInput(a, b, c, value, at); }
      if (kind == 3 && a < 2 && b < 8) { bt[a * 8 + b] = value; }
      if (kind == 4 && a < Self.MATCHES && b < 2) { ot[a * 2 + b] = value + 1; }
      if (kind == 5 && a < Self.MATCHES && b < 32 && c < 2) { lk[a * 64 + b * 2 + c] = 1; }
      if (kind == 6 && a < 16) { fn[a] = value; }
      if (kind == 7) { accepted = true; }
    }
    @discardableResult func doubled(_ list: [Int]) -> [Int] {
      var more = zeros(list.count * 2)
      for i in stride(from: 0, to: list.count, by: 1) { more[i] = list[i]; }
      return more
    }
    func logInput(_ segment: Int, _ side: Int, _ seq: Int, _ value: Int, _ at: Int) {
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeq[i] == seq && logSide[i] == side && logSeg[i] == segment) { return; }
      }
      // 2분 경기를 여러 판 하면 처음 잡은 칸을 넘을 수 있습니다. 하나라도 버리면 두 화면이 갈라지므로 늘립니다.
      if (logCount >= logSeg.count) {
        logSeg = doubled(logSeg)
        logSide = doubled(logSide)
        logSeq = doubled(logSeq)
        logTick = doubled(logTick)
        logValue = doubled(logValue)
      }
      logSeg[logCount] = segment
      logSide[logCount] = side
      logSeq[logCount] = seq
      logTick[logCount] = at
      logValue[logCount] = value
      logCount += 1
    }
    /** 상대의 비공개 답을 읽어 왔을 때. */
    func reveal(_ match: Int, _ turn: Int, _ side: Int, _ value: Int) {
      if (match != loaded || turn >= 32) { return; }
      answers[turn * 2 + side] = value + 1
      unseal(side, turn, value)
    }
    /** 지금 읽어 와야 할 비공개 답: 차례 × 2 + 사람 + 1, 없으면 0. */
    @discardableResult func wanted() -> Int {
      if (loaded < 0) { return 0; }
      for t in stride(from: 0, to: 16, by: 1) {
        let at = loaded * 64 + t * 2
        if (lk[at + me] == 1 && answers[t * 2 + me] == 0) { return t * 2 + me + 1; }
        if (lk[at + me] == 1 && lk[at + 1 - me] == 1 && answers[t * 2 + 1 - me] == 0) { return t * 2 + 2 - me; }
      }
      return 0
    }

    // ---- 지금 장면 ------------------------------------------------------------------------------------------------
    @discardableResult func done() -> Bool { return fn[Self.FWHY] != 0; }
    @discardableResult func readyOf(_ side: Int) -> Int { return sg[nowSeg * 8 + Self.FREADY + side]; }
    /** 이 구간이 시작하는 때. 아직 둘 다 준비하지 않았으면 0입니다. */
    @discardableResult func startsAt() -> Int { return readyOf(0) > 0 && readyOf(1) > 0 ? max(readyOf(0), readyOf(1)) + Self.COUNTDOWN : 0; }
    /** 첫 카운트다운이 시작됐는지. 여기서부터 공부 시계를 멈추고, 나가면 기권입니다. */
    @discardableResult func begun() -> Bool { return nowSeg > 0 || startsAt() > 0; }
    @discardableResult func between() -> Bool { return settledCount > loaded; }
    /** 서버에서 받은 것을 정리합니다. 값이 바뀔 때마다 부릅니다. */
    func refresh(_ now: Int) {
      let match = sg[nowSeg * 8 + Self.FK]
      var results = zeros(Self.MATCHES)
      var n = 0
      clash = false
      while (n < Self.MATCHES && !clash && ot[n * 2] != 0 && ot[n * 2 + 1] != 0) {
        if (ot[n * 2] == ot[n * 2 + 1]) { results[n] = (ot[n * 2] - 1) % 4; n += 1; } else { clash = true; }
      }
      if (loaded != match) {
        series(order, best, seriesSeed, results, min(n, match))
        start(playing, matchSeed(seriesSeed, match), me)
        loaded = match
        loadedSeg = -1
        answers = zeros(64)
        sealSent = zeros(64)
        overBeat = false
      }
      // 준비는 판마다 새로 받습니다. 남겨 두면 결과도 조작법도 못 본 채 다음 판이 시작됩니다.
      if (n > settledCount) { settledAt = now; wantReady = false; }
      settledCount = n
      series(order, best, seriesSeed, results, n)
      if (loadedSeg != nowSeg) { enterSegment(); } else if (logSeen < logCount) { takeLog(); }
    }
    /** 새 구간. 서버가 받은 입력만으로 멈춘 틱까지 다시 계산합니다. */
    func enterSegment() {
      loadedSeg = nowSeg
      pendCount = 0
      pendSeq = zeros(Self.INPUTS)
      pendTick = zeros(Self.INPUTS)
      pendValue = zeros(Self.INPUTS)
      pendState = zeros(Self.INPUTS)
      mySeq = 0
      mark = sg[nowSeg * 8 + Self.FTICK] - 1
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == me) { mySeq = max(mySeq, logSeq[i] + 1); mark = max(mark, logTick[i]); }
      }
      overBeat = false
      rebuild()
      var turns = 0
      while (turns < 16 && lk[loaded * 64 + turns * 2 + me] == 1) { turns += 1; }
      if (nowSeg > 0 || logCount > 0) { uiResume(sg[nowSeg * 8 + Self.FTICK] - 1, max(turns, sealedTurns)); }
    }
    /** 이 입력이 살아 있는지: 같은 경기의 구간이고, 다음 구간이 잘라 낸 틱보다 앞이어야 합니다. */
    @discardableResult func alive(_ segment: Int, _ at: Int) -> Bool {
      if (sg[segment * 8 + Self.FK] != loaded || at < sg[segment * 8 + Self.FTICK]) { return false; }
      return segment >= nowSeg || at < sg[segment * 8 + 8 + Self.FTICK]
    }
    func rebuild() {
      forget()
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] <= nowSeg && alive(logSeg[i], logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
      }
      logSeen = logCount
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2) { feed(me, pendTick[i], pendValue[i]); }
      }
      for t in stride(from: 0, to: 32, by: 1) {
        if (answers[t * 2] != 0) { unseal(0, t, answers[t * 2] - 1); }
        if (answers[t * 2 + 1] != 0) { unseal(1, t, answers[t * 2 + 1] - 1); }
      }
      rewind(sg[nowSeg * 8 + Self.FTICK])
    }
    func takeLog() {
      while (logSeen < logCount) {
        let i = logSeen
        logSeen += 1
        if (logSeg[i] == nowSeg) {
          var mine = false
          if (logSide[i] == me) {
            for k in stride(from: 0, to: pendCount, by: 1) {
              if (pendSeq[k] == logSeq[i]) { pendState[k] = 2; mine = true; }
            }
          }
          if (!mine && alive(nowSeg, logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
        }
      }
    }
    /** 지금 틱에서 다음 틱까지 얼마나 왔는지(%). 그림만 매끄럽게 잇습니다. 답을 기다리며 멈춘 동안은 100입니다. */
    @discardableResult func between100(_ ms: Int) -> Int { return tick < duration && s[Self.OVER] == 0 && !waiting() ? max(0, ms) * 3 % 100 : 100; }
    @discardableResult func tickAt(_ now: Int) -> Int {
      let from = startsAt()
      let at = sg[nowSeg * 8 + Self.FTICK]
      return from == 0 || now <= from ? at : at + div(min(130000, now - from) * 3, 100)
    }
    /** 내 신호가 3초 넘게 서버에 닿지 않았는지. */
    @discardableResult func offline(_ now: Int) -> Bool { return begun() && !done() && heardAt > 0 && now - heardAt > Self.SILENT; }
    /** 상대를 기다리는 중인지. */
    @discardableResult func holding() -> Bool { return sg[nowSeg * 8 + Self.FBY] == me + 1 && readyOf(1 - me) == 0; }
    /** 0 수락 대기, 1 준비, 2 카운트다운, 3 경기, 4 결과 확인 중, 5 판 결과, 6 상대 복귀 대기, 7 내 연결 끊김, 8 끝. */
    @discardableResult func phase(_ now: Int) -> Int {
      if (done()) { return 8; }
      if (!accepted) { return 0; }
      if (offline(now)) { return 7; }
      if (holding()) { return 6; }
      if (between()) { return 5; }
      let from = startsAt()
      if (from == 0) { return 1; }
      if (now < from) { return 2; }
      return s[Self.OVER] != 0 ? 4 : 3
    }
    /** 준비하는 동안 조작법을 보여 줄 종목. 보여 줄 때가 아니면 -1입니다. */
    @discardableResult func teaching(_ now: Int) -> Int {
      let what = phase(now)
      if (loaded < 0 || (what != 1 && what != 5) || resulting(now)) { return -1; }
      return playing
    }
    /** 방금 끝난 판의 결과를 보여 줄 때인지. 상대가 먼저 준비해 다음 판으로 넘어갔어도 보여 줍니다. */
    @discardableResult func resulting(_ now: Int) -> Bool { return settledCount > 0 && now - settledAt < Self.RESULT && (phase(now) == 1 || phase(now) == 5); }
    /** 화면을 그릴 때마다 부릅니다. 내 조작을 받아 넣고 지금 틱까지 계산합니다. */
    func advance(_ now: Int) {
      if (loaded < 0) { return; }
      let what = phase(now)
      if (what == 3 || what == 4) {
        let at = tickAt(now)
        uiTick(at)
        for i in stride(from: 0, to: outCount, by: 1) {
          if (outTurn[i] > 0) {
            let t = outTurn[i] - 1
            if (answers[t * 2 + me] == 0 && lk[loaded * 64 + t * 2 + me] == 0) { answers[t * 2 + me] = outValue[i] + 1; unseal(me, t, outValue[i]); }
          } else if (pendCount < Self.INPUTS && s[Self.OVER] == 0) {
            let when = max(at + Self.LAG, mark + 1)
            if (when < duration) {
              pendSeq[pendCount] = mySeq
              pendTick[pendCount] = when
              pendValue[pendCount] = outValue[i]
              pendState[pendCount] = 0
              pendCount += 1
              mySeq += 1
              mark = when
              feed(me, when, outValue[i])
            }
          }
        }
        outCount = 0
        run(min(at, duration))
      } else {
        outCount = 0
      }
    }

    // ---- 보낼 것 --------------------------------------------------------------------------------------------------
    func add(_ path: String, _ value: String) {
      if (body != "") { body += ","; }
      body += "\""
      body += path
      body += "\":"
      body += value
    }
    @discardableResult func here(_ tail: String) -> String { return "duels/" + duelId + "/" + tail; }
    @discardableResult func quoted(_ what: String) -> String { return "\"" + what + "\""; }
    @discardableResult func segment(_ n: Int, _ field: String) -> String { return here("seg/s" + str(n) + "/") + field; }
    @discardableResult func mine(_ field: String) -> String { return field + str(me); }
    @discardableResult func post(_ kind: Int, _ from: Int, _ to: Int) -> String {
      message += 1
      messageKind[message % 64] = kind
      messageFrom[message % 64] = from
      messageTo[message % 64] = to
      flying += 1
      let text = "{" + body + "}"
      body = ""
      return text
    }
    /** 같은 요청을 1.5초 안에 되풀이하지 않습니다. 그 뒤에도 필요하면 다시 보냅니다. */
    @discardableResult func ask(_ what: Int, _ now: Int) -> Bool {
      if (askedWhat == what && now - asked < 1500) { return false; }
      askedWhat = what
      asked = now
      return true
    }
    /** 보낸 것의 답: 1 받음, 0 연결 실패, -1 서버가 거절. at은 보낸 때입니다. */
    func ack(_ id: Int, _ answer: Int, _ at: Int) {
      flying = max(0, flying - 1)
      let slot = id % 64
      if (answer == 1) { heardAt = max(heardAt, at); }
      if (messageKind[slot] == 1) {
        var dropped = false
        for i in stride(from: 0, to: pendCount, by: 1) {
          if (pendSeq[i] >= messageFrom[slot] && pendSeq[i] < messageTo[slot] && pendState[i] == 1) {
            if (answer == 1) { pendState[i] = 2; if (loadedSeg == nowSeg) { logInput(nowSeg, me, pendSeq[i], pendValue[i], pendTick[i]); logSeen = min(logSeen, logCount); } }
            if (answer == 0) { pendState[i] = 0; }
            if (answer < 0) { pendState[i] = 3; dropped = true; }
          }
        }
        // 서버가 받지 않은 입력은 상대에게도 없으므로 내 계산에서도 뺍니다.
        if (dropped) { rebuild(); emit(u[Self.UMASK], 0); }
      }
      if (messageKind[slot] == 2 && answer != 1) { sealSent[messageFrom[slot]] = 0; }
    }
    func finalBody(_ w: Int, _ why: Int) {
      var text = "{\"w\":" + str(w) + ",\"why\":"
      text += str(why) + ",\"at\":" + Self.STAMP
      text += ",\"a\":" + str(winsA)
      text += ",\"b\":" + str(winsB) + "}"
      add(here("final"), text)
      if (w > 0) {
        let won = w == 1 ? hostId : guestId
        let lost = w == 1 ? guestId : hostId
        let a = "duelScores/" + won + "/" + lost
        let b = "duelScores/" + lost + "/" + won
        add(a + "/w", Self.PLUSONE)
        add(a + "/id", quoted(duelId))
        add(b + "/l", Self.PLUSONE)
        add(b + "/id", quoted(duelId))
      }
      for i in stride(from: 0, to: 6, by: 1) { add(here(Self.KINDS[i]), "null"); }
      add("duelSecrets/" + duelId, "null")
    }
    /** 지금 서버에 보낼 것 하나(여러 경로를 한 번에 바꾸는 JSON). 없으면 빈 글입니다. 보낸 뒤 ack(message, …)를 부릅니다. */
    @discardableResult func poll(_ now: Int) -> String {
      if (done() || loaded < 0 || flying > 3) { return ""; }
      body = ""
      let peer = 1 - me
      let at = nowSeg * 8
      if (wantQuit) {
        if (!ask(1, now)) { return ""; }
        if (begun()) { finalBody(peer + 1, Self.QUIT); } else { finalBody(0, Self.CANCEL); }
        return post(3, 0, 0)
      }
      if (!accepted) { return ""; }
      let from = startsAt()
      let over = s[Self.OVER] != 0
      let quietPeer = now - bt[peer * 8 + Self.FAT]
      if (clash) {
        if (ask(2, now)) { finalBody(0, Self.CLASH); return post(3, 0, 0); }
        return ""
      }
      let lost = sg[at + Self.FBY]
      let late = lost > 0 && from == 0 && now - sg[at + Self.FAT] > Self.WAIT + 10000
      if (begun() && (late || (quietPeer > Self.WAIT && now - bt[me * 8 + Self.FAT] > Self.WAIT && (lost == 0 || from > 0)))) {
        // 둘 다 끊겨 누가 먼저 떠났는지 가릴 수 없으면 전적 없이 끝냅니다.
        if (ask(3, now)) { finalBody(0, Self.BOTHGONE); return post(3, 0, 0); }
        return ""
      }
      if (lost == peer + 1 && readyOf(me) == 0) {
        if (now - sg[at + Self.FAT] < Self.WAIT && ask(4, now)) {
          add(segment(nowSeg, mine("r")), Self.STAMP)
          addBeat(now)
          return post(3, 0, 0)
        }
        return ""
      }
      if (holding() && now - sg[at + Self.FAT] > Self.WAIT + 150) {
        if (ask(5, now)) { finalBody(me + 1, Self.GONE); return post(3, 0, 0); }
        return ""
      }
      if (between()) {
        if (playing < 0) {
          // 진 쪽이 결과를 확정합니다. 이긴 쪽은 상대가 사라졌을 때만 기다렸다가 확정합니다.
          let winner = winsA > winsB ? 0 : 1
          if (winner == peer) {
            if (ask(6, now)) { finalBody(winner + 1, Self.PLAYED); return post(3, 0, 0); }
            return ""
          }
        } else if (wantReady || now - settledAt > Self.READYBY) {
          if (ask(7, now)) {
            add(here("now"), str(nowSeg + 1))
            add(segment(nowSeg + 1, "k"), str(loaded + 1))
            add(segment(nowSeg + 1, "tick"), "0")
            add(segment(nowSeg + 1, mine("r")), Self.STAMP)
            addBeat(now)
            return post(3, 0, 0)
          }
          return ""
        }
      } else if (from == 0 && lost == 0 && readyOf(me) == 0 && (wantReady || (loaded > 0 && now - settledAt > Self.READYBY))) {
        if (ask(7, now)) {
          add(segment(nowSeg, mine("r")), Self.STAMP)
          addBeat(now)
          return post(3, 0, 0)
        }
      }
      if (over && !between() && ot[loaded * 2 + me] == 0 && agreed()) {
        if (ask(9, now)) {
          add(here("out/m" + str(loaded) + "/") + mine("p"), str(digest() * 4 + result()))
          addBeat(now)
          return post(3, 0, 0)
        }
      }
      // 상대가 조용하면 상대가 마지막으로 확인해 준 틱에서 멈춥니다. 내 신호는 살아 있어야 합니다.
      let patience = from > 0 && now > from && !over ? Self.SILENT + 400 : 8000
      if (begun() && !holding() && (!between() || playing < 0) && quietPeer > patience && heardAt > 0 && now - heardAt < 2500 && now - max(readyOf(0), readyOf(1)) > patience) {
        if (ask(10, now)) {
          let n = nowSeg + 1
          add(here("now"), str(n))
          add(segment(n, "k"), str(loaded))
          add(segment(n, "tick"), str(bt[peer * 8 + Self.FSEG] == nowSeg ? max(sg[at + Self.FTICK], bt[peer * 8 + Self.FTICK] + 1) : sg[at + Self.FTICK]))
          add(segment(n, "by"), str(me + 1))
          add(segment(n, "at"), Self.STAMP)
          add(segment(n, mine("r")), Self.STAMP)
          return post(3, 0, 0)
        }
      }
      for t in stride(from: 0, to: 16, by: 1) {
        if (answers[t * 2 + me] != 0 && sealSent[t] == 0 && lk[loaded * 64 + t * 2 + me] == 0) {
          sealSent[t] = 1
          let place = "m" + str(loaded) + "/t" + str(t) + "/"
          add("duelSecrets/" + duelId + "/" + place + mine("p"), str(answers[t * 2 + me] - 1))
          add(here("lock/") + place + mine("p"), "true")
          return post(2, t, 0)
        }
      }
      var first = -1
      var last = -1
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] == 0) {
          if (first < 0) { first = pendSeq[i]; }
          last = pendSeq[i]
          pendState[i] = 1
          add(here("in/s" + str(nowSeg) + "/") + mine("p") + "/i" + str(pendSeq[i]), join(pendTick[i], pendValue[i]))
        }
      }
      let pace = from > 0 && !over && !between() ? 1000 : 2000
      let tell = over && !overBeat
      if (first >= 0 || tell || now - beatAt >= pace) {
        if (over) { overBeat = true; }
        addBeat(now)
        return post(1, first, last + 1)
      }
      return ""
    }
    func addBeat(_ now: Int) {
      beatAt = now
      var sent = 0
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == me) { sent += 1; }
      }
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2) { sent += 1; }
      }
      // 앞으로 낼 입력은 모두 이 틱보다 뒤입니다.
      if (phase(now) == 3 || phase(now) == 4) { mark = max(mark, tickAt(now) + Self.LAG - 1); }
      var text = "{\"at\":" + Self.STAMP
      text += ",\"seg\":" + str(nowSeg)
      text += ",\"tick\":" + str(clamp(mark, 0, duration))
      text += ",\"n\":" + str(sent) + "}"
      add(here("beat/") + mine("p"), text)
    }
    /** 끝난 틱까지 두 사람의 입력이 모두 모였는지. */
    @discardableResult func agreed() -> Bool {
      let peer = 1 - me
      if (stale || bt[peer * 8 + Self.FSEG] != nowSeg || bt[peer * 8 + Self.FTICK] < tick - 1) { return false; }
      var got = 0
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == peer) { got += 1; }
      }
      if (got < bt[peer * 8 + Self.FCOUNT]) { return false; }
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2 && pendTick[i] < tick) { return false; }
      }
      return true
    }

    // ---- 신청과 수락 ----------------------------------------------------------------------------------------------
    /** 신청: 대결을 만들고 상대의 방 스트림에 알립니다. */
    @discardableResult func inviteBody(_ room: String, _ device: String) -> String {
      body = ""
      var list = ""
      for i in stride(from: 0, to: best, by: 1) { list += (i > 0 ? "," : "") + str(order[i]); }
      add(here("meta/room"), quoted(room))
      add(here("meta/host"), quoted(hostId))
      add(here("meta/guest"), quoted(guestId))
      add(here("meta/hostDev"), quoted(device))
      add(here("meta/v"), str(Self.RULES))
      add(here("meta/seed"), str(seriesSeed))
      add(here("meta/best"), str(best))
      add(here("meta/order"), quoted(list))
      add(here("meta/at"), Self.STAMP)
      add(here("now"), "0")
      add(segment(0, "k"), "0")
      add(segment(0, "tick"), "0")
      var invite = "{\"from\":" + quoted(hostId)
      invite += ",\"id\":" + quoted(duelId)
      invite += ",\"at\":" + Self.STAMP + "}"
      add("rooms/" + room + "/duelInvites/" + guestId, invite)
      return "{" + body + "}"
    }
    @discardableResult func acceptBody(_ room: String, _ device: String) -> String {
      body = ""
      var text = "{\"dev\":" + quoted(device)
      text += ",\"v\":" + str(Self.RULES)
      text += ",\"at\":" + Self.STAMP + "}"
      add(here("accept"), text)
      add("rooms/" + room + "/duelInvites/" + guestId, "null")
      return "{" + body + "}"
    }
    /** 시작 전에 신청을 거두거나 거절합니다. 기록은 남지 않습니다. */
    @discardableResult func cancelBody(_ room: String) -> String {
      body = ""
      finalBody(0, Self.CANCEL)
      add("rooms/" + room + "/duelInvites/" + guestId, "null")
      return "{" + body + "}"
    }

    // ---- 연습 -----------------------------------------------------------------------------------------------------
    var solo: Bool = false
    var soloMask: Int = 0
    var soloTurn: Int = 0
    func soloStart(_ which: Int, _ seed: Int) {
      start(which, seed, 0)
      solo = true
      botSeed = max(1, seed % 2147483646)
      soloMask = 0
      soloTurn = 0
    }
    /** 연습 한 화면. now는 시작한 때부터의 밀리초이고 앞의 3초는 카운트다운입니다. */
    func soloTick(_ now: Int) {
      if (now < Self.COUNTDOWN) { return; }
      let goal = min(duration, div((now - Self.COUNTDOWN) * 3, 100))
      while (tick < goal && s[Self.OVER] == 0) {
        let at = tick
        uiTick(at)
        for i in stride(from: 0, to: outCount, by: 1) {
          if (outTurn[i] > 0) { unseal(0, outTurn[i] - 1, outValue[i]); } else { feed(0, at, outValue[i]); }
        }
        outCount = 0
        // 연습 상대는 셋 중 한 번만 조작해 느긋합니다.
        botMask = soloMask
        let v = at % 3 == 0 ? botInput(1, at) : -1
        soloMask = botMask
        if (v >= 0) { feed(1, at, v); }
        if (sealTick(soloTurn) == at) { unseal(1, soloTurn, botSeal(soloTurn)); soloTurn += 1; }
        run(at + 1)
      }
    }

    // ---- 경기 위에 겹치는 안내 ------------------------------------------------------------------------------------
    func panel(_ y: Int, _ h: Int) {
      for j in stride(from: y, to: y + h, by: 1) {
        for i in stride(from: 0, to: Self.W, by: 1) {
          if ((i + j) % 2 == 0) { px[j * Self.W + i] = Self.INK; }
        }
      }
      rect(30, y + 6, Self.W - 60, h - 12, Self.INK)
      rect(31, y + 7, Self.W - 62, h - 14, Self.CARD)
    }
    func say(_ title: String, _ detail: String) {
      // 안내판에 가려지는 글자는 빼고, 이름·점수·시간은 남깁니다.
      var kept = 0
      for i in stride(from: 0, to: textCount, by: 1) {
        if (textY[i] >= 50 && textY[i] < 128) { continue; }
        textWhat[kept] = textWhat[i]
        textX[kept] = textX[i]
        textY[kept] = textY[i]
        textColor[kept] = textColor[i]
        textAlign[kept] = textAlign[i]
        textBig[kept] = textBig[i]
        kept += 1
      }
      textCount = kept
      panel(62, 66)
      text(title, 160, 76, Self.INK, 1, 2)
      text(detail, 160, 102, Self.INK, 1, 0)
    }
    @discardableResult func winText() -> String { return "나 " + str(me == 0 ? winsA : winsB) + " : " + str(me == 0 ? winsB : winsA) + " 상대"; }
    /** 대결 화면 전체. 카운트다운, 끊김, 판 결과까지 그립니다. */
    func scene(_ now: Int) {
      let what = phase(now)
      if (loaded < 0) { clear(Self.PAPER); return; }
      part = what == 3 && tick == tickAt(now) ? between100(now - startsAt()) : 100
      draw(what == 3 || what == 4 ? min(duration, tickAt(now)) : tick)
      if (what == 2) { say(str(clamp(div(startsAt() - now + 999, 1000), 1, 3)), Self.TITLES[game] + " · " + Self.GOALS[game]); }
      if (what == 6) { say("연결이 끊겼어요", "상대의 복귀까지 " + str(clamp(div(sg[nowSeg * 8 + Self.FAT] + Self.WAIT - now + 999, 1000), 0, 30)) + "초"); }
      if (what == 7) { say("연결이 끊겼어요", "내 연결의 복귀까지 " + str(clamp(div(heardAt + Self.SILENT + Self.WAIT - now + 999, 1000), 0, 30)) + "초"); }
      if (what == 5 || resulting(now)) {
        let r = (ot[(settledCount - 1) * 2] - 1) % 4
        let next = playing >= 0 ? " · 다음은 " + Self.TITLES[playing] : ""
        if (r == 3) { say("비겼어요!", "동점" + next); } else { say(r == me + 1 ? "이번 판 승리!" : "이번 판은 졌어요", winText() + next); }
      }
    }
    func soloScene(_ now: Int) {
      part = now >= Self.COUNTDOWN && tick == div((now - Self.COUNTDOWN) * 3, 100) ? between100(now - Self.COUNTDOWN) : 100
      draw(tick)
      if (now < Self.COUNTDOWN) { say(str(clamp(div(Self.COUNTDOWN - now + 999, 1000), 1, 3)), Self.GOALS[game]); }
      if (s[Self.OVER] != 0) { say(s[Self.OVER] == 3 ? "비겼어요" : s[Self.OVER] == 1 ? "이겼어요!" : "연습 상대가 이겼어요", "연습은 전적에 남지 않아요"); }
    }

    // ---- 조작법 튜토리얼 ------------------------------------------------------------------------------------------
    // 경기 전에 진짜 경기 화면을 대본대로 움직여 종목마다 세 단계로 보여 줍니다. 경기와 섞이지 않게 창이 따로 만든 DuelGame에서만 부릅니다.
    //   lessonStart(종목) → 화면마다 lessonScene(밀리초) · ← →는 lessonMove(-1 또는 1)
    static let STEPS: Int = 3
    static let STEPLONG: Int = 156// 한 단계 5.2초
    /** 단계마다 굵은 줄과 작은 줄. */
    static let LESSON: [String] = ["← →로 옆자리로 피하세요", "종이가 날아오는 줄에 서 있으면 맞아요", "스페이스로 종이를 던지세요", "앞에 있는 상대를 맞히면 1점, 5점을 먼저 내면 승리", "코앞까지 온 종이는 스페이스로 받아치기", "내 책상이 노랗게 빛날 때 누르면 되돌아가요", "← →로 노란 표시까지 걸어가세요", "공이 떨어질 자리를 바닥에 미리 보여 줘요", "공이 내려올 때 스페이스를 눌렀다 떼기", "상대 쪽 바닥에 떨어지면 1점, 5점을 먼저 내면 승리", "오래 눌렀다 떼면 멀리 가는 강타", "막대가 빨갛게 차면 떼세요. ↓와 함께 떼면 짧은 공", "스페이스를 누르고 있으면 당겨요", "필통을 내 쪽 노란 선까지 끌어오면 승리", "빨갛게 뜨거워지면 잠깐 떼세요", "뜨거울 때 더 세게 당기지만, 떼야 식어요", "끝까지 누르면 과열! 2초 동안 못 당겨요", "막대가 끝까지 차기 전에 떼는 것이 요령이에요", "방향키로 달려가 왕관을 집으세요", "왕관을 쓰고 있는 동안 맨 위의 막대가 차요", "상대가 썼다면 부딪혀서 뺏으세요", "몸이 닿기만 하면 왕관이 내 것이 돼요", "스페이스를 누르면 빠르게 돌진해요", "맨 위의 막대를 먼저 끝까지(20초) 채우면 승리", "빨간 장애물은 ↑로 뛰어넘기", "바닥에 나오는 화살표를 그대로 누르면 돼요", "파란 장애물은 ↓로 미끄러지기", "위에 매달린 것은 아래로 지나가요", "높은 책탑은 ↑를 두 번!", "잘 피하면 게이지가 차고, 꽉 차면 스페이스로 질주해요", "방향키로 꺾으며 달리세요", "지나간 자리에 분필 선이 남아요", "선이나 벽에 닿으면 상대가 1점", "내 선에 닿아도 안 돼요. 3점을 먼저 내면 승리", "상대 앞을 가로질러 막으세요", "갈수록 빨라지고 가장자리도 지워져요", "← →로 걸어서 아래로 내려가세요", "화면이 계속 올라가니 따라 내려가야 해요", "금 간 노란 책갈피는 ↓로 뚫고 내려가기", "오래 서 있으면 저절로 부서져요", "붉은 압정을 밟으면 ♥를 잃어요", "화면 밖으로 나가도 잃어요. ♥를 먼저 다 잃으면 패배", "스페이스를 누르면 자석이 내려가요", "흔들리는 자석이 물건 쪽을 볼 때 누르세요", "물건마다 점수가 달라요", "멀고 움직이는 것일수록 점수가 높아요", "붉은 압정은 피하세요! -2점", "60초 동안 점수를 더 많이 모으면 승리", "방향키로 내 땅 밖에 선을 그으세요", "내 땅을 나서면 지나간 자리에 선이 남아요", "내 땅으로 돌아오면 그 안이 모두 내 땅!", "크게 돌수록 많이 얻어요. 칸이 많은 쪽이 승리", "돌아오기 전에 선을 밟히면 사라져요", "거꾸로 상대의 선을 밟아 끊을 수도 있어요", "← →로 옮기고 ↑로 돌리세요", "↓를 누르고 있으면 빨리 내려와요", "스페이스를 누르면 바로 꽂혀요", "가로 한 줄을 꽉 채우면 사라져요", "여러 줄을 한 번에 채우면 공격!", "상대 책장이 밀려 올라가요. 먼저 넘치는 쪽이 패배", "스페이스를 누르는 동안 만화책 읽기", "이어서 읽을수록 ×2, ×3으로 빨라져요", "분필이 멈추면 얼른 떼세요", "선생님이 곧 돌아본다는 신호예요", "돌아봤을 때 읽고 있으면 들켜요", "4쪽을 잃어요. 더 많이 읽은 쪽이 승리", "↑ ↓로 펫이 청소할 곳을 고르세요", "상대에게는 안 보여요. 시간이 되면 함께 공개돼요", "← →로 다른 펫을 고르세요", "두 마리를 한곳에 보내도, 나눠 보내도 돼요", "더 많이 보낸 쪽이 먼지를 다 가져가요", "같은 수면 비김! 그 먼지는 다음 차례에 쌓여요", "먼저 물건들의 자리를 외우세요", "8초가 지나면 물건이 모두 사라져요", "방향키로 칸을 고르고 스페이스로 놓기", "아래 노란 칸의 물건을 원래 자리에 놓으세요", "다 놓았으면 스페이스로 제출하기", "많이 맞힌 쪽이 승리, 같으면 먼저 낸 쪽이 승리", "↑ ↓로 각도, ← →로 힘을 맞추세요", "점선이 날아갈 방향을 조금 보여 줘요", "시간이 다 되면 저절로 날아가요", "표적에 더 가까우면 1점, 한가운데면 1점 더", "바람이 미는 만큼 반대로 겨누세요", "화살표가 많을수록 바람이 세요", "방향키로 찢어진 선까지 가세요", "스페이스를 떼고 움직이면 붙지 않아요", "스페이스를 누른 채 선을 따라가세요", "찢어진 곳을 많이 붙일수록 점수가 올라요", "글자를 가리면 5점을 잃어요", "글자 옆에서는 잠깐 떼고 지나가세요", "위에 나온 목도리를 한 펫만 세세요", "다른 목도리는 무시하세요. 색과 무늬가 달라요", "↑ ↓로 수를 맞추고 스페이스로 결정", "결정하지 않으면 시간이 끝났을 때의 수를 내요", "딱 맞히면 2점, 하나 차이는 1점", "네 번 세어서 점수가 높은 쪽이 승리", "← →로 방향, ↑ ↓로 지우개 고르기", "점선 쪽으로 튕겨요. 한 번씩 번갈아 해요", "스페이스를 누르고 있다가 떼세요", "오래 누를수록 세져요. 상대 지우개를 밀어 내세요", "너무 세면 내 지우개도 떨어져요", "상대 지우개 셋을 먼저 떨어뜨리면 승리"]
    /** 단계마다 보여 줄 키. */
    static let LESSONKEY: [Int] = [3, 19, 16, 19, 16, 16, 16, 16, 16, 15, 15, 31, 4, 8, 20, 15, 15, 15, 3, 8, 3, 16, 16, 16, 15, 15, 15, 7, 16, 16, 16, 16, 16, 12, 15, 0, 0, 31, 31, 15, 0, 15, 15, 31, 31, 0, 28, 0, 15, 16, 16]
    var lessonStep: Int = 0
    var lessonAt: Int = 0// 이 단계에서 지난 틱
    var lessonFrom: Int = 0// 이 단계가 시작된 틱(창의 시계)
    var lessonSeen: Bool = false// 세 단계를 다 보았는지
    var lessonA: Int = 0// 이번 틱에 내가, 상대가 누르는 키
    var lessonB: Int = 0

    func lessonStart(_ which: Int) {
      game = which
      names = blank(2)
      names[0] = "나"
      names[1] = "상대"
      lessonFrom = 0
      lessonSeen = false
      lessonSet(0)
    }
    /** a가 from부터 span틱 동안이면 key, 아니면 0. */
    @discardableResult func tap(_ a: Int, _ from: Int, _ span: Int, _ key: Int) -> Int { return a >= from && a < from + span ? key : 0; }
    func lessonTime(_ at: Int) {
      tick = at
      myTick = at - 1
    }
    /** 단계의 첫 장면을 차립니다. */
    func lessonSet(_ n: Int) {
      lessonStep = n
      lessonAt = 0
      start(game, 20231 + game * 31, 0)
      shownKeys = 0
      if (game == 1) {
        s[Self.VSIDE] = 0
        s[Self.BX] = n == 0 ? 12000 : 8000
        s[Self.VX] = n == 0 ? 4500 : 8000
      }
      if (game == 2 && n == 2) { s[Self.HEAT] = 90; }
      if (game == 3) {
        s[Self.CX] = n == 1 ? 7000 : 4000
        s[Self.CY] = 15900
        s[Self.CY + 1] = 15900
        s[Self.CX + 1] = n == 0 ? 28000 : n == 1 ? 17000 : 10000
        s[Self.KX] = 13500
        s[Self.KY] = 15900
        if (n > 0) { s[Self.CROWNED] = 2; s[1] = 120; }
      }
      if (game == 4) {
        for i in stride(from: 0, to: Self.BLOCKS, by: 1) {
          s[Self.BLOCK + i] = i == 0 ? 300 : i == 1 && n < 2 ? 480 : 99999
          s[Self.BLOCKKIND + i] = n
        }
        if (n == 2) { s[Self.CHARGE] = 92; }
      }
      if (game == 5) { lessonChalk(n); }
      if (game == 6) { lessonPages(n); }
      if (game == 7) {
        for i in stride(from: 0, to: Self.ITEMS, by: 1) { fishPut(i, 0, 0, 1, 0); s[Self.ITEM + i * Self.IS + 3] = 9999; }
        if (n == 0) { fishPut(0, 11300, 9500, 1, 0); fishPut(1, 7600, 11200, 2, 0); fishPut(2, 21000, 10000, 1, 0); fishPut(3, 25000, 13500, 2, 0); }
        if (n == 1) { fishPut(0, 5200, 9000, 1, 0); fishPut(1, 11700, 11900, 2, 0); fishPut(2, 18500, 13200, 3, 0); fishPut(3, 26000, 11000, 4, 0); }
        if (n == 2) { fishPut(0, 11400, 10800, 4, 0); fishPut(1, 20000, 9800, 1, 0); s[0] = 7; }
      }
      if (game == 8 && n == 2) { s[Self.HX + 1] = 12; s[Self.HY + 1] = 3; }
      if (game == 9 && n > 0) {
        s[Self.BKKIND] = 0
        s[Self.BKX] = n == 1 ? 3 : 7
        s[Self.BKY] = 6
        s[Self.BKTURN] = n == 1 ? 0 : 1
        let first = n == 1 ? 19 : 16
        for y in stride(from: first, to: Self.SHELFH, by: 1) {
          for x in stride(from: 0, to: Self.SHELFW, by: 1) {
            if (n == 1 ? x < 3 || x > 6 : x < 9) { s[Self.BKGRID + y * Self.SHELFW + x] = 1 + div(x + y * 2, 3) % 7; }
          }
        }
        for y in stride(from: 15, to: Self.SHELFH, by: 1) {
          for x in stride(from: 0, to: Self.SHELFW, by: 1) {
            if ((x * 5 + y * 3) % 7 > 1) { s[Self.BKGRID + (Self.SHELFH + y) * Self.SHELFW + x] = 1 + (x + y) % 7; }
          }
        }
      }
      if (game == 10) {
        s[Self.TLEFT] = n == 0 ? 400 : n == 1 ? 62 : 34
        if (n == 2) { s[Self.TMODE] = 1; s[0] = Self.PAGES * 10; }
      }
      if (game == 11) {
        lessonTime(n == 2 ? Self.SEND - 24 : 30)
        if (n == 1) { u[Self.UPUT + 1] = 2; }
        if (n == 2) { u[Self.UPUT + 1] = 0; }
      }
      if (game == 12) { lessonDesk(n); }
      if (game == 13) {
        s[Self.WIND] = n == 2 ? -3 : 1
        s[Self.AIM] = n == 2 ? 144 : 226
        lessonTime(n == 0 ? 20 : Self.THROW - 34)
        if (n > 0) { u[Self.UPOWER] = n == 1 ? 57 : 62; }
      }
      if (game == 14) {
        if (n == 0) { s[Self.TX] = 3000; s[Self.TY] = 12600; }
        if (n == 2) { s[Self.TX] = s[Self.WORD + 6] * 100 - 3600; s[Self.TY] = s[Self.WORD + 7] * 100; }
      }
      if (game == 15) {
        if (n == 2) { u[Self.UCOUNT] = s[Self.RIGHTS]; lessonTime(Self.CALL - 37); }
      }
      if (game == 16) {
        s[Self.ETURN] = 0
        s[Self.ELAY] = 3
        s[Self.EX + 1] = n == 1 ? 16800 : n == 2 ? 22500 : 9000
        s[Self.EY + 1] = 10400
        s[Self.EX + 4] = n == 1 ? 24300 : 9500
        s[Self.EY + 4] = n == 0 ? 7000 : 10400
        if (n == 2) { s[Self.EY + 4] = 7000; }
      }
    }
    func lessonChalk(_ n: Int) {
      for i in stride(from: 0, to: Self.CW * Self.CH, by: 1) { s[Self.BOARD + i] = 0; }
      s[Self.PAUSE] = 14
      s[Self.HX] = n == 0 ? 10 : n == 1 ? 14 : 26
      s[Self.HY] = n == 0 ? 20 : n == 1 ? 12 : 10
      s[Self.HX + 1] = n == 0 ? 52 : n == 1 ? 27 : 17
      s[Self.HY + 1] = n == 0 ? 12 : n == 1 ? 28 : 16
      s[Self.DIR] = 1
      s[Self.DIR + 1] = n == 0 ? 3 : n == 1 ? 0 : 1
      for p in stride(from: 0, to: 2, by: 1) { s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] = p + 1; }
    }
    func lessonPages(_ n: Int) {
      for r in stride(from: 0, to: 24, by: 1) {
        for k in stride(from: 0, to: 4, by: 1) { pageSet(r, k, 0); }
        if (r > 1) {
          if (n == 0) { pageSet(r, r % 2 == 0 ? 2 : 3, 1); }
          if (n == 1) { pageSet(r, 2, r < 7 ? 2 : 1); }
          if (n == 2) { pageSet(r, r == 2 ? 2 : 3, r == 3 ? 3 : 1); }
        }
      }
      if (n == 2) { pageSet(2, 0, 1); pageSet(4, 0, 1); }
    }
    func lessonDesk(_ n: Int) {
      // 문구 여덟 개의 자리: 연필 3번째, 지우개 9번째 …
      let where = 2 + 8 * 12
      s[Self.SPOT] = where % 12
      s[Self.SPOT + 1] = div(where, 12)
      s[Self.SPOT + 2] = 0
      s[Self.SPOT + 3] = 5
      s[Self.SPOT + 4] = 7
      s[Self.SPOT + 5] = 3
      s[Self.SPOT + 6] = 10
      s[Self.SPOT + 7] = 11
      if (n == 0) { return; }
      lessonTime(Self.VIEW + 60)
      if (n == 2) {
        for i in stride(from: 0, to: Self.THINGS - 1, by: 1) { u[Self.UPLACE + i] = s[Self.SPOT + i] + 1; }
        u[Self.UHAND] = Self.THINGS
        u[Self.UCURSOR] = 10
      }
    }
    /** 이번 틱에 두 사람이 누르는 키를 정합니다. */
    func lessonKeys(_ a: Int) {
      let n = lessonStep
      lessonA = 0
      lessonB = 0
      if (game == 0) {
        if (n == 0) { lessonA = tap(a, 40, 9, Self.LEFT) + tap(a, 104, 9, Self.RIGHT); lessonB = tap(a, 16, 5, Self.SPACE) + tap(a, 66, 5, Self.LEFT) + tap(a, 78, 5, Self.SPACE); }
        if (n == 1) { lessonA = tap(a, 22, 9, Self.SPACE) + tap(a, 88, 9, Self.RIGHT) + tap(a, 104, 9, Self.SPACE); lessonB = tap(a, 80, 5, Self.RIGHT); }
        if (n == 2) { lessonA = tap(a, 51, 9, Self.SPACE) + tap(a, 131, 9, Self.SPACE); lessonB = tap(a, 17, 5, Self.SPACE) + tap(a, 97, 5, Self.SPACE); }
      }
      if (game == 1) {
        if (n == 0) { lessonA = tap(a, 8, 25, Self.RIGHT) + tap(a, 56, 6, Self.SPACE); lessonB = tap(a, 68, 15, Self.LEFT) + tap(a, 99, 5, Self.SPACE); }
        if (n == 1) { lessonA = tap(a, 56, 6, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 42, 21, Self.SPACE); }
      }
      if (game == 2) {
        if (n == 0) { lessonA = tap(a, 14, 56, Self.SPACE) + tap(a, 104, 46, Self.SPACE); lessonB = tap(a, 30, 20, Self.SPACE); }
        if (n == 1) { lessonA = tap(a, 6, 74, Self.SPACE) + tap(a, 122, 40, Self.SPACE); lessonB = tap(a, 20, 30, Self.SPACE) + tap(a, 84, 30, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 6, 74, Self.SPACE); lessonB = tap(a, 66, 74, Self.SPACE); }
      }
      if (game == 3) {
        if (n == 0) { lessonA = tap(a, 14, 42, Self.RIGHT) + tap(a, 66, 20, Self.UP) + tap(a, 104, 40, Self.LEFT); lessonB = tap(a, 40, 34, Self.LEFT) + tap(a, 80, 18, Self.UP); }
        if (n == 1) { lessonA = tap(a, 24, 80, Self.RIGHT) + tap(a, 104, 34, Self.UP); }
        if (n == 2) { lessonA = tap(a, 10, 90, Self.RIGHT) + tap(a, 26, 9, Self.SPACE) + tap(a, 63, 9, Self.SPACE) + tap(a, 104, 34, Self.UP); lessonB = tap(a, 0, 54, Self.RIGHT); }
      }
      if (game == 4) {
        if (n == 0) { lessonA = tap(a, 71, 9, Self.UP) + tap(a, 116, 9, Self.UP); lessonB = tap(a, 70, 5, Self.UP); }
        if (n == 1) { lessonA = tap(a, 71, 9, Self.DOWN) + tap(a, 116, 9, Self.DOWN); lessonB = tap(a, 70, 5, Self.DOWN); }
        if (n == 2) { lessonA = tap(a, 63, 5, Self.UP) + tap(a, 71, 6, Self.UP) + tap(a, 100, 9, Self.SPACE); lessonB = tap(a, 63, 5, Self.UP) + tap(a, 71, 5, Self.UP); }
      }
      if (game == 5) {
        if (n == 0) { lessonA = tap(a, 40, 9, Self.UP) + tap(a, 72, 9, Self.RIGHT) + tap(a, 110, 9, Self.DOWN); lessonB = tap(a, 50, 5, Self.DOWN) + tap(a, 92, 5, Self.LEFT); }
        if (n == 1) { lessonA = tap(a, 90, 9, Self.UP); }
        if (n == 2) { lessonA = tap(a, 46, 9, Self.DOWN); }
      }
      if (game == 6) {
        if (n == 0) { lessonA = tap(a, 18, 8, Self.RIGHT) + tap(a, 56, 8, Self.LEFT) + tap(a, 92, 8, Self.RIGHT) + tap(a, 126, 8, Self.LEFT); }
        if (n == 1) { lessonA = tap(a, 18, 8, Self.DOWN) + tap(a, 48, 8, Self.DOWN) + tap(a, 78, 8, Self.DOWN) + tap(a, 108, 8, Self.DOWN); }
        if (n == 2) { lessonA = tap(a, 30, 8, Self.RIGHT); }
        // 상대는 거울처럼 움직입니다.
        lessonB = (lessonA & Self.DOWN) + ((lessonA & Self.LEFT) != 0 ? Self.RIGHT : 0) + ((lessonA & Self.RIGHT) != 0 ? Self.LEFT : 0)
        if (n == 2) { lessonB = tap(a, 60, 8, Self.RIGHT); }
      }
      if (game == 7) { lessonA = tap(a, 31, 9, Self.SPACE); lessonB = tap(a, 82, 5, Self.SPACE); }
      if (game == 8) {
        if (n == 0) { lessonA = tap(a, 16, 9, Self.RIGHT) + tap(a, 66, 9, Self.UP) + tap(a, 100, 9, Self.RIGHT); lessonB = tap(a, 26, 5, Self.LEFT) + tap(a, 60, 5, Self.DOWN); }
        if (n == 1) { lessonA = tap(a, 10, 9, Self.RIGHT) + tap(a, 46, 9, Self.UP) + tap(a, 70, 9, Self.LEFT) + tap(a, 101, 9, Self.DOWN); lessonB = tap(a, 40, 5, Self.UP); }
        if (n == 2) { lessonA = tap(a, 16, 9, Self.RIGHT) + tap(a, 104, 9, Self.LEFT); lessonB = tap(a, 48, 5, Self.DOWN); }
      }
      if (game == 9) {
        if (n == 0) { lessonA = tap(a, 18, 5, Self.RIGHT) + tap(a, 32, 5, Self.RIGHT) + tap(a, 54, 6, Self.UP) + tap(a, 76, 5, Self.LEFT) + tap(a, 90, 5, Self.LEFT) + tap(a, 112, 6, Self.UP); lessonB = tap(a, 40, 5, Self.LEFT) + tap(a, 70, 5, Self.UP); }
        if (n == 1) { lessonA = tap(a, 46, 9, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 36, 9, Self.SPACE); lessonB = tap(a, 96, 5, Self.SPACE); }
      }
      if (game == 10) {
        if (n == 0) { lessonA = tap(a, 18, 150, Self.SPACE); lessonB = tap(a, 60, 50, Self.SPACE); }
        if (n == 1) { lessonA = tap(a, 0, 72, Self.SPACE) + tap(a, 142, 30, Self.SPACE); lessonB = tap(a, 10, 58, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 0, 46, Self.SPACE); lessonB = tap(a, 0, 14, Self.SPACE); }
      }
      if (game == 11) {
        if (n == 0) { lessonA = tap(a, 28, 8, Self.DOWN) + tap(a, 62, 8, Self.DOWN) + tap(a, 104, 8, Self.UP); }
        if (n == 1) { lessonA = tap(a, 28, 8, Self.RIGHT) + tap(a, 62, 8, Self.UP) + tap(a, 104, 8, Self.LEFT); }
      }
      if (game == 12) {
        if (n == 1) { lessonA = tap(a, 16, 7, Self.RIGHT) + tap(a, 34, 7, Self.RIGHT) + tap(a, 54, 8, Self.SPACE) + tap(a, 86, 7, Self.DOWN) + tap(a, 106, 8, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 18, 7, Self.RIGHT) + tap(a, 44, 8, Self.SPACE) + tap(a, 88, 8, Self.SPACE); }
      }
      if (game == 13 && n == 0) { lessonA = tap(a, 18, 24, Self.UP) + tap(a, 58, 24, Self.RIGHT) + tap(a, 98, 30, Self.LEFT); }
      if (game == 14) {
        if (n < 2) { lessonFollow(n == 0 ? 44 : 0, n == 1); } else { lessonA = tap(a, 20, 80, Self.RIGHT) + tap(a, 20, 80, Self.SPACE); }
      }
      if (game == 15 && n == 1) {
        for i in stride(from: 0, to: s[Self.RIGHTS], by: 1) { lessonA += tap(a, 16 + i * 13, 7, Self.UP); }
        lessonA += tap(a, 30 + s[Self.RIGHTS] * 13, 9, Self.SPACE)
      }
      if (game == 16) {
        if (n == 0) { lessonA = tap(a, 16, 20, Self.RIGHT) + tap(a, 58, 8, Self.DOWN) + tap(a, 88, 22, Self.LEFT) + tap(a, 126, 8, Self.UP); }
        if (n == 1) { lessonA = tap(a, 26, 41, Self.SPACE); }
        if (n == 2) { lessonA = tap(a, 26, 41, Self.SPACE); }
      }
    }
    /** 찢어진 선을 따라가는 방향키. from번째 점부터 갑니다. */
    func lessonFollow(_ from: Int, _ stick: Bool) {
      var i = from
      while (i < Self.STEM - 1 && (near(s[Self.TX] - s[Self.TEAR + i * 2] * 100, s[Self.TY] - s[Self.TEAR + i * 2 + 1] * 100, 260) || (s[Self.COVER + i] & 1) != 0)) { i += 1; }
      if (from > 0 && i > from) { return; }
      let dx = s[Self.TEAR + i * 2] * 100 - s[Self.TX]
      let dy = s[Self.TEAR + i * 2 + 1] * 100 - s[Self.TY]
      if (abs(dx) > 120) { lessonA += dx > 0 ? Self.RIGHT : Self.LEFT; }
      if (abs(dy) > 120) { lessonA += dy > 0 ? Self.DOWN : Self.UP; }
      if (stick) { lessonA += Self.SPACE; }
    }
    /** 비공개 종목에서 상대가 내는 답. */
    @discardableResult func lessonFoe() -> Int {
      if (game == 11) { return 3; }
      if (game == 13) { return 45 + 68 * 128; }
      if (game == 15) { return s[Self.RIGHTS] + 2 + 300 * 64; }
      return 0
    }
    func lessonTick() {
      lessonKeys(lessonAt)
      if (Self.OPENLY[game] == 1) {
        s[Self.KEY] = lessonA
        s[Self.KEY + 1] = lessonB
      } else {
        for k in stride(from: 0, to: 5, by: 1) {
          let key = 1 << k
          if ((shownKeys & key) != (lessonA & key)) { uiKey(key, (lessonA & key) != 0); }
        }
        let turn = sealTurn()
        if (sealTick(turn) == tick && !hasSeal(0, turn)) { unseal(0, turn, uiAnswer()); unseal(1, turn, lessonFoe()); }
        uiTick(tick)
      }
      shownKeys = lessonA
      outCount = 0
      // 꼬리잡기는 부딪힌 장면에서 멈춰 둡니다.
      if (game == 5 && s[Self.CRASH] != 0) { s[Self.PAUSE] = 9; }
      step()
      lessonAt += 1
    }
    /** 앞뒤 단계로 넘깁니다. 마지막에서 더 넘기면 처음으로 돌아갑니다. */
    func lessonMove(_ by: Int) {
      let next = lessonStep + by
      if (next < 0) { lessonFrom += lessonAt; lessonSet(0); return; }
      if (next >= Self.STEPS) { lessonSeen = true; }
      lessonFrom += lessonAt
      lessonSet(next % Self.STEPS)
    }
    /** 튜토리얼 한 화면. now는 lessonStart부터의 밀리초입니다. */
    func lessonScene(_ now: Int) {
      let total = div(now, 100) * 3 + div(now % 100 * 3, 100)
      // 창이 오래 멈춰 있었으면 보던 단계를 처음부터 다시 보여 줍니다.
      if (total - lessonFrom > Self.STEPLONG * 2) { lessonFrom = total; lessonSet(lessonStep); }
      while (total - lessonFrom >= Self.STEPLONG) {
        lessonFrom += Self.STEPLONG
        if (lessonStep == Self.STEPS - 1) { lessonSeen = true; }
        lessonSet((lessonStep + 1) % Self.STEPS)
      }
      while (lessonAt < total - lessonFrom) { lessonTick(); }
      part = now * 3 % 100
      draw(tick)
      lessonMarks()
      lessonBoard()
    }
    /** 경기에는 없는 표시: 물건의 점수, 세어야 할 펫의 번호. */
    func lessonMarks() {
      if (game == 7 && lessonStep == 1) {
        for i in stride(from: 0, to: 4, by: 1) {
          let o = Self.ITEM + i * Self.IS
          let x = div(s[o], 100)
          if (s[o + 3] == 0) { text((i == 3 ? "-2" : i == 0 ? "1" : i == 1 ? "3" : "5") + "점", x, div(s[o + 1], 100) + 10, i == 3 ? Self.REDC : Self.INK, 1, 1); }
        }
      }
      if (game == 15 && lessonStep == 0) {
        for i in stride(from: 0, to: s[Self.RIGHTS], by: 1) {
          let o = Self.CROWD + i * 5
          if (lessonAt > 24 + i * 14) {
            let x = div(glide(o), 100)
            let y = div(glide(o + 1), 100)
            box(x - 9, y - 46, 18, 16, Self.GOLD, Self.INK)
            text(str(i + 1), x, y - 44, Self.INK, 1, 1)
          }
        }
      }
    }
    /** 안내판: 왼쪽에 ‘조작법’, 가운데에 키, 오른쪽에 단계, 그 아래 설명 두 줄. */
    func lessonBoard() {
      floorY = Self.DEEP
      rect(0, Self.H, div(Self.W * lessonAt, Self.STEPLONG), 2, Self.GOLD)
      box(5, 184, 38, 14, Self.BLUE, Self.INK)
      text("조작법", 24, 186, Self.WHITE, 1, 0)
      for i in stride(from: 0, to: Self.STEPS, by: 1) { box(Self.W - 40 + i * 12, 187, 9, 9, i == lessonStep ? Self.GOLD : Self.CARD, Self.INK); }
      let keys = Self.LESSONKEY[game * Self.STEPS + lessonStep]
      if (keys > 0) { caps(keys, 160 - div(caps(keys, 0, -1, 0), 2), 184, shownKeys); }
      text(Self.LESSON[(game * Self.STEPS + lessonStep) * 2], 160, keys > 0 ? 200 : 192, Self.INK, 1, 1)
      text(Self.LESSON[(game * Self.STEPS + lessonStep) * 2 + 1], 160, keys > 0 ? 213 : 208, 0x7a6350, 1, 0)
      floorY = Self.H
    }
    /** 자체 검사: 튜토리얼을 15초 돌린 그림의 값. Windows와 Mac이 원본과 같아야 합니다. */
    @discardableResult func lessonDigest(_ which: Int) -> Int {
      lessonStart(which)
      var h = 7
      for i in stride(from: 1, to: 16, by: 1) {
        lessonScene(i * 1010)
        h = (h * 31 + inkDigest() + textCount) % 1000003
      }
      return h
    }
}

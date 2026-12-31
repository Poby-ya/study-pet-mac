// tools/duel/*.ts(대결 규칙·조작·그림)를 Sources/DuelGame.cs와 mac/Sources/DuelGame.swift로 옮깁니다.
//   node tools/build-duel.mjs          다시 만들기
//   node tools/build-duel.mjs --check  만들어 둔 파일이 최신인지 확인만
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const source = fs.readdirSync(path.join(root, 'tools/duel')).filter(f => f.endsWith('.ts')).sort()
  .map(f => fs.readFileSync(path.join(root, 'tools/duel', f), 'utf8').replace(/\r\n/g, '\n')).join('\n');

/** 규칙을 Node에서 돌립니다. 부를 때마다 상태가 따로인 새 경기입니다. */
let copies = 0;
export async function loadDuel() {
  const names = [...source.matchAll(/^(?:const|let|function) (\w+)/gm)].map(m => m[1]);
  const file = path.join(root, 'obj', 'duel-rules.ts');
  const text = source + `\nexport { ${names.join(', ')} };\nexport function setPets(v: int[]): void { petPx = v; }\nexport function setNames(v: string[]): void { names = v; }\nexport function botSeedSet(v: int): void { botSeed = v; }\nexport function setReady(v: boolean): void { wantReady = v; }\nexport function setQuit(v: boolean): void { wantQuit = v; }\nexport function takeOut(): number[][] { const a = []; for (let i = 0; i < outCount; i++) a.push([outValue[i], outTurn[i]]); outCount = 0; return a; }\n`;
  fs.mkdirSync(path.dirname(file), {recursive: true});
  if (!fs.existsSync(file) || fs.readFileSync(file, 'utf8') !== text) fs.writeFileSync(file, text);
  return import(pathToFileURL(file).href + '?' + copies++);
}

const type = {cs: {int: 'int', 'int[]': 'int[]', boolean: 'bool', string: 'string', 'string[]': 'string[]', void: 'void'},
  swift: {int: 'Int', 'int[]': '[Int]', boolean: 'Bool', string: 'String', 'string[]': '[String]', void: ''}};

// C#이나 Swift가 예약한 이름은 이 PC에서는 멀쩡하다가 Mac 빌드에서야 걸립니다(2026-12-23 `where`).
const reserved = new Set(('abstract as base bool break byte case catch char checked class const continue decimal default delegate do double else enum event explicit extern false finally fixed float for foreach goto if implicit in int interface internal is lock long namespace new null object operator out override params private protected public readonly ref return sbyte sealed short sizeof stackalloc static string struct switch this throw true try typeof uint ulong unchecked unsafe ushort using virtual void volatile while '
  + 'Any associatedtype defer deinit extension fallthrough fileprivate func guard import init inout let nil precedencegroup protocol repeat rethrows self Self subscript super throws typealias var where').split(' '));
function names() {
  const own = source.replace(/^\/\/#region native[\s\S]*?^\/\/#endregion.*$/gm, '').split('\n').map(l => l.replace(/'[^']*'/g, "''").replace(/\/\/.*|\/\*\*.*/, '')).join('\n');
  const used = [...own.matchAll(/\b(?:const|let|function) (\w+)/g)].map(m => m[1]).concat([...own.matchAll(/^function \w+\((.*?)\)/gm)].flatMap(m => m[1] ? m[1].split(', ').map(a => a.split(':')[0]) : []));
  const bad = [...new Set(used.filter(n => reserved.has(n)))];
  if (bad.length) throw Error('C#이나 Swift의 예약어라 쓸 수 없는 이름: ' + bad.join(', '));
}

function translate(lang, duel, golden) {
  names();
  const cs = lang === 'cs', T = type[lang], out = [];
  const constants = new Set([...source.matchAll(/^const ([A-Z]\w*)/gm)].map(m => m[1]));
  let native = false;
  for (const raw of source.split('\n')) {
    if (raw.startsWith('//#region native')) { native = true; continue; }
    if (raw.startsWith('//#endregion')) { native = false; continue; }
    if (native) continue;
    const strings = [];
    let line = raw.replace(/'([^']*)'/g, (m, inner) => /^\s*(\/\/|\/\*\*)/.test(raw) ? m : `§${strings.push(inner) - 1}§`);
    const at = line.search(/\/\/|\/\*\*/), note = at >= 0 ? line.slice(at) : '';
    if (at >= 0) line = line.slice(0, at);
    let m;
    if ((m = /^const (\w+): (int|string|int\[\]|string\[\]) = (.*);\s*$/.exec(line))) {
      const [, name, kind, value] = m;
      let v = value.startsWith('art(') ? '[' + duel[name].join(', ') + ']' : value;
      if (cs) line = kind === 'int' || kind === 'string' ? `public const ${kind} ${name} = ${v};` : `public static readonly ${kind} ${name} = { ${v.slice(1, -1)} };`;
      else line = `static let ${name}: ${T[kind]} = ${v}`;
    } else if ((m = /^let (\w+): ([\w[\]]+) = (.*);\s*$/.exec(line))) {
      const [, name, kind, value] = m;
      line = cs ? `public ${T[kind]} ${name} = ${value === '[]' ? `new ${kind.slice(0, -2)}[0]` : value};` : `var ${name}: ${T[kind]} = ${value}`;
    } else {
      if ((m = /^function (\w+)\((.*?)\): ([\w[\]]+) \{(.*)$/.exec(line))) {
        const args = m[2] ? m[2].split(', ').map(a => a.split(': ')) : [];
        line = cs ? `public ${T[m[3]]} ${m[1]}(${args.map(([n, t]) => T[t] + ' ' + n).join(', ')}) {${m[4]}`
          : `@discardableResult func ${m[1]}(${args.map(([n, t]) => `_ ${n}: ${T[t]}`).join(', ')})${m[3] === 'void' ? '' : ' -> ' + T[m[3]]} {${m[4]}`;
        if (!cs && m[3] === 'void') line = line.replace('@discardableResult ', '');
      }
      if (cs) line = line.replace(/\b(const|let) (\w+) = /g, 'var $2 = ').replace(/\b(abs|min|max)\(/g, (_, f) => `Math.${f[0].toUpperCase() + f.slice(1)}(`);
      else {
        line = line.replace(/for \(let (\w+) = (.+?); \1 (<=?) (.+?); \1\+\+\) \{/g, (_, i, a, op, b) => `for ${i} in Swift.stride(from: ${a}, ${op === '<' ? 'to' : 'through'}: ${b}, by: 1) {`);
        // A Swift array is a value: a constant one cannot be filled in, and every zeros() is.
        line = line.replace(/\bconst (\w+) = (?!zeros\()/g, 'LET $1 = ').replace(/\bconst (?=\w+ = zeros\()/g, 'var ').replace(/\blet (\w+) = /g, 'var $1 = ').replace(/\bLET /g, 'let ');
      }
      if (/\b(let|const) .*:/.test(line) && !/\?/.test(line) && cs) throw Error('옮길 수 없는 줄: ' + raw);
      if (!cs && (/for \((let|var) /.test(line) || /stride\(.*(&&|\|\|)/.test(line))) throw Error('Swift로 옮길 수 없는 반복문(하나씩 늘려야 함): ' + raw);
      if (!cs && /\} (?!else\b)\w/.test(line)) throw Error('Swift는 } 뒤에 이어 쓸 수 없음(줄을 나누세요): ' + raw);
      if (/^\s*(if|while|for) \(.*[^{};]\s*$/.test(line)) throw Error('중괄호가 필요한 줄: ' + raw);
    }
    line = line.replace(/!==/g, '!=').replace(/===/g, '==').replace(/\.length\b/g, cs ? '.Length' : '.count');
    if (!cs) line = line.replace(/\b[A-Z][A-Z0-9]*\b/g, n => constants.has(n) && !/^static let \b/.test(line) ? 'Self.' + n : n);
    line = line.replace(/§(\d+)§/g, (_, i) => '"' + strings[i].replace(/"/g, '\\"') + '"');
    out.push(line || note ? '    ' + line + note : '');
  }
  const head = '// tools/duel/*.ts에서 만든 파일입니다. 고치려면 그쪽을 고치고 node tools/build-duel.mjs를 돌리세요.\n';
  const body = out.join('\n').replace(/\n{3,}/g, '\n\n').trimEnd();
  if (cs) return head + `namespace StudyPet;

/// 1대1 대결 한 경기의 규칙·조작·그림. Mac의 DuelGame.swift와 같은 원본에서 나와 결과가 같습니다.
internal sealed class DuelGame
{
    private static int div(int a, int b) => a / b;
    private static string str(int n) => n.ToString(System.Globalization.CultureInfo.InvariantCulture);
    private static int[] zeros(int n) => new int[n];
    private static string[] blank(int n) => new string[n];
    private static string join(int at, int value) => str(at + 4096L * value);
    private static string str(long n) => n.ToString(System.Globalization.CultureInfo.InvariantCulture);
    /// 원본을 Node에서 돌린 값(종목 × 씨앗 4개)과 그림의 값. 자체 검사가 견줍니다.
    public static readonly int[] Golden = { ${golden.play.join(', ')} };
    public static readonly int[] GoldenInk = { ${golden.ink.join(', ')} };
    public static readonly int[] GoldenLesson = { ${golden.lesson.join(', ')} };

${body}
}
`;
  return head + `import Foundation

/// 1대1 대결 한 경기의 규칙·조작·그림. Windows의 DuelGame.cs와 같은 원본에서 나와 결과가 같습니다.
final class DuelGame {
    private func div(_ a: Int, _ b: Int) -> Int { a / b }
    private func str(_ n: Int) -> String { String(n) }
    private func zeros(_ n: Int) -> [Int] { [Int](repeating: 0, count: n) }
    private func blank(_ n: Int) -> [String] { [String](repeating: "", count: n) }
    private func join(_ at: Int, _ value: Int) -> String { String(at + 4096 * value) }
    /// 원본을 Node에서 돌린 값(종목 × 씨앗 4개)과 그림의 값. 자체 검사가 견줍니다.
    static let golden: [Int] = [${golden.play.join(', ')}]
    static let goldenInk: [Int] = [${golden.ink.join(', ')}]
    static let goldenLesson: [Int] = [${golden.lesson.join(', ')}]

${body.replace(/;(\s*)$/gm, '$1').replace(/;(\s*)(\/\/.*)$/gm, '$1$2')}
}
`;
}

/** 두 플랫폼의 자체 검사가 그대로 되풀이하는 값. */
export function goldenOf(d) {
  const play = [], ink = [], lesson = [];
  d.setPets(Array.from({length: d.PETW * d.PETH * 10}, (_, i) => i % 3 === 0 ? -1 : i * 7919 % 16777216));
  for (let g = 0; g < d.GAMES; g++) for (let seed = 1; seed <= 4; seed++) play.push(d.rehearse(g, seed, 4000, 0));
  for (let g = 0; g < d.GAMES; g++) for (let side = 0; side < 2; side++) {
    d.rehearse(g, 9, d.SECONDS[g] * 12, side);
    d.draw(d.tick);
    ink.push(d.inkDigest());
  }
  for (let g = 0; g < d.GAMES; g++) lesson.push(d.lessonDigest(g));
  return {play, ink, lesson};
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const duel = await loadDuel(), golden = goldenOf(duel);
  let old = false;
  for (const [lang, file] of [['cs', 'Sources/DuelGame.cs'], ['swift', 'mac/Sources/DuelGame.swift']]) {
    const text = translate(lang, duel, golden), to = path.join(root, file);
    const same = fs.existsSync(to) && fs.readFileSync(to, 'utf8').replace(/\r\n/g, '\n') === text;
    if (process.argv.includes('--check')) { if (!same) { old = true; console.error(file + '이(가) 옛것입니다. node tools/build-duel.mjs를 돌리세요.'); } }
    else if (!same) { fs.writeFileSync(to, text); console.log('다시 만듦: ' + file); }
  }
  if (old) process.exitCode = 1;
}

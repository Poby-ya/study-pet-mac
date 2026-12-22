// Every rules test file at once, each against its own local emulator: node tools/test-rules.mjs [name part]
import {spawn,spawnSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
const tools=path.dirname(fileURLToPath(import.meta.url)), root=path.dirname(tools), obj=path.join(root,'obj');
fs.mkdirSync(obj,{recursive:true});
const base=JSON.parse(fs.readFileSync(path.join(root,'firebase-test.json'),'utf8'));
// The emulator takes no rules from outside its config's folder: a copy of the ones being tested, made anew each run.
fs.copyFileSync(path.join(root,base.database.rules),path.join(obj,'firebase-rules.json'));
const all=fs.readdirSync(tools).filter(f=>/rules\.test\.cjs$/.test(f)), files=all.filter(f=>f.includes(process.argv[2]||''));
// Fetched once first: started together on a fresh machine, one copied the emulator over the file another was already running.
await (await import('./node_modules/firebase-tools/lib/emulator/downloadableEmulators.js')).default.downloadIfNecessary('database');
const run=file=>new Promise(done=>{
  const port=19000+all.indexOf(file)*10, // its own, so that two runs side by side do not meet
     config=path.join(obj,`firebase-test-${port}.json`);
  fs.writeFileSync(config,JSON.stringify({...base,database:{...base.database,rules:'firebase-rules.json'},emulators:{...base.emulators,database:{port},hub:{port:port+1},logging:{port:port+2}}}));
  const child=spawn(process.execPath,[path.join(tools,'node_modules/firebase-tools/lib/bin/firebase.js'),'emulators:exec','--only','database',
    '--project','demo-study-pet','--config',config,`node --test ${file}`],{cwd:tools,windowsHide:true,
    // Java 25 cannot make its socket under a Korean temp path (CLAUDE.md).
    env:{...process.env,NO_UPDATE_NOTIFIER:'1',JAVA_TOOL_OPTIONS:'-Djdk.net.unixdomain.tmpdir=../obj'}});
  // All it started goes with it: an emulator left behind slows down whatever runs next.
  const late=setTimeout(()=>{console.log('ten minutes are over: '+file);if(process.platform==='win32')spawnSync('taskkill',['/T','/F','/PID',String(child.pid)]);else child.kill();},600_000);
  let out=''; child.stdout.on('data',d=>out+=d); child.stderr.on('data',d=>out+=d);
  child.on('close',code=>{clearTimeout(late);fs.rmSync(config,{force:true});fs.writeFileSync(path.join(obj,file+'.log'),out);
    const count=k=>out.match(new RegExp('ℹ '+k+' (\\d+)'))?.[1]??'?';
    console.log(`${code!==0?'FAIL':count('pass')==='0'?'SKIP':'PASS'} ${file} pass ${count('pass')} fail ${count('fail')}`); if(code!==0)console.log(out.slice(-3000)); done(code!==0);});
});
const codes=await Promise.all(files.map(run)); process.exitCode=codes.some(Boolean)?1:0;

#!/usr/bin/env node
import { fileURLToPath } from "url";
import { dirname, join } from "path";
import { existsSync, mkdirSync } from "fs";
import { chromium } from "playwright";

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const OUT_DIR = join(__dirname, "..", "tools", "tui-capture", `agentic-dba-iris-${new Date().toISOString().replace(/[:T]/g,"-").slice(0,19)}`);
const WIDTH = 1324;
const HEIGHT = 736;
const TTYD_URL = "http://localhost:7694/";

let shotCount = 0;

function log(...a){console.log(`[${new Date().toISOString().slice(11,19)}]`,...a);}
function sleep(ms){return new Promise(r=>setTimeout(r,ms));}
function ensureDir(p){if(!existsSync(p))mkdirSync(p,{recursive:true});}

async function shoot(page, slug){
  const f = join(OUT_DIR, `agentic-dba-iris-${slug}.png`);
  await page.screenshot({path:f});
  shotCount++;
  log("Captured:",f);
}

async function sendCommand(term, cmd){
  const xterm = term.locator('.xterm-screen');
  await xterm.click({force:true});
  await sleep(200);
  await term.keyboard.type(cmd);
  await term.keyboard.press('Enter');
  await sleep(3000);
}

async function main(){
  ensureDir(OUT_DIR);
  log("Output:",OUT_DIR);
  
  const browser = await chromium.launch({headless:false,args:['--force-dark-mode']});
  const ctx = await browser.newContext({
    colorScheme: 'dark',
    viewport: {width: WIDTH, height: HEIGHT},
    locale: 'en-US',
    httpCredentials: { username: 'opencode', password: 'opencode' }
  });
  
  const term = await ctx.newPage();
  await term.goto(TTYD_URL,{waitUntil:'networkidle',timeout:60000});
  log("ttyd loaded, waiting...");
  await sleep(3000);
  await shoot(term,'01-ttyd-loaded');
  
  await term.keyboard.press('Escape');
  await sleep(500);
  await shoot(term,'02-terminal-ready');
  
  // Use iris-agentic-dev commands directly
  const cmds = [
    {slug:'03-iris-info-ns', cmd:'iris-agentic-dev tool iris_info --args \'{"what": "namespace"}\''},
    {slug:'04-iris-servers', cmd:'iris-agentic-dev iris_servers'},
    {slug:'05-check-config', cmd:'iris-agentic-dev check_config'},
    {slug:'06-iris-global', cmd:'iris-agentic-dev tool iris_global --args \'{"action": "list", "global_name": "^PatientDados"}\''},
  ];
  
  for(const {slug, cmd} of cmds){
    log("Executing:",cmd);
    try {
      await sendCommand(term, cmd);
      await shoot(term,slug);
    } catch(e){ log("Error:",e.message); }
  }
  
  await browser.close();
  log("Done:",shotCount,"screenshots in",OUT_DIR);
}

main().catch(e=>{console.error("ERROR:",e);process.exit(1);});

// Additional use case specific commands
async function captureUseCases(term){
  // Use Case 1: Lock blocker
  log("Capturing Use Case 1: Lock blocker");
  await sendCommand(term, 'iris-agentic-dev tool iris_global --args \'{"action": "get", "global_name": "^PatientDados(MRN12345)"}\''');
  await shoot(term,'uc1-lock-data');
  
  // Use Case 2: Fragmented index
  log("Capturing Use Case 2: Fragmented index");
  await sendCommand(term, 'iris-agentic-dev tool iris_global --args \'{"action": "list", "global_name": "^PacienteIdx", "max_nodes": 50001}\''');
  await shoot(term,'uc2-fragmented-index');
  
  // Use Case 3: Audit trail
  log("Capturing Use Case 3: Audit trail");
  await sendCommand(term, 'iris-agentic-dev tool iris_query --args \'{"query": "SELECT COUNT(*) as cnt FROM ^%SYS.Audit"}'\'');
  await shoot(term,'uc3-audit-count');
  
  // Capability matrix
  log("Capturing capability matrix");
  await sendCommand(term, 'iris-agentic-dev capability-matrix');
  await shoot(term,'uc3-capability-matrix');
}

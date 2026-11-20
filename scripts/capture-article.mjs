#!/usr/bin/env node
import { fileURLToPath } from "url";
import { dirname, join } from "path";
import { existsSync, mkdirSync } from "fs";
import { chromium } from "playwright";

const OUT_DIR = "/home/jose/dev/article-agent/repos/agentic-dba-iris/tools/tui-capture/article-screenshots";
const WIDTH = 1324;
const HEIGHT = 736;
const TTYD_URL = "http://localhost:7694/";

let shotCount = 0;

function log(...a){console.log(`[${new Date().toISOString().slice(11,19)}]`,...a);}
function sleep(ms){return new Promise(r=>setTimeout(r,ms));}
function ensureDir(p){if(!existsSync(p))mkdirSync(p,{recursive:true});}

async function shoot(page, slug){
  const f = join(OUT_DIR, `${slug}.png`);
  await page.screenshot({path:f});
  shotCount++;
  log("Captured:",f);
}

async function sendCommand(term, cmd){
  const xterm = term.locator(".xterm-screen");
  await xterm.click({force:true});
  await sleep(200);
  await term.keyboard.type(cmd);
  await term.keyboard.press("Enter");
  await sleep(3000);
}

async function main(){
  ensureDir(OUT_DIR);
  log("Output:",OUT_DIR);
  
  const browser = await chromium.launch({headless:false,args:["--force-dark-mode"]});
  const ctx = await browser.newContext({
    colorScheme: "dark",
    viewport: {width: WIDTH, height: HEIGHT},
    locale: "en-US",
    httpCredentials: { username: "opencode", password: "opencode" }
  });
  
  const term = await ctx.newPage();
  await term.goto(TTYD_URL,{waitUntil:"networkidle",timeout:60000});
  log("ttyd loaded, waiting...");
  await sleep(3000);
  await shoot(term,"01-ttyd-loaded");
  
  await term.keyboard.press("Escape");
  await sleep(500);
  await shoot(term,"02-terminal-ready");
  
  // Use Case 1: Lock blocker
  log("UC1: Checking lock blocker data...");
  await sendCommand(term, "iris-agentic-dev tool iris_global --args '{\"action\": \"get\", \"global_name\": \"^PatientDados(MRN12345)\"}'");
  await shoot(term,"03-uc1-lock-data");
  
  // Use Case 2: Fragmented index
  log("UC2: Checking fragmented index...");
  await sendCommand(term, "iris-agentic-dev tool iris_global --args '{\"action\": \"list\", \"global_name\": \"^PacienteIdx\", \"max_nodes\": 500000}'");
  await shoot(term,"04-uc2-fragmented-index");
  
  // Use Case 3: Audit trail
  log("UC3: Checking audit trail...");
  await sendCommand(term, "iris-agentic-dev tool iris_global --args '{\"action\": \"get\", \"global_name\": \"^%SYS.Audit(908)\"}'");
  await shoot(term,"05-uc3-audit-log");
  
  // Capability matrix
  log("UC3: Capability matrix...");
  await sendCommand(term, "iris-agentic-dev capability-matrix");
  await shoot(term,"06-uc3-capability-matrix");
  
  await browser.close();
  log("Done:",shotCount,"screenshots in",OUT_DIR);
}

main().catch(e=>{console.error("ERROR:",e);process.exit(1);});

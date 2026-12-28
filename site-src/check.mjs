// Check the page: serve it as GitHub Pages does, follow its links, and look at it in Chrome.
// usage: node check.mjs [SITE [SHOTS]]     SITE: ../site beside this file, where left out
//                                          SHOTS: a folder for pictures of the page, to look at yourself
// Needs Node.js 22 or later and Chrome: google-chrome in PATH, or named by the variable CHROME.
// Every line must begin with "ok", and the last one be "all ok". Links that lead elsewhere are listed, not opened.
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import http from "node:http";
import { tmpdir } from "node:os";
import { extname, join, resolve } from "node:path";

const site = resolve(process.argv[2] ?? join(import.meta.dirname, "../site")), shots = process.argv[3];
const under = "/emacs-as-harness/", wait = ms => new Promise(r => setTimeout(r, ms));
let bad = 0;
const say = (ok, ...words) => { if (!ok) bad++; console.log(ok ? "ok " : "BAD", ...words); };

const types = { ".html": "text/html", ".css": "text/css", ".svg": "image/svg+xml", ".webp": "image/webp" };
const server = http.createServer((request, reply) => {
  const path = decodeURIComponent(new URL(request.url, "http://x").pathname);
  let file = join(site, path.slice(under.length));
  if (existsSync(file) && statSync(file).isDirectory()) file = join(file, "index.html");
  if (!path.startsWith(under) || !existsSync(file)) return reply.writeHead(404).end();
  reply.writeHead(200, { "content-type": types[extname(file)] ?? "application/octet-stream" }).end(readFileSync(file));
});
await new Promise(r => server.listen(0, "127.0.0.1", r));
const base = `http://127.0.0.1:${server.address().port}${under}`;

const home = mkdtempSync(join(tmpdir(), "check-"));
const chrome = spawn(process.env.CHROME ?? "google-chrome",
  ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${home}`, "--no-first-run", "--disable-background-networking", "about:blank"],
  { stdio: "ignore" });
const ended = new Promise(r => chrome.on("exit", r));
let socket, last = 0;
const answers = new Map(), seen = [];
const send = (method, params = {}) => new Promise((done, fail) => { answers.set(++last, [done, fail]); socket.send(JSON.stringify({ id: last, method, params })); });
const run = async expression => {
  const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
  return r.result.value;
};
const go = async url => {
  await send("Page.navigate", { url });
  do await wait(100); while (await run("document.readyState + location.href") !== "complete" + url);
};
try {
  const port = join(home, "DevToolsActivePort");
  for (let i = 0; !existsSync(port) || !readFileSync(port, "utf8").includes("\n"); i++) { if (i > 200) throw new Error("Chrome did not start"); await wait(100); }
  const tabs = await (await fetch(`http://127.0.0.1:${readFileSync(port, "utf8").split("\n")[0]}/json`)).json();
  socket = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r, no) => { socket.onopen = r; socket.onerror = no; });
  socket.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (m.id) { const [done, fail] = answers.get(m.id); answers.delete(m.id); m.error ? fail(new Error(m.error.message)) : done(m.result); }
    else if (m.method === "Network.requestWillBeSent") seen.push([0, m.params.request.url]);
    else if (m.method === "Network.responseReceived") seen.push([m.params.response.status, m.params.response.url]);
  };
  await send("Page.enable"); await send("Network.enable");

  // Every file is there, none comes from elsewhere, no picture is out of its shape, and nothing is too wide.
  for (const [width, height] of [[390, 844], [800, 1000], [1440, 900]]) for (const scheme of ["light", "dark"]) {
    await go("about:blank"); seen.length = 0;
    await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: width < 500 });
    await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: scheme }, { name: "prefers-reduced-motion", value: "reduce" }] });
    await go(base);
    const faults = await run(`(async () => {
      const images = [...document.images], faults = [];
      for (const i of images) { i.loading = "eager"; try { await i.decode(); } catch { faults.push("not shown: " + i.currentSrc); } }
      for (const i of images) { const r = i.getBoundingClientRect();
        if (Math.abs(r.width / r.height - i.naturalWidth / i.naturalHeight) > .02) faults.push("out of shape: " + i.currentSrc);
        const s = [...i.parentNode.querySelectorAll("source")].find(s => matchMedia(s.media).matches), sized = s?.hasAttribute("width") ? s : i;
        if (sized.getAttribute("width") != i.naturalWidth || sized.getAttribute("height") != i.naturalHeight) faults.push("width or height is not the picture's: " + i.currentSrc); }
      if (document.documentElement.scrollWidth > innerWidth) faults.push("too wide");
      return faults; })()`);
    for (const [status, url] of seen) if (status >= 400 || (!url.startsWith(base) && !/^(data|about):/.test(url))) faults.push(`${status} ${url}`);
    say(!faults.length, width, scheme, faults.join(", "));
    if (shots) {
      mkdirSync(shots, { recursive: true });
      const { cssContentSize: all } = await send("Page.getLayoutMetrics");
      const { data } = await send("Page.captureScreenshot", { captureBeyondViewport: true, clip: { x: 0, y: 0, width, height: all.height, scale: 1 } });
      writeFileSync(join(shots, `${width}-${scheme}.png`), Buffer.from(data, "base64"));
    }
  }

  // Links within the site lead somewhere, from the lesson too.
  const outside = new Set();
  for (const page of ["", "extend/"]) {
    await go(base + page); await wait(500);
    for (const link of new Set(await run(`[...document.querySelectorAll("a[href]")].map(a => a.href)`))) {
      if (!link.startsWith(base)) { outside.add(link); continue; }
      const reply = await fetch(link), id = new URL(link).hash.slice(1), text = await reply.text();
      say(reply.ok && (!id || text.includes(`id="${id}"`)), "/" + page, "->", link.replace(base, "/"));
    }
  }
  console.log("ok  not opened:", [...outside].join(" "));

  // Every picture is used, and no text names a home folder or an email address.
  const page = readFileSync(join(site, "index.html"), "utf8");
  for (const f of readdirSync(join(site, "pics"))) if (!page.includes(`pics/${f}`)) say(false, "not used:", f);
  for (const f of ["index.html", "style.css", "extend/index.html"]) {
    const found = readFileSync(join(site, f), "utf8").match(/\/home\/\w+|\b[\w.+-]+@[a-z][\w-]*\.[a-z]{2,}\b/g) ?? [];
    say(!found.length, f, "names no home folder and no email address", [...new Set(found)].join(" "));
  }
} catch (error) { say(false, error.message); }
finally {
  chrome.kill(); await ended; server.close();
  rmSync(home, { recursive: true, force: true, maxRetries: 5 });
}
console.log(bad ? `${bad} BAD` : "all ok");
process.exit(bad ? 1 : 0);

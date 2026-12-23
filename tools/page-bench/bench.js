// Page bench: opens resource pages in headless Chrome at several screen sizes, drives them into their states with the
// messages the game would send, and reports what is too small, off screen or only reachable with a mouse hover.
//   node --experimental-websocket bench.js --root <resources folder> --scenarios <file.js> --out <folder> [--only name]
// Chrome comes from CHROME (default: flatpak run com.google.Chrome). Pages load from https://<resource>/ like in the game:
// files from the resource folder, every other request (NUI callbacks) answers {}.
'use strict';
const fs = require('fs'), path = require('path'), { spawn } = require('child_process');
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const root = path.resolve(arg('root')), out = path.resolve(arg('out')), only = arg('only');
const scenarios = require(path.resolve(arg('scenarios')));
const sizes = (arg('sizes', '1280x800,1920x1080,3440x1440')).split(',').map((s) => s.split('x').map(Number));
const port = 9300 + Math.floor(Math.random() * 500);
// The profile in Chrome's own data folder: a flatpak Chrome sees neither /tmp nor most of the disk.
const profile = process.env.PROFILE || path.join(require('os').homedir(), '.var/app/com.google.Chrome', 'page-bench-' + process.pid);
fs.mkdirSync(profile, { recursive: true });
fs.mkdirSync(out, { recursive: true });
const measure = fs.readFileSync(path.join(__dirname, 'measure.js'), 'utf8');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.json': 'application/json', '.ogg': 'audio/ogg', '.webp': 'image/webp' };

const chromeCmd = (process.env.CHROME || 'flatpak run com.google.Chrome').split(' ');
const chrome = spawn(chromeCmd[0], [...chromeCmd.slice(1), '--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
    '--no-first-run', '--no-default-browser-check', '--disable-gpu', '--hide-scrollbars', '--mute-audio', '--disable-extensions', 'about:blank'], { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ws, nextId = 1; const pending = new Map(), listeners = [];
function send(method, params = {}, sessionId) {
    const id = nextId++;
    ws.send(JSON.stringify({ id, method, params, sessionId }));
    return new Promise((res, rej) => pending.set(id, { res, rej, method }));
}
async function connect() {
    for (let i = 0; i < 60; i++) {
        try { const v = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json(); return v.webSocketDebuggerUrl; } catch (e) { await sleep(500); }
    }
    throw new Error('Chrome did not start');
}
function serve(sessionId, ev) {
    const u = new URL(ev.request.url);
    const file = path.join(root, u.hostname, decodeURIComponent(u.pathname));
    if (file.startsWith(root + path.sep) && fs.existsSync(file) && fs.statSync(file).isFile()) {
        const body = fs.readFileSync(file).toString('base64');
        return send('Fetch.fulfillRequest', { requestId: ev.requestId, responseCode: 200, body,
            responseHeaders: [{ name: 'Content-Type', value: types[path.extname(file).toLowerCase()] || 'application/octet-stream' }, { name: 'Access-Control-Allow-Origin', value: '*' }] }, sessionId);
    }
    return send('Fetch.fulfillRequest', { requestId: ev.requestId, responseCode: 200, body: Buffer.from('{}').toString('base64'),
        responseHeaders: [{ name: 'Content-Type', value: 'application/json' }, { name: 'Access-Control-Allow-Origin', value: '*' }] }, sessionId);
}

(async () => {
    ws = new WebSocket(await connect());
    await new Promise((r) => ws.addEventListener('open', r));
    let session;
    ws.addEventListener('message', (m) => {
        const msg = JSON.parse(m.data);
        if (msg.id && pending.has(msg.id)) { const p = pending.get(msg.id); pending.delete(msg.id); msg.error ? p.rej(new Error(p.method + ': ' + msg.error.message)) : p.res(msg.result); return; }
        if (msg.method === 'Fetch.requestPaused') serve(msg.sessionId, msg.params).catch(() => { });
        for (const l of listeners) l(msg);
    });
    const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
    ({ sessionId: session } = await send('Target.attachToTarget', { targetId, flatten: true }));
    const S = (m, p) => send(m, p, session);
    await S('Page.enable'); await S('Runtime.enable');
    await S('Fetch.enable', { patterns: [{ urlPattern: 'https://*' }] });
    await S('Page.addScriptToEvaluateOnNewDocument', { source: 'window.GetParentResourceName = () => location.hostname; window.invokeNative = () => {};' });
    const errors = [];
    listeners.push((m) => { if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.exception?.description?.split('\n')[0] || m.params.exceptionDetails.text); });
    const report = [];
    for (const sc of scenarios) {
        if (only && !sc.name.startsWith(only)) continue;
        for (const [w, h] of sizes) {
            await S('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
            errors.length = 0;
            const loaded = new Promise((r) => { const l = (m) => { if (m.method === 'Page.loadEventFired') { listeners.splice(listeners.indexOf(l), 1); r(); } }; listeners.push(l); });
            await S('Page.navigate', { url: `https://${sc.resource}/${sc.page || 'html/index.html'}` });
            await Promise.race([loaded, sleep(8000)]);
            await sleep(300);
            for (const step of sc.steps || []) {
                if (step.post) await S('Runtime.evaluate', { expression: `window.postMessage(${JSON.stringify(step.post)}, '*')` });
                if (step.eval) await S('Runtime.evaluate', { expression: step.eval, awaitPromise: true });
                await sleep(step.wait || 150);
            }
            await sleep(sc.settle || 500);
            const r = await S('Runtime.evaluate', { expression: measure, returnByValue: true });
            const m = r.result.value || { error: r.exceptionDetails?.text };
            const shot = await S('Page.captureScreenshot', { format: 'png' });
            const file = `${sc.name}-${w}x${h}.png`;
            fs.writeFileSync(path.join(out, file), Buffer.from(shot.data, 'base64'));
            report.push({ name: sc.name, size: `${w}x${h}`, shot: file, errors: [...errors], ...m });
            process.stdout.write(`${sc.name} ${w}x${h}: small ${m.small?.length} outside ${m.outside?.length} tiny ${m.tiny?.length} hover ${m.hover?.length}${errors.length ? ' ERRORS ' + errors.length : ''}\n`);
        }
    }
    fs.writeFileSync(path.join(out, 'report.json'), JSON.stringify(report, null, 1));
    // Chrome closes itself (a kill reaches only flatpak's wrapper); the profile goes once it has exited.
    const exited = new Promise((r) => chrome.once('exit', r));
    send('Browser.close').catch(() => { });
    await Promise.race([exited, sleep(5000)]);
    chrome.kill();
    await sleep(500);
    fs.rmSync(profile, { recursive: true, force: true });
    process.exit(0);
})().catch((e) => { console.error(e); chrome.kill(); fs.rmSync(profile, { recursive: true, force: true }); process.exit(1); });

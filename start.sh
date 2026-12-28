#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
DIST_DIR="$PROJECT_DIR/dist"

/usr/bin/time -p test -f "$PROJECT_DIR/public/index.html"
/usr/bin/time -p npm install --ignore-scripts --no-audit --no-fund
/usr/bin/time -p node - "$PROJECT_DIR" "$DIST_DIR" "${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');
const [project, dist, metadata] = process.argv.slice(2);
fs.rmSync(dist, { recursive: true, force: true });
fs.mkdirSync(dist, { recursive: true });
fs.cpSync(path.join(project, 'public'), dist, { recursive: true });
const builtIndex = path.join(dist, 'index.html');
let html = fs.readFileSync(builtIndex, 'utf8');
const buildFixes = [
  ['keys.s?.55:0', 'keys.s ? .55 : 0'],
  ['keys.d?.02:0', 'keys.d ? .02 : 0'],
  ['keys.arrowdown?.02:0', 'keys.arrowdown ? .02 : 0'],
  ['groupPlanet=new THREE.Group()', 'const groupPlanet=new THREE.Group()'],
  ['planet&&groupPlanet.rotation.y+=.00005', 'if(planet)groupPlanet.rotation.y+=.00005'],
];
for (const [broken, corrected] of buildFixes) {
  if (html.includes(broken)) html = html.replace(broken, corrected);
  else if (!html.includes(corrected)) throw new Error(`Expected build normalization not found: ${broken}`);
}
fs.writeFileSync(builtIndex, html);
fs.mkdirSync(metadata, { recursive: true });
fs.writeFileSync(path.join(metadata, 'deployment-output.json'), JSON.stringify({ project, directory: dist }));
NODE

export PORT DIST_DIR
/usr/bin/time -p node - "$DIST_DIR" <<'NODE'
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(process.argv[2]);
const mime = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml' };
http.createServer((req, res) => {
  let pathname;
  try { pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname); }
  catch { res.writeHead(400).end('Bad request'); return; }
  let file = path.resolve(root, '.' + pathname);
  if (!file.startsWith(root + path.sep) && file !== root) { res.writeHead(403).end('Forbidden'); return; }
  try { if (fs.statSync(file).isDirectory()) file = path.join(file, 'index.html'); }
  catch { /* respond with a clear 404 below */ }
  fs.readFile(file, (err, body) => {
    if (err) { res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' }).end('Not found'); return; }
    res.writeHead(200, { 'content-type': mime[path.extname(file)] || 'application/octet-stream', 'cache-control': 'no-store' });
    res.end(body);
  });
}).listen(Number(process.env.PORT), '0.0.0.0', () => console.log(`Static build ${root} listening on ${process.env.PORT}`));
NODE

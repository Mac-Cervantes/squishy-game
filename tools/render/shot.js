// node shot.js out.png "?v=spawn"   (run by run.sh, which also serves this folder)
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const query = process.argv[3] || '';
  const size = { width: +(new URLSearchParams(query).get('w') || 1560), height: +(new URLSearchParams(query).get('h') || 720) };
  const p = await b.newPage({ viewport: size });
  p.on('console', m => console.log('console:', m.text())); p.on('pageerror', e => console.log('err:', e.message));
  await p.goto('http://localhost:8766/' + (process.argv[4] || 'index.html') + query);
  await p.waitForFunction('window.done', null, { timeout: 120000 });
  await p.screenshot({ path: process.argv[2] }); await b.close();
})();

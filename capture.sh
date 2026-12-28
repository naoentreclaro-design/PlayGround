#!/usr/bin/env bash
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${CAPTURE_URL:?Set CAPTURE_URL}" "${CAPTURE_DIR:?Set CAPTURE_DIR}"
mkdir -p "$CAPTURE_DIR"

cat > /tmp/farm-capture-$$.mjs <<'MJS'
import { createRequire } from 'node:module';
import { readFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';

const runtime = join(process.env.HOME, '.local/share/omgithub-playwright');
const require = createRequire(join(runtime, 'package.json'));
const { chromium } = require('playwright');
const config = JSON.parse(readFileSync(join(runtime, process.platform === 'darwin' ? 'metal.json' : 'linux.json'), 'utf8'));
if (process.platform === 'linux') process.env.DISPLAY ||= ':' + readFileSync(join(runtime, 'display'), 'utf8').trim();

const url = process.env.CAPTURE_URL;
const output = process.env.CAPTURE_DIR;
mkdirSync(output, { recursive: true });
let browser;
try {
  browser = await chromium.launch({ ...config.browser.launchOptions, timeout: 30000 }).catch(error => { throw Object.assign(error, { exitCode: 75 }); });
  for (const [name,width,height] of [['desktop',1440,900],['mobile',390,844]]) {
    const context = await browser.newContext({ viewport: { width, height } }).catch(error => { throw Object.assign(error, { exitCode: 75 }); });
    const page = await context.newPage();
    page.setDefaultTimeout(30000);
    const defects=[];
    page.on('pageerror', error => defects.push(error.message));
    page.on('response', response => { if (response.status() >= 400) console.log(`HTTP ${response.status()} ${response.url()}`); });
    page.on('console', msg => { if (msg.type() === 'error' && !msg.text().includes('404') && !msg.text().toLowerCase().includes('resource')) defects.push(msg.text()); });
    let response;
    try { response = await page.goto(url, { waitUntil:'load', timeout:45000 }); }
    catch (error) { throw Object.assign(error, { exitCode: 75 }); }
    if (!response || !response.ok()) {
      const status = response?.status() || 0;
      throw Object.assign(new Error(`HTTP ${status} loading ${url}`), { exitCode: [408,429,500,502,503,504].includes(status) ? 75 : 1 });
    }
    await page.waitForTimeout(2500);
    const visibleCanvas = await page.locator('canvas').first().isVisible().catch(() => false);
    if (!visibleCanvas) throw Object.assign(new Error('Rendered canvas is not visible'), { exitCode: 1 });
    await page.screenshot({ path: join(output, `final-${name}.png`), fullPage:true, timeout:30000 }).catch(error => { throw Object.assign(error, { exitCode: error.name === 'TimeoutError' || !browser.isConnected() ? 75 : 1 }); });
    if (defects.length) throw Object.assign(new Error(`Rendering/script defects: ${defects.join('; ')}`), { exitCode: 1 });
    await context.close();
  }
} catch (error) {
  console.error(error.message || error);
  process.exitCode = error.exitCode || 1;
} finally {
  await browser?.close().catch(error => { console.error(error.message || error); process.exitCode ||= 75; });
}
MJS

/usr/bin/time -p node "/tmp/farm-capture-$$.mjs"
status=$?
rm -f "/tmp/farm-capture-$$.mjs"
exit "$status"

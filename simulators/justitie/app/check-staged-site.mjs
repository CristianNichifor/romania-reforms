// Reuse this simulator's locked Vite + Chromium dependencies for the whole site.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from '@playwright/test';
import { preview } from 'vite';

const root = mkdtempSync(join(tmpdir(), 'reforms-candidate-'));
let server;
let browser;
try {
  execFileSync('tar', ['-xzf', join(process.argv[2], 'candidate.tar.gz'), '-C', root]);
  server = await preview({
    configFile: false,
    appType: 'mpa',
    build: { outDir: root },
    preview: { host: '127.0.0.1', port: 0, strictPort: true },
  });
  const { origin } = new URL(server.resolvedUrls.local[0]);
  browser = await chromium.launch();
  for (const route of ['', 'public-pay', 'administrative-reform', 'justitie', 'transport',
    'impozit-teren', 'deconcentrare', 'companii-stat']) {
    const page = await browser.newPage({ serviceWorkers: 'block' });
    const failures = [];
    await page.route('**/*', req =>
      new URL(req.request().url()).origin === origin ? req.continue() : req.abort());
    page.on('pageerror', err => failures.push(err.message));
    page.on('response', r => {
      if (r.status() >= 400) failures.push(r.status() + ' ' + r.url());
    });
    const path = '/romania-reforms/' + (route ? route + '/' : '');
    const response = await page.goto(origin + path, { waitUntil: 'networkidle' });
    assert.equal(response.status(), 200, path);
    await page.locator('h1').first().waitFor({ state: 'attached', timeout: 5000 });
    assert.equal(await page.locator('nav.rr-nav a').count(), 8, path);
    assert.deepEqual(failures, [], path + ': ' + failures.join(', '));
    console.log('ok', path);
    await page.close();
  }
} finally {
  await browser?.close();
  await server?.close();
  rmSync(root, { recursive: true, force: true });
}

import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile, readdir } from 'node:fs/promises';
import { createServer } from './index.js';

const app = createServer();
test.after(() => app.close());

test('production metadata and in-page links', async () => {
  const page = await app.inject('/');
  assert.equal(page.statusCode, 200);
  assert.match(page.body, /rel="canonical" href="https:\/\/gitbadges\.velox0\.com\/"/);
  for (const [,id] of page.body.matchAll(/href="#([^"]+)"/g)) {
    assert.ok(page.body.includes('id="' + id + '"'), id);
  }
  assert.equal((page.body.match(/<h3>/g) ?? []).length, 12);
});

test('all site assets load, including fonts and wallpaper', async () => {
  const files = await readdir('public', {recursive:true});
  const html = await readFile('public/index.html', 'utf8');
  const css = await readFile('public/style.css', 'utf8');
  const urls = [...html.matchAll(/(?:src|href)="(\/[^"]+)"/g), ...css.matchAll(/url\(([^)]+)\)/g)];
  for (const [,url] of urls) {
    assert.ok(files.includes(url.slice(1)), url);
    const response = await app.inject(url);
    assert.equal(response.statusCode, 200, url);
    assert.ok(response.rawPayload.length > 100);
  }
});

test('serve only public files', async () => {
  for (const path of ['/package.json','/.env','/index.js','/missing']) {
    const res = await app.inject(path);
    assert.equal(res.statusCode, 404);
    assert.match(res.body,/Page not found/);
  }
});

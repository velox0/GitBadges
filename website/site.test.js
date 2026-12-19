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
    // Preview binaries are injected from the private release at deploy time.
    if (url.startsWith('/downloads/') && !files.includes('downloads')) continue;
    assert.ok(files.includes(url.slice(1)), url);
    const response = await app.inject(url);
    assert.equal(response.statusCode, 200, url);
    if (url.endsWith('.sha256')) assert.match(response.body, /^[0-9a-f]{64}  GitBadges\.dmg\n$/);
    else assert.ok(response.rawPayload.length > 100);
  }
});

test('serve only public files', async () => {
  for (const path of ['/package.json','/.env','/index.js','/missing']) {
    const res = await app.inject(path);
    assert.equal(res.statusCode, 404);
    assert.match(res.body,/Page not found/);
  }
});

test('the download links match the files published by Actions', async () => {
  const {body} = await app.inject('/');
  const headers = await readFile('public/_headers', 'utf8');
  const links = [...body.matchAll(/href="(\/downloads\/[^"]+)" download/g)].map(match => match[1]);
  assert.deepEqual(links, ['/downloads/GitBadges.dmg', '/downloads/GitBadges.dmg.sha256']);
  for (const link of links) assert.ok(headers.includes('filename="' + link.split('/').pop() + '"'));
  assert.match(body, /hasn’t been notarized/);
});

test('the README badge and website follow the release that was downloaded', async t => {
  const { stampRelease } = await import('./release.js');
  const { copyFile, mkdtemp, rm } = await import('node:fs/promises');
  const { tmpdir } = await import('node:os');
  const { pathToFileURL } = await import('node:url');
  const temp = await mkdtemp(tmpdir() + '/gitbadges-site-');
  t.after(() => rm(temp, {recursive:true, force:true}));
  const root = pathToFileURL(temp + '/');
  for (const file of ['index.html', 'version.svg']) await copyFile('public/' + file, new URL(file, root));
  for (const [tag, label] of [['preview-4','preview 4'],['v1.0.0','v1.0.0'],['v12.3.45','v12.3.45']]) {
    await stampRelease(tag, root);
    const page = await readFile(new URL('index.html', root), 'utf8');
    const badge = await readFile(new URL('version.svg', root), 'utf8');
    assert.ok(page.includes('class="version">' + label + '</span>'));
    assert.ok(badge.includes('>' + label + '</text>'));
    assert.ok(badge.includes('GitBadges ' + label + '</title>'));
  }
  await assert.rejects(stampRelease('unexpected', root), /Unexpected release tag/);
});

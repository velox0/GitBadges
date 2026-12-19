import { readFile, writeFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

// Stamp both surfaces from the same release that supplied the verified DMG.
export function versionLabel(tag) {
  if (/^v\d+\.\d+\.\d+$/.test(tag)) return tag;
  if (/^preview-\d+$/.test(tag)) return tag.replace('-', ' ');
  throw new Error('Unexpected release tag');
}

export async function stampRelease(tag, root = new URL('./public/', import.meta.url)) {
  const label = versionLabel(tag);
  for (const file of ['index.html', 'version.svg']) {
    const url = new URL(file, root);
    const original = await readFile(url, 'utf8');
    const fields = file === 'index.html'
      ? /(<span class="version">)[^<]*(?=<\/span>)/g
      : /(<title id="title">GitBadges |<text id="version"[^>]*>)[^<]*/g;
    const expected = file === 'index.html' ? 1 : 2;
    if ([...original.matchAll(fields)].length !== expected) throw new Error('Missing version in ' + file);
    const stamped = original.replace(fields, '$1' + label);
    await writeFile(url, stamped);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await stampRelease(process.argv[2]);
}

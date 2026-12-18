const $ = (selector) => document.querySelector(selector);
const examples = [
  ['public','A','Today, 10:42',0],
  ['icons','A','Today, 10:42',1],
  ['star.svg','A','Today, 10:42',2],
  ['src','M','Today, 10:38',0],
  ['main.js','M','Today, 10:38',1],
  ['theme.css','M','Today, 10:20',1],
  ['index.html','AM','Today, 10:35',0],
  ['package.json','M','Today, 10:29',0],
  ['README.md','A','Today, 10:18',0],
  ['notes.txt','?','Today, 09:51',0],
  ['.env.local','−','Yesterday, 17:12',0]
].map(([name, code, date, level], id, all) => ({
  name, code, date, level, id, folder: all[id+1]?.[3] > level
}));
const help = {
  A: ['Added and staged', 'This new file is ready to commit.'],
  M: ['Modified', 'These edits haven’t been staged yet.'],
  AM: ['Added, then modified', 'Staged as a new file, then edited again.'],
  '?': ['Untracked', 'Git isn’t tracking this file yet.'],
  '−': ['Ignored', 'An ignore rule excludes this file.']
};
const folders = {
  A: ['Staged addition inside', 'A new file in this folder is ready to commit.'],
  M: ['Modified files inside', 'Child changes appear on parent folders.']
};
function badge(code) {
  const classes = { A:'a', M:'m', '?':'q', '−':'minus' };
  if (code === 'AM') return '<span class="badge double staged"><span class="a">A</span><span class="m">M</span></span>';
  return '<span class="badge ' + classes[code] + (code === 'A' ? ' staged' : '') + '">' + code + '</span>';
}
function icon(file) {
  if (file.folder) {
    const arrow = grid ? '' : '<svg class="icon"><use href="#chev"/></svg>';
    return arrow + '<img class="folder" src="/folder.svg" alt="" draggable="false">';
  }
  const labels = {
    html:['#f05b2d','&lt;/&gt;'], json:['#e7960a','{ }'], md:['#3683ca','M↓'],
    txt:['#8290a2','≡'], local:['#778390','⚙'], js:['#e4a400','JS'], css:['#4275ed','#'], svg:['#9b5ae9','✦']
  };
  const [color, label] = labels[file.name.split('.').pop()];
  return '<svg class="doc" viewBox="0 0 24 26" aria-hidden="true"><path d="M4 1h10l6 6v16q0 2-2 2H4q-2 0-2-2V3q0-2 2-2" fill="#fff" stroke="#cbd3df"/><path d="M14 1v6h6" fill="#e6edf6" stroke="#cbd3df"/><rect x="3" y="9" width="19" height="13" rx="3" fill="' + color + '"/><text x="12.5" y="19" text-anchor="middle" font-weight="bold" fill="white" font-size="10">' + label + '</text></svg>';
}
const expanded = new Set();
const files = $('#files');
const input = $('#filter input');
let selected = examples[6];
let grid = false;
let directory = null;
const parents = [];
for (const file of examples) {
  file.parent = parents[file.level - 1] ?? null;
  parents[file.level] = file;
}

function ancestors(file) {
  const path = [];
  for (let p = file.parent; p; p = p.parent) path.unshift(p);
  return path;
}

function select(file) {
  selected = file;
  for (const row of files.querySelectorAll('button')) {
    row.setAttribute('aria-pressed', String(+row.dataset.id === file.id));
  }
  const [title, detail] = (file.folder ? folders : help)[file.code];
  $('#filename').textContent = [...ancestors(file), file].map(f => f.name).join(' › ');
  $('#sample').innerHTML = badge(file.code);
  $('#meaning').textContent = title;
  $('#explanation').textContent = detail;
}

function navigate(folder, returning = false) {
  directory = folder;
  if (!$("#filter").hidden) { input.value = ""; search(false); }
  render();
  files.scrollTop = 0;
  const target = returning ? selected : examples.find(file => file.parent === directory);
  if (target) {
    select(target);
    files.querySelector('[data-id="' + target.id + '"]')?.focus({preventScroll:true});
  }
}

function render() {
  const query = input.value.toLowerCase().trim();
  $('#current').textContent = directory?.name ?? 'Orbit';
  $('#back').hidden = !directory;
  files.replaceChildren();
  for (const file of examples) {
    const path = ancestors(file);
    const depth = directory ? path.indexOf(directory) + 1 : 0;
    if (query) {
      if (!file.name.toLowerCase().includes(query)) continue;
    } else if (grid) {
      if (file.parent !== directory) continue;
    } else if ((directory && !depth) || !path.slice(depth).every(p => expanded.has(p.id))) continue;

    const button = document.createElement('button');
    button.className = 'file level' + (query ? 0 : file.level - depth);
    button.dataset.id = file.id;
    if (file.folder && !grid) button.setAttribute('aria-expanded', String(expanded.has(file.id)));
    if (file.folder && grid) button.title = 'Double-click to open ' + file.name;
    button.innerHTML = '<span class="name">' + icon(file) + '<span>' + file.name + '</span>' + badge(file.code)
      + '</span><span class="date">' + file.date + '</span>';
    button.onclick = event => {
      select(file);
      if (!file.folder) return;
      if (grid) {
        if (event.pointerType === 'touch' || event.detail === 0) navigate(file);
        return;
      }
      if (query) {
        directory = file.parent;
        expanded.add(file.id);
        search(false);
      } else {
        if (expanded.has(file.id)) expanded.delete(file.id); else expanded.add(file.id);
        render();
      }
      files.querySelector('[data-id="' + file.id + '"]')?.focus({preventScroll:true});
    };
    if (grid && file.folder) button.ondblclick = () => navigate(file);
    files.append(button);
  }
  if (!files.childElementCount) files.innerHTML = '<p class="empty">No matching files</p>';
  select(selected);
}

function setView(useGrid) {
  if (useGrid && !grid) directory = selected.parent;
  grid = useGrid;
  $('.finder').classList.toggle('grid',grid);
  $('#icons').setAttribute('aria-pressed',String(grid));
  $('#rows').setAttribute('aria-pressed',String(!grid));
  render();
}
$('#icons').onclick = () => setView(true);
$('#rows').onclick = () => setView(false);
$('#back').onclick = () => {
  if (!directory) return;
  selected = directory;
  navigate(directory.parent, true);
};
function search(show) {
  $('#filter').hidden = !show;
  $('#find').setAttribute('aria-expanded',String(show));
  $('#find').setAttribute('aria-label', show ? 'Close search' : 'Search files');
  if (!show && input.value) directory = selected.parent;
  input.value = '';
  if (show) input.focus({preventScroll:true});
  render();
}
$('#find').onclick = () => search($('#filter').hidden);
input.oninput = render;
input.onkeydown = event => {
  if (event.key === 'Escape') { search(false); $('#find').focus({preventScroll:true}); }
};
render();

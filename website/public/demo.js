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
  if (file.folder) return '<svg class="icon"><use href="#chev"/></svg><svg class="folder"><use href="#folder"/></svg>';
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
let timer;
function render() {
  const query = input.value.toLowerCase().trim();
  let depth = 0;
  files.replaceChildren();
  for (const file of examples) {
    if (query ? !file.name.toLowerCase().includes(query) : file.level > depth) continue;
    const open = expanded.has(file.id);
    depth = file.level + (open ? 1 : 0);
    const button = document.createElement('button');
    button.className = 'file level' + file.level;
    button.dataset.id = file.id;
    button.setAttribute('aria-pressed', String(file === selected));
    if (file.folder) button.setAttribute('aria-expanded', String(open));
    button.innerHTML = '<span class="name">' + icon(file) + '<span>' + file.name + '</span>' + badge(file.code)
      + '</span><span class="date">' + file.date + '</span>';
    button.onclick = () => {
      stop();
      if (file.folder) {
        if (input.value) {
          input.value = '';
          selected = file;
          revealSelection();
        }
        if (open) expanded.delete(file.id); else expanded.add(file.id);
      }
      selected = file;
      render();
      $('[data-id="' + file.id + '"]').focus({preventScroll:true});
    };
    files.append(button);
  }
  if (!files.childElementCount) files.innerHTML = '<p class="empty">No matching files</p>';
  const [title, detail] = (selected.folder ? folders : help)[selected.code];
  $('#filename').textContent = selected.name;
  $('#sample').innerHTML = badge(selected.code);
  $('#meaning').textContent = title;
  $('#explanation').textContent = detail;
}
function setView(grid) {
  $('.finder').classList.toggle('grid',grid);
  $('#icons').setAttribute('aria-pressed',String(grid));
  $('#rows').setAttribute('aria-pressed',String(!grid));
}
$('#icons').onclick = () => setView(true);
$('#rows').onclick = () => setView(false);
function revealSelection() {
  let depth = selected.level;
  for (let i = selected.id - 1; i >= 0 && depth; i--) {
    if (examples[i].level < depth) {
      expanded.add(i);
      depth = examples[i].level;
    }
  }
}
function search(show) {
  $('#filter').hidden = !show;
  $('#find').setAttribute('aria-expanded',String(show));
  $('#find').setAttribute('aria-label', show ? 'Close search' : 'Search files');
  input.value = '';
  if (show) input.focus({preventScroll:true});
  else revealSelection();
  render();
}
$('#find').onclick = () => { stop(); search($('#filter').hidden); };
input.oninput = render;
input.onkeydown = event => {
  if (event.key === 'Escape') { search(false); $('#find').focus({preventScroll:true}); }
};
function stop() {
  clearInterval(timer);
  timer = null;
  $('#tour use').setAttribute('href','#play');
  $('#tour span').textContent = 'Play demo';
}
$('#tour').onclick = () => {
  if (timer) return stop();
  search(false);
  setView(false);
  expanded.clear();
  if (matchMedia('(max-width: 850px)').matches) $('.actions').scrollIntoView({block:'start'});
  $('#tour use').setAttribute('href','#pause');
  $('#tour span').textContent = 'Stop demo';
  const sequence = [9,8,6,3,4,10,6];
  function advance() {
    selected = examples[sequence.shift()];
    if (selected.id === 3) expanded.add(3);
    if (selected.id === 10) expanded.clear();
    render();
    files.scrollTop = 0;
    if (!sequence.length) stop();
  }
  advance();
  timer = setInterval(advance, 2600);
};
render();

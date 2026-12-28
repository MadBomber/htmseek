// The frame around the views: the rail, the address, ⌘K, the focus chip and
// the drawer. A view is a module in views/ with
//
//   export const title = 'Graph';
//   export async function mount(root, ctx) { … }   // ctx: { params, signal, on, after }
//   export function unmount() { … }                // optional
//
// ctx.params  the address's query (#/graph?topic=3)    ctx.signal  aborted when the view is left
// ctx.on      bus.on that stops by itself              ctx.after(fn)  run fn when the view is left
import { get, manifest, refresh, scoped, signedIn } from './api.js';
import { state, on, focus, select } from './bus.js';
import { h, mark, plural, shorten } from './ui.js';
import { openPalette } from './components/palette.js';

const VIEWS = {
  overview: { name: 'Overview' },
  graph: { name: 'Graph' },
  knowledge: { name: 'Knowledge' },
  observatory: { name: 'Charts' },
  search: { name: 'Search' },
  ask: { name: 'Ask' },
  memory: { name: 'Memory' }
};

// These say by themselves what they need
const OPEN_WHEN_EMPTY = new Set(['memory']);

const $ = id => document.getElementById(id);
const stage = $('stage'), drawer = $('drawer');
let current = null;
// On a phone the drawer covers the view. It makes way when a view is opened, and
// stays away when that view selects the thing its own address names.
const covers = matchMedia('(max-width: 700px)');
let arriving = null;
stage.addEventListener('pointerdown', () => { arriving = null; }, { capture: true });

// The rail itself comes from the server (app/views/shared/_rail)

function leave() {
  if (!current) return;
  current.controller.abort();
  current.left.forEach(run => run());
  current.module?.unmount?.();
  current = null;
}

async function show() {
  const [path, query] = location.hash.replace(/^#\//, '').split('?');
  const name = VIEWS[path] ? path : 'overview';
  leave();
  arriving = new URLSearchParams(query);
  if (covers.matches) drawer.hidden = true;
  const mine = current = { controller: new AbortController(), left: [] };
  for (const link of document.querySelectorAll('#rail a.view')) link.toggleAttribute('aria-current', link.id === `rail-${name}`);
  document.title = [VIEWS[name].name, manifest.collection?.name, 'HTMseek'].filter(Boolean).join(' · ');
  const root = h(`div.view.view-${name}`);
  stage.replaceChildren(root);
  stage.scrollTop = 0;
  try {
    if (!OPEN_WHEN_EMPTY.has(name) && !(await get('/api/status', { keep: true })).articles) { if (current === mine) welcome(root); return; }
    await style(name);
    const module = await import(`./views/${name}.js`);
    if (current !== mine) return;
    mine.module = module;
    await module.mount(root, {
      params: new URLSearchParams(query), signal: mine.controller.signal,
      on: (event, handler) => mine.left.push(on(event, handler)), after: run => mine.left.push(run)
    });
  } catch (error) {
    if (error.name === 'AbortError' || current !== mine) return;
    console.error(error);
    root.replaceChildren(h('div.empty', { role: 'alert' }, h('h2', `${VIEWS[name].name} did not open`), h('p', error.message), h('button.btn', { onclick: show }, 'Try again')));
  }
}

// The first visit of all: there is no article to draw
function welcome(root) {
  root.replaceChildren(h('div.empty', h('h2', 'There is nothing here yet'),
    h('p', signedIn ? 'Add a source. Its documents appear here as they are read, about one a minute.' : 'Its documents come from sources. Sign in to add the first one.'),
    h('a.btn.primary', { href: scoped('/sources') }, signedIn ? 'Go to the sources' : 'Sign in')));
}

function style(name) {
  const id = `style-${name}`;
  if ($(id)) return undefined;
  return new Promise(done => document.head.append(Object.assign(document.createElement('link'), { id, rel: 'stylesheet', href: `/css/${name}.css`, onload: done, onerror: done })));
}

// ── focus ──
on('focus', now => $('focus').replaceChildren(...(now ? [h('div.focus-chip', mark('article'),
  h('span', `${plural(now.ids.size, 'article')} lit${now.label ? `: ${shorten(now.label, 60)}` : ''}`),
  h('button.btn.bare.icon', { 'aria-label': 'Stop lighting these up', onclick: () => focus(null) }, '×'))] : [])));

// ── drawer ──
on('selection', async now => {
  if (!now) { drawer.hidden = true; drawer.replaceChildren(); return; }
  const named = arriving?.get(now.kind) === String(now.id);
  arriving = null;
  if (named && covers.matches) return;
  drawer.hidden = false;
  await style('drawer');
  const { show: fill } = await import('./components/drawer.js');
  if (state.selection === now) fill(drawer, now);
});

// ── keys ──
$('palette-open').addEventListener('click', openPalette);
addEventListener('keydown', event => {
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') { event.preventDefault(); openPalette(); }
  else if (event.key === '/' && !event.target.closest('input, textarea, select, [contenteditable]')) { event.preventDefault(); openPalette(); }
  else if (event.key === 'Escape' && !document.querySelector('dialog[open]') && state.selection) select(null);
});

// ── links ──
// The address of the skip link is a place on the page, not a view. A link to
// where one already is changes no address, but still shows its thing again.
document.addEventListener('click', event => {
  const to = event.target.closest?.('a[href^="#"]')?.getAttribute('href');
  if (!to || event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey) return;
  if (to === '#stage') { event.preventDefault(); stage.focus(); } else if (to === location.hash && to.includes('?')) show();
});

addEventListener('hashchange', show);
export const status = get('/api/status', { keep: true });
export const reread = async () => { refresh(); await show(); };

// ── a reload in this tab brings back what was lit and what was open ──
const KEPT = `htmseek-kept-${manifest.collection?.slug}`;
function keep() {
  const { selection, focus: lit } = state;
  try { sessionStorage.setItem(KEPT, JSON.stringify({ selection, focus: lit && { ids: [...lit.ids], label: lit.label } })); } catch { /* private mode: nothing is kept */ }
}
function restore() {
  let kept = null;
  try { kept = JSON.parse(sessionStorage.getItem(KEPT)); } catch { /* nothing readable was kept */ }
  if (kept?.focus) focus(kept.focus.ids, kept.focus.label);
  // An address that names a thing chooses it itself
  if (kept?.selection && !covers.matches && !/[?&](article|entity|tag|topic|proposition|q)=/.test(location.hash)) select(kept.selection.kind, kept.selection.id);
}
restore();
on('focus', keep);
on('selection', keep);
show();

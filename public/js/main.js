// The frame around the views: the rail, the address, ⌘K and the drawer. A view is a module in views/ with
//
//   export const title = 'Search';
//   export async function mount(root, ctx) { … }   // ctx: { params, signal, on, after }
//   export function unmount() { … }                // optional
//
// ctx.params  the address's query (#/knowledge?entity=3)    ctx.signal  aborted when the view is left
// ctx.on      bus.on that stops by itself              ctx.after(fn)  run fn when the view is left
// ctx.empty()  says that the collection has nothing yet, in place of the view
//
// The search has more in its address, and is told of each change by state.js instead of being mounted again.
import { get, manifest, refresh, scoped, signedIn } from './api.js';
import { moved } from './ask/moved.js';
import { choose, state, on, select } from './bus.js';
import { forget, now as address, watch } from './state.js';
import { searchFor } from './graph/old_address.js';
import { h } from './ui.js';
import { openPalette } from './components/palette.js';

const VIEWS = {
  start: { name: 'Start' },
  knowledge: { name: 'Knowledge' },
  search: { name: 'Search' },
  compare: { name: 'Compare searches' },
  memory: { name: 'Memory' },
  forgotten: { name: 'Forgotten documents' }
};

// These say themselves when there is nothing, and need not wait for the whole collection to be read
const OPEN_WHEN_EMPTY = new Set(['start', 'memory', 'search', 'forgotten']);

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
  const { view } = address(), query = location.hash.split(/\?(.*)/s)[1];
  // Where the ways to search of plugins were
  if (view === 'search' && new URLSearchParams(query).has('in')) { location.replace(`#/compare?${query}`); return; }
  if (view === 'observatory') { location.replace('#/search/charts'); return; } // where the charts were
  // Links to the graph of all of them, which is now a tab of the search
  if (view === 'graph') { location.replace(searchFor(new URLSearchParams(query))); return; }
  if (view === 'ask') { location.replace(moved(query)); return; } // a tab of the search now
  const name = VIEWS[view] ? view : 'start';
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
      on: (event, handler) => mine.left.push(on(event, handler)), after: run => mine.left.push(run), empty: () => welcome(root)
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
  if (to === '#stage') { event.preventDefault(); stage.focus(); } else if (to === location.hash && to.includes('?') && address().view !== 'search') show();
});

// A document that is open in the search is in the address
function opened(now, before) {
  if (now.open !== before.open) choose(now.open && 'article', now.open);
}
watch((now, before) => {
  if (now.view !== 'search' || before.view !== 'search') show();
  opened(now, before);
});
export const reread = async () => { refresh(); forget(); await show(); };

show();
opened(address(), { open: null });

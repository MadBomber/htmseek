// Search: the documents that match, and the ways to look at them. This is the
// frame: the field, the trail of what narrows, how many there are, and the
// tabs. Its parts are modules in search/ with
//
//   export function mount(element, { signal, state })   // once. state: js/state.js, the only one who knows the search
//   export function update({ query, answer, tab })      // on each change. answer: of api/results, null while it is on its way
//   export function unmount()                           // optional
//
// Only the module of the open tab is loaded.
import { manifest } from '../api.js';
import { add, viewsOf } from '../components/extensions.js';
import { panelAddress } from '../search/panels.js';
import { chips } from '../search/trail.js';
import * as state from '../state.js';
import { capital, count, h } from '../ui.js';

export const title = 'Search';

const TABS = { results: 'Results', charts: 'Distributions', graph: 'Graph', ask: 'Ask' };
const DOCUMENTS = manifest.wording?.documents || 'documents';

/** "57 of 471 documents" */
export const howMany = ({ total, exact, of }) => [h('b.num', exact ? count(total) : `${count(total)} or more`), ` of ${count(of)} ${DOCUMENTS}`];

export async function mount(root, ctx) {
  const { query: first } = state.now(), { signal } = ctx, address = reader(state);
  address.read();

  const input = h('input.field', { type: 'search', name: 'q', placeholder: `Search ${manifest.collection?.name ?? ''}`, 'aria-label': 'Words', autocomplete: 'off', maxLength: 300 });
  const form = h('form.words', { role: 'search', onsubmit: event => { event.preventDefault(); state.go({ query: state.now().query.search(input.value) }); } }, input, h('button.btn.primary', { type: 'submit' }, 'Search'));
  const column = h('aside.column', { 'aria-label': 'Narrow the search' }), others = h('div.others');
  const trail = h('div.trail'), total = h('p.total', { 'aria-live': 'polite' }), said = h('p.said', { role: 'status' }), tabs = h('nav.tabs', { 'aria-label': 'Ways to look at them' });
  const start = h('div'), stage = h('div.tab'), foot = h('p.foot');
  root.append(h('div.search', h('div.side', column, others), h('section.main', form, trail, total, said, start, tabs, stage, foot)));

  const parts = [[await import('../search/column.js'), column], [await import('../search/start.js'), start]];
  if (signal.aborted) return;
  for (const [part, element] of parts) part.mount(element, { signal, state });
  const tab = opener(stage, signal), extensions = beside(others);
  ctx.after(() => { tab.leave(); extensions.leave(); parts.forEach(([part]) => part.unmount?.()); });

  // answer: null while it is on its way. note: what to say meanwhile
  function draw(answer, note = '') {
    const { query, tab: open } = state.now(), given = { query, answer, tab: open };
    if (answer?.of === 0) return ctx.empty();
    trail.replaceChildren(...chips(query, answer, state));
    total.replaceChildren(...(answer ? howMany(answer) : ['Searching…']));
    said.textContent = [note || remarks(answer).join(' '), address.said()].filter(Boolean).join(' ');
    const waiting = answer ? note && 'more' : 'all'; // all: nothing of what is shown is of this search
    waiting ? root.setAttribute('data-waiting', waiting) : root.removeAttribute('data-waiting');
    root.setAttribute('aria-busy', String(Boolean(waiting)));
    tabs.replaceChildren(...Object.entries(TABS).map(([name, text]) => h('a', { href: state.href({ tab: name }), 'aria-current': name === open && 'page' }, text)));
    foot.replaceChildren(h('a', { href: `#/compare?${new URLSearchParams(query.words ? { q: query.words } : {})}` }, 'Compare what each way to search finds'));
    for (const [part] of parts) part.update(given);
    extensions.update(given);
    return tab.update(given);
  }

  const refresh = rounds(state, {
    signal, draw,
    failed(error) {
      root.removeAttribute('data-waiting');
      root.removeAttribute('aria-busy');
      total.replaceChildren();
      said.textContent = '';
      stage.replaceChildren(h('div.empty', { role: 'alert' }, h('p', error.message), h('button.btn', { type: 'button', onclick: () => { tab.leave(); refresh(); } }, 'Try again')));
    }
  });

  state.watch((now, before) => {
    if (now.view !== 'search') return;
    const unreadable = address.read();
    if (!now.query.equals(before.query)) input.value = now.query.words ?? '';
    else if (now.tab === before.tab && !unreadable) return;
    refresh();
  }, { signal });
  input.value = first.words ?? '';
  await refresh();
  if (first.isEmpty && matchMedia('(pointer: fine)').matches) input.focus({ preventScroll: true });
}

/** Brings the address into the form that all have, and knows what of it could not be read. That is
 *  said until the search is another one. read() is for every change, and returns whether something was lost */
export function reader(state) {
  let lost = [], last = null;
  return {
    read() {
      const { query } = state.now(), { dropped } = query;
      if (dropped.length || !query.equals(last)) lost = dropped;
      last = query;
      state.go({}, { replace: true }); // tells of itself, and then nothing is dropped
      return dropped.length > 0;
    },
    said() {
      return [
        lost.length > 0 && `Part of this address could not be read, and was left out: ${lost.join(', ')}`,
        last?.isFull && 'A search can have at most 20 filters. Take one away to add another.'
      ].filter(Boolean).join('. ');
    }
  };
}

/** Asks for the present query and draws what comes. A round that was overtaken draws nothing any more,
 *  however late its answer comes.
 *  @param draw(answer, note)  answer: null while it is on its way. note: what to say meanwhile */
export function rounds(state, { draw, failed, signal }) {
  let turn = 0;
  return async function refresh() {
    const mine = ++turn, { query } = state.now(), late = () => mine !== turn || signal.aborted;
    try {
      draw(null);
      // The words alone are quick. They are shown while a model reads
      if (query.meaning && query.words) {
        const words = await state.ask('/api/results', query.byMeaning(false));
        if (late()) return;
        draw(words, 'Looking for what is close in meaning…');
      }
      const answer = await state.results();
      if (!late()) await draw(answer);
    } catch (error) { if (error.name !== 'AbortError' && !late()) failed(error); }
  };
}

/** What has to be said of an answer, in sentences */
export function remarks(answer) {
  if (!answer) return [];
  const { unknown, meaning, total, listed, exact } = answer;
  return [
    unknown.length > 0 && 'Something this search narrows by is not known here, so nothing can match.',
    meaning.trouble && `Only the words were searched. ${meaning.trouble}`,
    total > listed ? `The first ${count(listed)} are listed. Narrow the search to see the rest.` : !exact && 'There may be more than are counted here. Narrow the search to find them.'
  ].filter(Boolean);
}

/** The module of the open tab. Another tab takes the place of the one before */
export function opener(stage, signal, load = name => import(`../search/tabs/${name}.js`)) {
  let open = null;
  const leave = () => { open?.module?.unmount?.(); open = null; stage.replaceChildren(); };
  return {
    leave,
    async update(given) {
      if (open?.name === given.tab) open.given = given; // it may still be loading, and then takes the latest
      else {
        leave();
        const mine = open = { name: given.tab, module: null, given };
        const module = await load(given.tab);
        if (open !== mine || signal.aborted) return;
        const element = h(`div.${given.tab}`);
        stage.replaceChildren(element);
        module.mount(element, { signal, state });
        mine.module = module;
      }
      open.module?.update(open.given);
    }
  };
}

/** What plugins add below the column. A script that cannot be told of a change is from before there
 *  was a column: it has a page of its own. */
function beside(element) {
  const shown = [];
  let given = {}, gone = false;
  const ways = h('p');
  for (const view of viewsOf('search_panel')) {
    import(view.script).then(script => {
      if (gone) return;
      if (!script.update) { ways.append(h('a', { href: panelAddress(view.id, state.now().query.words ?? '') }, view.title)); ways.isConnected || element.append(h('h3', 'Other ways to search'), ways); return; }
      const place = h('section', h('h3', capital(view.title)));
      const own = h('div');
      place.append(own);
      element.append(place);
      shown.push(add(view, own, null, given));
    }).catch(error => console.error(error));
  }
  return {
    update(now) { given = now; for (const each of shown) each.update(null, now); },
    leave() { gone = true; for (const each of shown) each.leave(); }
  };
}

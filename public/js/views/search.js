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
import { keepingFocus } from '../focus.js';
import { fold } from '../search/folds.js';
import { byName } from '../search/by_name.js';
import { narrower } from '../search/narrower.js';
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
  const named = byName(state, { signal });
  const start = h('div.starts'), stage = h('div.tab');
  const side = h('div.side', { role: 'group', 'aria-label': 'What narrows the search' }, column, others), page = h('div.search');
  const narrowing = narrower({ page, side, scrolled: () => root.parentElement });
  page.append(side, h('section.main', form, trail, h('div.counted', total, narrowing.button), said, named.element, start, tabs, stage));
  root.append(page);

  const parts = [[await import('../search/column.js'), column], [await import('../search/start.js'), start]];
  if (signal.aborted) return;
  for (const [part, element] of parts) part.mount(element, { signal, state });
  const tab = opener(stage, signal), extensions = beside(others);
  ctx.after(() => { tab.leave(); extensions.leave(); parts.forEach(([part]) => part.unmount?.()); });

  // answer: null while it is on its way. note: what to say meanwhile
  const draw = (answer, note) => keepingFocus([column, trail, tabs, start, stage], () => drawn(answer, note), input);
  function drawn(answer, note = '') {
    const { query, tab: open } = state.now(), given = { query, answer, tab: open };
    if (answer?.of === 0) return ctx.empty();
    trail.replaceChildren(...chips(query, answer, state));
    narrowing.update(query);
    total.replaceChildren(...(answer ? howMany(answer) : ['Searching…']));
    said.textContent = [note || remarks(answer).join(' '), address.said()].filter(Boolean).join(' ');
    const waiting = answer ? note && 'more' : 'all'; // all: nothing of what is shown is of this search
    waiting ? root.setAttribute('data-waiting', waiting) : root.removeAttribute('data-waiting');
    root.setAttribute('aria-busy', String(Boolean(waiting)));
    tabs.replaceChildren(...Object.entries(TABS).map(([name, text]) => h('a', { href: state.href({ tab: name }), 'aria-current': name === open && 'page' }, text)));
    for (const [part] of parts) part.update(given);
    extensions.update(given);
    named.update(given);
    return tab.update(given);
  }

  const refresh = rounds(state, {
    signal, draw,
    failed(error) {
      narrowing.close(); // what went wrong is said in the tab
      root.removeAttribute('data-waiting');
      root.removeAttribute('aria-busy');
      total.replaceChildren();
      said.textContent = '';
      extensions.update({ query: state.now().query, answer: null, failed: error.message });
      tab.fail(error.message, () => refresh());
    }
  });

  state.watch((now, before) => {
    if (now.view !== 'search') return;
    const unreadable = address.read();
    if (now.tab !== before.tab) narrowing.close();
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
    /** Says in place of the tab that the search failed. The tab is left, so that the next answer, after
     *  "Try again" or after any other step, is drawn in one that is on the page */
    fail(message, again) {
      leave();
      stage.replaceChildren(h('div.empty', { role: 'alert' }, h('p', message), h('button.btn', { type: 'button', onclick: again }, 'Try again')));
    },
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

/** What plugins add below the column, each below its title */
function beside(element) {
  const shown = viewsOf('search_panel').map(view => {
    const own = h('div');
    element.append(fold({ key: `view ${view.id}`, title: capital(view.title) }, own));
    return add(view, own, null, {});
  });
  return {
    update(now) { for (const each of shown) each.update(null, now); },
    leave() { for (const each of shown) each.leave(); }
  };
}

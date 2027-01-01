// Where the page is, which only the address knows. Nobody keeps a copy: whoever
// wants to know asks now(), and whoever changes the search calls go().
//
//   #/search/<tab>?<query>[&d=<id>][&r=<id>]     the query is that of query.js, d the document that is open,
//                                               r the answer that is read in the tab Ask
//
// One call of go() is one step for Back. What an entry of the history has to know beside its address is
// noted in the entry itself: note() and noted(). A request for a query that is not the present one
// any more is stopped.
import { get } from './api.js';
import { Query, filter, read } from './query.js';

export const TABS = ['results', 'charts', 'graph', 'ask'];
export { filter };

const watchers = new Set();
let running = new Set(); // what stops each request
let asked = null;        // the last request for the results: { key, answer }

const parsed = hash => {
  const [path, string = ''] = hash.replace(/^#?\/?/, '').split(/\?(.*)/s), [view, tab] = path.split('/');
  if (view !== 'search') return { view, tab: null, query: new Query(), open: null, run: null };
  const open = /(?:^|&)d=([1-9]\d{0,17})(?=&|$)/.exec(string)?.[1];
  const run = /(?:^|&)r=(\d{8}-\d{6}-[\da-f]{6})(?=&|$)/.exec(string)?.[1];
  return { view, tab: TABS.includes(tab) ? tab : TABS[0], query: read(string), open: open ? Number(open) : null, run: run ?? null };
};
const written = ({ tab, query, open, run }) => {
  const parts = [query.toString(), open && `d=${open}`, run && `r=${run}`].filter(Boolean).join('&');
  return `#/search/${tab ?? TABS[0]}${parts && `?${parts}`}`;
};

/** @returns { view, tab, query, open, run }; tab, open and run are null in other views, and the query is empty */
export const now = () => parsed(globalThis.location?.hash ?? '');
let last = now();

// Another query is another list: what was open may not be in it, and the answer was about others
const changed = (change, was = now()) => ({ ...was, ...(change.query && !change.query.equals(was.query) ? { open: null, run: null } : {}), ...change });

/** The address after a change, for a real link: it can be copied and opened in a new tab */
export const href = change => written(changed(change));

function tell() {
  const before = last;
  last = now();
  if (!before.query.equals(last.query)) {
    for (const each of running) each.abort();
    running = new Set();
  }
  for (const handler of [...watchers]) handler(last, before);
}

/** @param change { tab?, query?, open?, run? }. The same address again: nothing happens
 *  replace: for what is no step, such as the next document while one is open. What was noted stays, unless another answer is read
 *  note: what noted() says of the new step */
export function go(change, { replace = false, note: told = null } = {}) {
  const to = href(change);
  if (to === location.hash) return;
  const kept = replace && parsed(to).run === now().run ? history.state?.noted : told;
  history[replace ? 'replaceState' : 'pushState'](kept ? { noted: kept } : null, '', to);
  tell();
}

/** Notes something in the present entry of the history, in place of what was noted there. It is there again
 *  after Back, Forward and a reload, and a copied link does not have it. Nobody is told */
export const note = what => history.replaceState({ ...history.state, noted: what }, '', location.hash);
export const noted = () => history.state?.noted ?? {};

/** Adds a filter, or takes it away when it is there: one step */
export const narrow = text => go({ query: now().query.toggle(text) });

/** handler(now, before) is called on each change, not at once */
export function watch(handler, { signal } = {}) {
  watchers.add(handler);
  const stop = () => watchers.delete(handler);
  signal?.addEventListener('abort', stop);
  return stop;
}

/** GET of an endpoint that takes a query: ask('/api/charts') */
export function ask(path, query = now().query, { signal } = {}) {
  const mine = new AbortController(), string = query.toString();
  const stop = () => mine.abort();
  running.add(mine);
  signal?.addEventListener('abort', stop);
  return get(string ? `${path}${path.includes('?') ? '&' : '?'}${string}` : path, { signal: mine.signal }).finally(() => {
    running.delete(mine);
    signal?.removeEventListener('abort', stop);
  });
}

/** What api/results says to the present query: one request for all who ask */
export function results() {
  const key = now().query.toString();
  if (asked?.key !== key) {
    const mine = asked = { key, answer: ask('/api/results') };
    mine.answer.catch(() => { if (asked === mine) asked = null; }); // the next one tries again
  }
  return asked.answer;
}

/** The memory is another one: what was answered is not to be given again */
export const forget = () => { asked = null; };

// Back and forward, links, and an address that was typed. Going back fires popstate too, just before it
globalThis.addEventListener?.('hashchange', tell);

// The address is the only one who knows what is searched
import test from 'node:test';
import assert from 'node:assert/strict';

// A browser's history, as far as it matters here
const entries = [''], states = [null], events = new EventTarget();
let at = 0;
globalThis.location = { get hash() { return entries[at]; } };
globalThis.history = {
  get state() { return states[at]; },
  pushState(state, __, to) { entries.splice(++at, Infinity, to); states.splice(at, Infinity, state); },
  replaceState(state, __, to) { entries[at] = to; states[at] = state; },
};
globalThis.addEventListener = (...given) => events.addEventListener(...given);
const move = by => { at += by; events.dispatchEvent(new Event('hashchange')); };
const typed = to => { entries.splice(++at, Infinity, to); states.splice(at, Infinity, null); events.dispatchEvent(new Event('hashchange')); };

const requests = [];
globalThis.fetch = (url, { signal } = {}) => new Promise((done, fail) => {
  requests.push(url);
  signal?.addEventListener('abort', () => fail(Object.assign(new Error('stopped'), { name: 'AbortError' })));
  setTimeout(() => done({ ok: true, json: async () => ({ url }) }), 5);
});

const { ask, filter, forget, go, href, narrow, note, noted, now, results, watch } = await import('../../public/js/state.js');
const { read } = await import('../../public/js/query.js');
const start = to => { typed(to); requests.length = 0; forget(); };

test('the address is read each time', () => {
  start('#/search?q=shade');
  assert.deepEqual([now().view, now().tab, now().query.words, now().open], ['search', 'results', 'shade', null]);
  start('#/search/graph?q=shade&d=12&f=facet.room.hall');
  assert.deepEqual([now().tab, now().open, now().query.filters], ['graph', 12, ['facet.room.hall']]);
  start('#/search/nowhere?d=x');
  assert.deepEqual([now().tab, now().open], ['results', null]);
  start('#/graph?topic=3');
  assert.deepEqual([now().view, now().tab, now().query.isEmpty], ['graph', null, true]);
});

test('one step is one entry, and Back is the step before', () => {
  start('#/search/results?q=shade');
  const first = at, seen = [], stop = watch((is, was) => seen.push([was.query.toString(), is.query.toString()]));
  narrow('facet.room.hall');
  narrow('facet.room.hall');
  assert.equal(at, first + 2);
  assert.equal(location.hash, '#/search/results?q=shade');
  move(-1);
  assert.deepEqual(now().query.filters, ['facet.room.hall']);
  assert.deepEqual(seen, [['q=shade', 'q=shade&f=facet.room.hall'], ['q=shade&f=facet.room.hall', 'q=shade'], ['q=shade', 'q=shade&f=facet.room.hall']]);
  stop();
  move(-1);
  assert.equal(seen.length, 3);
});

test('the same address again is no step', () => {
  start('#/search/results?q=shade');
  const first = at;
  go({ tab: 'results' });
  go({ query: read('q=shade') });
  assert.equal(at, first);
});

test('another query closes the document, another tab does not', () => {
  start('#/search/results?q=shade&d=4');
  go({ tab: 'graph' });
  assert.equal(location.hash, '#/search/graph?q=shade&d=4');
  go({ query: now().query.search('sun') });
  assert.equal(location.hash, '#/search/graph?q=sun');
  const first = at;
  go({ open: 5 });
  go({ open: 6 }, { replace: true });
  assert.deepEqual([at, location.hash], [first + 1, '#/search/graph?q=sun&d=6']);
});

test('the answer that is read stays with its search, whatever the tab', () => {
  start('#/search/ask?q=shade&r=20260101-120000-abcdef');
  assert.equal(now().run, '20260101-120000-abcdef');
  go({ tab: 'graph' });
  assert.equal(location.hash, '#/search/graph?q=shade&r=20260101-120000-abcdef');
  go({ query: now().query.search('sun') });
  assert.equal(location.hash, '#/search/graph?q=sun');
  go({ query: read('q=shade'), run: '20260101-120000-abcdef' });
  assert.equal(location.hash, '#/search/graph?q=shade&r=20260101-120000-abcdef');
  start('#/search/ask?r=../../x');
  assert.equal(now().run, null);
});

test('what is noted belongs to one step, and is there again after Back', () => {
  start('#/search/ask?q=shade');
  assert.deepEqual(noted(), {});
  note({ question: 'What eats hostas?' });
  assert.equal(location.hash, '#/search/ask?q=shade');
  go({ run: '20260101-120000-abcdef' }, { note: { form: true } });
  assert.deepEqual(noted(), { form: true });
  go({ open: 4 }, { replace: true });
  assert.deepEqual(noted(), { form: true }, 'another document beside the same answer');
  go({ run: null, open: null }, { replace: true });
  assert.deepEqual(noted(), {}, 'it was noted of the answer');
  move(-1);
  assert.deepEqual(noted(), { question: 'What eats hostas?' });
});

test('a link says where it goes without going there', () => {
  start('#/overview');
  assert.equal(href({ query: read('').with(filter('only', '', '3-4')) }), '#/search/results?f=only..3-4');
  assert.equal(location.hash, '#/overview');
});

test('all who ask for the results share one request', async () => {
  start('#/search/results?q=shade');
  const [one, other] = await Promise.all([results(), results()]);
  assert.equal(one, other);
  assert.deepEqual(requests, ['/api/results?q=shade']);
  await ask('/api/values?of=facet.room');
  assert.equal(requests.at(-1), '/api/values?of=facet.room&q=shade');
});

test('what is asked for an older query is stopped', async () => {
  start('#/search/results?q=shade');
  const old = results(), stopped = assert.rejects(old, { name: 'AbortError' });
  go({ query: now().query.search('sun') });
  await stopped;
  assert.equal((await results()).url, '/api/results?q=sun');
});

test('whoever leaves is not told any more', () => {
  start('#/search/results');
  const leaving = new AbortController();
  let told = 0;
  watch(() => { told++; }, { signal: leaving.signal });
  go({ tab: 'ask' });
  leaving.abort();
  go({ tab: 'charts' });
  assert.equal(told, 1);
});

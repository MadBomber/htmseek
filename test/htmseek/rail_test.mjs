// The rail: which of its entries is the page that is open, and where its Ask leads
import test from 'node:test';
import assert from 'node:assert/strict';

globalThis.location = { hash: '' };
const { askFrom, entryOf, mark } = await import('../../public/js/rail.js');
const { href, now } = await import('../../public/js/state.js');

const at = hash => { location.hash = hash; return now(); };
const link = id => ({ id, current: false, hash: '#/ask', setAttribute(name, value) { this.current = name === 'aria-current' && value === 'page'; }, removeAttribute(name) { if (name === 'aria-current') this.current = false; } });

test('the tab Ask is the entry Ask, every other tab the entry Search', () => {
  assert.deepEqual(['results', 'charts', 'graph', 'ask'].map(tab => entryOf({ view: 'search', tab })), ['search', 'search', 'search', 'ask']);
  assert.deepEqual(['start', 'memory', 'forgotten'].map(view => entryOf({ view, tab: null })), ['start', 'memory', 'forgotten']);
});

test('one entry is marked, and none where the page has none', () => {
  const links = ['rail-start', 'rail-search', 'rail-ask', 'rail-memory', 'rail-sources'].map(link);
  const marked = given => { mark(links, given, href); return links.filter(one => one.current).map(one => one.id); };
  assert.deepEqual(marked({ view: 'search', tab: 'ask' }), ['rail-ask']);
  assert.deepEqual(marked({ view: 'search', tab: 'graph' }), ['rail-search']);
  assert.deepEqual(marked({ view: 'forgotten', tab: null }), []);
});

test('Ask keeps the search that is open, without the document beside it', () => {
  assert.equal(askFrom(at('#/search/results?q=shade&f=facet.room.hall&y=2001-&d=7'), href), '#/search/ask?q=shade&f=facet.room.hall&y=2001-');
  assert.equal(askFrom(at('#/search/graph'), href), '#/search/ask');
  assert.equal(askFrom(at('#/search/ask?q=shade&r=20260101-120000-abcdef'), href), '#/search/ask?q=shade&r=20260101-120000-abcdef');
});

test('from a page that has no search, Ask is about the whole collection', () => {
  assert.deepEqual(['#/start', '#/memory?team=x', ''].map(hash => askFrom(at(hash), href)), ['#/ask', '#/ask', '#/ask']);
});

test('the entry Ask leads there, and no other entry is changed', () => {
  const links = ['rail-search', 'rail-ask'].map(link);
  mark(links, at('#/search/charts?q=shade'), href);
  assert.deepEqual(links.map(one => one.hash), ['#/ask', '#/search/ask?q=shade']);
  mark(links, at('#/start'), href);
  assert.deepEqual(links.map(one => one.hash), ['#/ask', '#/ask']);
});

test('the entry that is open says so as the entries of the server do: aria-current is "page", or not there', () => {
  const set = {}, entry = id => ({ id, hash: '', setAttribute(name, value) { set[id] = { ...set[id], [name]: value }; }, removeAttribute(name) { delete set[id]?.[name]; } });
  const links = ['rail-start', 'rail-search'].map(entry);
  mark(links, { view: 'search', tab: 'graph' }, href);
  assert.deepEqual(set, { 'rail-search': { 'aria-current': 'page' } });
  mark(links, { view: 'start', tab: null }, href);
  assert.deepEqual(set, { 'rail-start': { 'aria-current': 'page' }, 'rail-search': {} });
});

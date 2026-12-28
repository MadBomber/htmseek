// The rail: which of its entries is the page that is open
import test from 'node:test';
import assert from 'node:assert/strict';

const { entryOf, mark } = await import('../../public/js/rail.js');

const link = id => ({ id, current: false, toggleAttribute(name, on) { if (name === 'aria-current') this.current = on; } });

test('the tab Ask is the entry Ask, every other tab the entry Search', () => {
  assert.deepEqual(['results', 'charts', 'graph', 'ask'].map(tab => entryOf({ view: 'search', tab })), ['search', 'search', 'search', 'ask']);
  assert.deepEqual(['start', 'memory', 'forgotten'].map(view => entryOf({ view, tab: null })), ['start', 'memory', 'forgotten']);
});

test('one entry is marked, and none where the page has none', () => {
  const links = ['rail-start', 'rail-search', 'rail-ask', 'rail-memory', 'rail-sources'].map(link);
  const marked = now => { mark(links, now); return links.filter(one => one.current).map(one => one.id); };
  assert.deepEqual(marked({ view: 'search', tab: 'ask' }), ['rail-ask']);
  assert.deepEqual(marked({ view: 'search', tab: 'graph' }), ['rail-search']);
  assert.deepEqual(marked({ view: 'forgotten', tab: null }), []);
});

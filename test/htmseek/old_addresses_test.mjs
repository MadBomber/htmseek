// Links to views that are gone
import test from 'node:test';
import assert from 'node:assert/strict';

globalThis.location = { hash: '' };
globalThis.document = { getElementById: () => null, documentElement: { dataset: {} } };
const { placeOf } = await import('../../public/js/old_addresses.js');

test('each leads to what took its place', () => {
  assert.deepEqual([['ask'], ['graph'], ['graph', 'article=12'], ['observatory'], ['knowledge'], ['knowledge', 'entity=3'], ['compare'], ['compare', 'q=ferns+in+shade&timeframe=auto'], ['compare', 'in=authors.people&q=lee'], ['search', 'in=authors.people&q=lee']].map(one => placeOf(...one)),
    ['#/search/ask', '#/search/graph', '#/search/graph?f=only..12&d=12', '#/search/charts', '#/search/graph', '#/search/graph', '#/search/results', '#/search/results?q=ferns+in+shade', '#/search/results?q=lee', '#/search/results?q=lee']);
});

test('one that is still there leads nowhere else', () => {
  assert.deepEqual([['search', 'q=ferns'], ['start'], ['memory'], ['nonsense'], ['toString']].map(one => placeOf(...one)), [null, null, null, null, null]);
});

test('a search with a tab is of today, whatever else its address says', () => {
  assert.deepEqual([['search', 'in=authors.people&q=lee', 'graph'], ['search', 'f=facet.room.hall&in=x', 'results'], ['search', 'in=x', 'ask']].map(one => placeOf(...one)), [null, null, null]);
  assert.deepEqual([undefined, ''].map(tab => placeOf('search', 'in=authors.people&q=lee', tab)), ['#/search/results?q=lee', '#/search/results?q=lee']);
});

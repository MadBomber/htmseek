// What a script of a plugin may import: /js/plugin.js has these names, and no other
import test from 'node:test';
import assert from 'node:assert/strict';

const told = { collection: { slug: 'garden', path: '/c/garden' }, views: {}, wording: {}, vocabularies: [] };
globalThis.location = { hash: '' };
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : null, addEventListener() {},
  querySelector: () => null, querySelectorAll: () => [], body: { dataset: {} }, documentElement: { dataset: { theme: 'light' } },
  createElement: () => ({ getContext: () => ({ measureText: text => ({ width: text.length * 6 }) }) }),
};

const plugin = await import('../../public/js/plugin.js');

const NAMES = ['ARTICLE', 'FIELD', 'INK', 'SPAN', 'asView', 'capital', 'count', 'day', 'fit', 'h', 'href', 'list', 'plural', 'queryOf', 'tipped'];

test('it has the names that the guide lists, and no other', () => {
  assert.deepEqual(Object.keys(plugin).sort(), NAMES);
});

test('the words are written as the pages write them', () => {
  assert.deepEqual([plugin.count(1234), plugin.plural(2, 'document'), plugin.plural(1, 'body', 'bodies'), plugin.capital('oslo')], ['1,234', '2 documents', '1 body', 'Oslo']);
  assert.deepEqual([plugin.list(['a', 'b', 'c']), plugin.list(['a']), plugin.day('2024-03-01'), plugin.day(null)], ['a, b and c', 'a', 'Mar 1, 2024', '']);
});

test('the colours are names of the theme, and a text is cut to a width', () => {
  assert.deepEqual([plugin.INK, plugin.FIELD, plugin.ARTICLE, plugin.SPAN], ['var(--ink)', 'var(--field)', 'var(--document)', 'var(--line-strong)']);
  assert.equal(plugin.fit('Ann Lee, Bo Chen and others', 60), 'Ann Lee,…');
  assert.equal(plugin.fit('Ann', 60), 'Ann');
});

test('a chart becomes a view that can be mounted', () => {
  const view = plugin.asView({}, '/api/x/shelf/rooms');
  assert.deepEqual(Object.keys(view).sort(), ['mount', 'unmount', 'update']);
  assert.match(plugin.href({ tab: 'graph' }), /graph/);
  assert.equal(plugin.queryOf('q=shade&f=facet.room.hall').toString(), 'q=shade&f=facet.room.hall');
  assert.equal(plugin.queryOf('f=facet.room.hall').has('facet.room.hall'), true);
});

// The views of plugins, and how what is declared is said
import test from 'node:test';
import assert from 'node:assert/strict';
import { registerHooks } from 'node:module';

// The scripts of plugins name the core's by their address
const root = new URL('../../', import.meta.url);
registerHooks({ resolve: (name, context, next) => next(name.startsWith('/js/') ? new URL(`public${name}`, root).href : name, context) });

const told = {
  collection: { slug: 'garden', path: '/c/garden' },
  views: { search_panel: [{ id: 'authors.people', title: 'Author or institution', script: '/x.js' }], drawer: [] },
  wording: { mentions: 'plants and pests', text: 'note' },
  vocabularies: [{ name: 'plants', title: 'Plants', item: 'plant', address: 'https://plants.example/%s' }],
};
globalThis.location = { hash: '' };
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : null, addEventListener() {},
  querySelector: () => null, querySelectorAll: () => [], body: { dataset: {} }, documentElement: { dataset: { theme: 'light' } },
};
class Element { children = []; append(...all) { this.children.push(...all); } replaceChildren(...all) { this.children = all; } remove() {} }
globalThis.Node = Element;
document.createElement = () => new Element();

const { add, context, viewsOf } = await import('../../public/js/components/extensions.js');
const words = await import('../../public/js/vocabularies.js');
const { panelAddress } = await import('../../public/js/search/panels.js');
const { facts } = await import('../../public/js/observatory/extraction.js');
const { ROLES } = await import('../../public/js/ask/diagram.js');
const { said } = await import('../../public/js/drawer/people.js');
const { filtered } = await import('../../public/js/observatory/extension.js');

test('a place without views has none', () => {
  assert.equal(viewsOf('search_panel').length, 1);
  assert.deepEqual(viewsOf('page'), []);
});

test('a view is given the collection, its item and the theme as it is then', () => {
  const given = context({ id: 1 });
  assert.equal(given.collection.slug, 'garden');
  assert.deepEqual(given.item, { id: 1 });
  assert.equal(given.theme(), 'light');
  assert.deepEqual(['api', 'open', 'light'].map(key => typeof given[key]), ['function', 'function', 'function']);
});

test('a view is mounted, and taken away with what it exports', async () => {
  globalThis.seen = [];
  const script = `data:text/javascript,${encodeURIComponent('export const mount = (el, { item }) => seen.push(["mount", item]); export const unmount = () => seen.push(["unmount"]);')}`;
  const { leave, ready } = add({ title: 'A', script }, new Element(), 7);
  await ready;
  leave();
  assert.deepEqual(globalThis.seen, [['mount', 7], ['unmount']]);
});

test('a vocabulary is named as it is declared, also one that is gone', () => {
  assert.equal(words.termsOf(words.vocabulary('plants')), 'Plants plants');
  assert.equal(words.termsOf(words.vocabulary('gone')), 'gone terms');
  assert.equal(words.termAddress(words.vocabulary('plants'), 'A 1'), 'https://plants.example/A%201');
  assert.equal(words.termAddress(words.vocabulary('gone'), 'A1'), null);
  assert.equal(words.sole.name, 'plants');
});

test('addresses', () => {
  assert.equal(panelAddress('authors.people', 'a b', { name: 'Ann' }), '#/search?in=authors.people&q=a+b&name=Ann');
  assert.equal(filtered('/a', ''), '/a');
  assert.equal(filtered('/a', 'topic=1'), '/a?topic=1');
  assert.equal(filtered('/a?limit=9', 'topic=1'), '/a?limit=9&topic=1');
});

test('the facets that the drawer says are those that are not said above', async () => {
  const { facetsOf } = await import('../../public/js/drawer/facets.js');
  const facet = (label, ...values) => ({ key: label, label, values: values.map(value => ({ text: value, address: null, ...value })) });
  const facets = [facet('Bed', { text: 'North' }), facet('Gardeners', { text: 'Ann' }, { text: 'Bo' }), facet('Row', { text: '4' }), facet('Number', { text: '9', address: 'https://n.example/9' })];
  const { links, said } = facetsOf({ venue: 'North', people: ['Ann', 'Bo'], facets });
  assert.deepEqual(links.map(one => one.label), ['Number']);
  assert.deepEqual(said, [['Row', '4']]);
});

test('the journals are named and counted, in the order they are served', async () => {
  const { read } = await import('../../plugins/pubmed/public/plugins/pubmed/journals.js');
  const { rows, count, once } = read({ rows: [{ value: 'Eye : the journal', articles: [1, 2] }, { value: null, articles: [3] }], count: 2, once: 1 });
  assert.deepEqual(rows.map(row => [row.name, row.count]), [['Eye', 2], ['No journal given', 1]]);
  assert.deepEqual([count, once], [2, 1]);
});

test('the core says what the domain and the sources call things', () => {
  assert.equal(facts.title, 'Does a longer note give more propositions?');
  assert.equal(ROLES.cataloguer[1], 'looks up plants and pests');
});

test('who made it is said by the page, unless a view says it instead', () => {
  assert.equal(said(['Ann', 'Bo'], [{ id: 'x.y' }, { id: 'x.z', replaces: null }]), 'Ann, Bo');
  assert.equal(said(['Ann'], [{ id: 'x.y', replaces: 'people' }]), null);
  assert.equal(said([], []), null);
});

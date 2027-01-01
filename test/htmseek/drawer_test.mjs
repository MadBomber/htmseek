// The drawer: what its links lead to, what it says of long lists, and that nothing is forgotten without being asked
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  constructor(tag) { super(); this.tag = tag; }
  children = []; style = { setProperty() {} }; dataset = {}; isConnected = true; returnValue = ''; classList = { add() {}, remove() {}, toggle() {}, contains: () => false };
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  toggleAttribute() {} remove() {} setAttribute(name, value) { this[name] = value; } removeAttribute() {} contains() { return false; } querySelector() { return null; } querySelectorAll() { return []; }
  showModal() {} close(value = '') { this.returnValue = value; this.dispatchEvent(new Event('close')); }
  get text() { return this.textContent ?? this.children.map(child => child.text ?? child).join(''); }
  all() { return [this, ...this.children.flatMap(child => child instanceof Element ? child.all() : [])]; }
}
const body = new Element('body');
globalThis.location = { hash: '#/search/results?q=shade&d=4' };
globalThis.history = { pushState: (_, __, to) => { location.hash = to; }, replaceState: (_, __, to) => { location.hash = to; } };
globalThis.Node = Element;
globalThis.matchMedia = () => ({ matches: false, addEventListener() {} });
globalThis.localStorage = { getItem: () => null, setItem() {} };
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify({ collection: { name: 'Garden', path: '/c/garden' }, graph_limit: 60, signed_in: true }) } : new Element(), addEventListener() {}, querySelector: () => null, querySelectorAll: () => [],
  createElement: tag => new Element(tag), createElementNS: (_, tag) => new Element(tag), body, documentElement: { dataset: {}, style: {} }, head: new Element(),
};
globalThis.addEventListener ??= () => {};
// A message goes after a while, for which the test does not wait
const real = globalThis.setTimeout, long = [];
globalThis.setTimeout = (work, wait = 0) => { const made = real(work, wait); if (wait > 1000) { made.unref(); long.push(wait); } return made; };
const sent = [];
globalThis.fetch = async (address, options = {}) => {
  sent.push(`${options.method ?? 'GET'} ${address}`);
  return new Response(JSON.stringify({ id: 4, sources: [], versions: [], notes: [], forget: true }), { headers: { 'content-type': 'application/json' } });
};
const { entity } = await import('../../public/js/drawer/entity.js');
const { documentsInGraph, found, inGraph } = await import('../../public/js/drawer/parts.js');
const { article } = await import('../../public/js/drawer/article.js');
const { proposition } = await import('../../public/js/drawer/proposition.js');
const { tag } = await import('../../public/js/drawer/tag.js');
const { versions } = await import('../../public/js/drawer/versions.js');

const turn = () => new Promise(done => setTimeout(done, 5));
const button = (within, words) => within.all().find(one => one.tag === 'button' && one.text === words);
const slug = { id: 1, name: 'slug', type: 'pest', aliases: [], filter: 'name.pest.slug', years: [], total: 0, articles: [], goes_with: [{ type: 'plant', entities: 1, sentences: 1000, top: [] }], related: [], propositions: [{ id: 1, text: 'A slug eats.' }], sentences: 3120, sentences_read: 1000 };
const address = given => given.actions.filter(Boolean).find(one => one.text === 'Show in graph')?.href;

test('what is in the drawer is shown in the graph of a search', () => {
  assert.equal(address(entity(slug)), '#/search/graph?f=name.pest.slug');
  assert.equal(address(tag({ id: 1, filter: 'term..beds:north', path: [], children: [], siblings: [], years: [], total: 0, articles: [] })), '#/search/graph?f=term..beds%3Anorth');
  const link = documentsInGraph(Array.from({ length: 120 }, (_, i) => i + 1));
  assert.match(link.href, /^#\/search\/graph\?f=only\.\.1-2-3-.*-60$/);
  assert.equal(link.text, 'Show the first 60 in graph');
  assert.equal(documentsInGraph([1, 2]).text, 'Show in graph');
  assert.equal(inGraph(null), null);
});

test('of very many tags beside one, the drawer says how many there are', () => {
  const beside = Array.from({ length: 100 }, (_, i) => ({ id: i + 2, name: `one ${i}`, via: [], articles: 1 }));
  const one = { id: 1, filter: 'term..own:labels:one', path: [], children: [], years: [], total: 0, articles: [] };
  const text = given => given.parts.flat(Infinity).filter(Boolean).map(part => part.text).join(' ');
  assert.match(text(tag({ ...one, siblings: beside, siblings_total: 48000 })), /Beside it48,000.*These are the 100 with the most documents, of 48,000\./);
  assert.doesNotMatch(text(tag({ ...one, siblings: beside })), /These are the/);
  assert.match(text(tag({ ...one, siblings: beside })), /Beside it100/);
});

test('a document, and a sentence of it, lead to a graph that has the document, open', () => {
  const ferns = { id: 7, name: 'Ferns', facets: [], venue: null, people: [], text: [['Shade.']], propositions: [], tags: [], entities: [], similar: [], pieces: 1, memory: null, url: null, date: null };
  assert.equal(address(article(ferns)), '#/search/graph?f=only..7&d=7');
  const sentence = { id: 9, text: [['Ferns like shade.']], article: { id: 7, name: 'Ferns' }, entities: [], similar: [], place: { at: 1, of: 1, before: null, after: null }, memory: null };
  assert.equal(address(proposition(sentence)), '#/search/graph?f=only..7&d=7');
});

test('a name says how many sentences there are, and how many of them were looked at', () => {
  const said = entity(slug).parts.filter(Boolean).map(part => part.text).join('\n');
  assert.match(said, /together in 1,000 sentences/, 'the number in the tooltip of the bar stands in the page');
  assert.match(said, /in the first 1,000 sentences/);
  assert.match(said, /3,120/);
  assert.match(said, /The first 1 are listed|The first one is listed/);
  const few = entity({ ...slug, sentences: 1, sentences_read: 1 }).parts.filter(Boolean).map(part => part.text).join('\n');
  assert.match(few, /in the same sentence/);
  assert.doesNotMatch(few, /listed/);
});

test('the first documents of many are not called the newest', () => {
  const said = found({ total: 300, articles: [{ id: 1, name: 'A' }, { id: 2, name: 'B' }] }).text;
  assert.match(said, /The first 2 are listed/);
  assert.doesNotMatch(said, /newest/);
});

test('"Keep it" sends nothing, and only "Forget it" forgets', async () => {
  const place = versions({ id: 4, name: 'Ferns' });
  await turn();
  const press = async words => {
    sent.length = 0;
    button(place, 'Forget this document').dispatchEvent(Object.assign(new Event('click')));
    await turn();
    button(body, words).dispatchEvent(new Event('click'));
    await turn();
    body.children = [];
    return sent.filter(one => one.startsWith('POST'));
  };
  assert.deepEqual(await press('Keep it'), []);
  assert.deepEqual(await press('Forget it'), ['POST /c/garden/api/documents/4/forget']);
  assert.deepEqual(long, [10000]); // time enough for "Undo"
});

test('a document lists what it leads to and what leads to it, and a text in Markdown is drawn as one', () => {
  const ferns = { id: 7, name: 'Ferns', facets: [], venue: null, people: [], text: [['## Shade\n\n<script>alert(1)</script> and a '], ['slug', 1], ['.']], propositions: [], tags: [], entities: [], similar: [], pieces: 1, memory: null, url: null, date: null,
    links_to: [{ id: 8, title: 'Hostas', kind: '<i>embed</i>' }, { id: 9, title: 'Mosses', kind: null }], linked_from: [{ id: 9, title: 'Mosses', kind: 'link' }], link_counts: { links_to: 240, linked_from: 1 } };
  const parts = given => given.parts.flat(Infinity).filter(Boolean);
  const part = (given, title) => parts(given).find(one => one.all().some(each => each.tag === 'h3' && each.text.startsWith(title)));
  const plain = article(ferns), drawn = article({ ...ferns, format: 'markdown' });
  assert.match(part(plain, 'Links to').text, /^Links to240.*Hostas<i>embed<\/i>.*Mosses.*The first 2 are listed\.$/);
  assert.deepEqual(part(plain, 'Links to').all().filter(one => one.tag === 'i'), []);
  assert.match(part(plain, 'Linked from').text, /^Linked from1.*Mosseslink$/);
  assert.equal(part(article({ ...ferns, links_to: [], linked_from: [], link_counts: { links_to: 0, linked_from: 0 } }), 'Link'), undefined);
  assert.equal(part(article({ ...ferns, links_to: undefined, linked_from: undefined, link_counts: undefined }), 'Link'), undefined, 'an answer from before');
  assert.deepEqual(part(plain, 'Text').all().map(one => one.tag).filter(tag => /^h[4-6]$|script/.test(tag)), []);
  assert.match(part(plain, 'Text').text, /## Shade/);
  const text = part(drawn, 'Text');
  assert.deepEqual(text.all().map(one => one.tag).filter(tag => /^h[4-6]$|script/.test(tag)), ['h4']);
  assert.match(text.text, /^TextShade<script>alert\(1\)<\/script> and a slug\.$/);
});

test('every list of the drawer has a rule in a stylesheet', async () => {
  const { readFileSync, readdirSync } = await import('node:fs');
  const folder = name => new URL(`../../public/${name}/`, import.meta.url);
  const read = (name, ending) => readdirSync(folder(name)).filter(file => file.endsWith(ending)).map(file => readFileSync(new URL(file, folder(name)), 'utf8')).join('\n');
  const named = [...read('js/drawer', '.js').matchAll(/className: '([\w-]+)'/g)].map(found => found[1]), styles = read('css', '.css');
  assert.ok(named.includes('bars'));
  assert.deepEqual([...new Set(named)].filter(name => !new RegExp(`\\.${name}[\\s,{:>.]`).test(styles)), []);
});

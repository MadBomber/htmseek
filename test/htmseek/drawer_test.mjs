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
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify({ collection: { name: 'Garden', path: '/c/garden' }, signed_in: true }) } : new Element(), addEventListener() {}, querySelector: () => null, querySelectorAll: () => [],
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
const { found, inGraph } = await import('../../public/js/drawer/parts.js');
const { topic } = await import('../../public/js/drawer/topic.js');
const { tag } = await import('../../public/js/drawer/tag.js');
const { versions } = await import('../../public/js/drawer/versions.js');

const turn = () => new Promise(done => setTimeout(done, 5));
const button = (within, words) => within.all().find(one => one.tag === 'button' && one.text === words);
const slug = { id: 1, name: 'slug', type: 'pest', aliases: [], filter: 'name.pest.slug', years: [], total: 0, articles: [], goes_with: [{ type: 'plant', entities: 1, sentences: 1000, top: [] }], related: [], propositions: [{ id: 1, text: 'A slug eats.' }], sentences: 3120, sentences_read: 1000 };
const address = given => given.actions.filter(Boolean).find(one => one.text === 'Show in graph')?.href;

test('what is in the drawer is shown in the graph of a search', () => {
  assert.equal(address(entity(slug)), '#/search/graph?f=name.pest.slug');
  assert.equal(address(tag({ id: 1, filter: 'term..beds:north', path: [], children: [], siblings: [], years: [], total: 0, articles: [] })), '#/search/graph?f=term..beds%3Anorth');
  const articles = Array.from({ length: 120 }, (_, i) => ({ id: i + 1, name: `${i}` }));
  const to = address(topic({ id: 1, name: 'shade', articles, tags: [], entities: [], years: [] }));
  assert.match(to, /^#\/search\/graph\?f=only\.\.1-2-3-.*-100$/);
  assert.equal(inGraph(null), null);
});

test('a name says how many sentences there are, and how many of them were looked at', () => {
  const said = entity(slug).parts.filter(Boolean).map(part => part.text).join('\n');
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

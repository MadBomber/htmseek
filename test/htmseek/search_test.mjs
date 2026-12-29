// What the search page says of a query and of an answer
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  children = []; style = { setProperty() {} }; dataset = {};
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  remove() {} setAttribute() {}
}
const told = { facets: [{ key: 'room', label: 'Room' }], wording: { documents: 'garden notes' } };
globalThis.location = { hash: '#/search/results' };
globalThis.Node = Element;
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : null, addEventListener() {}, querySelector: () => null, querySelectorAll: () => [],
  createElement: () => new Element(), createElementNS: () => new Element(), body: new Element(), documentElement: { dataset: {} },
};
const { read } = await import('../../public/js/query.js');
const { called, chips, names, span, steps } = await import('../../public/js/search/trail.js');
const { howMany, opener, reader, remarks, rounds } = await import('../../public/js/views/search.js');
const { add } = await import('../../public/js/components/extensions.js');

const query = read('q=deep+shade&f=facet.room.hall&f=term..beds%3Anorth-side&f=only..3-4&y=2001-2005&m=1');
const answer = { total: 57, exact: true, of: 4710, unknown: [], meaning: { trouble: null }, listed: 57,
  counts: { facets: [{ label: 'Room', values: [{ text: 'Great hall', filter: 'facet.room.hall', on: true }, { text: 'Attic', filter: 'facet.room.attic', on: false }] }],
    terms: [{ label: 'Beds', values: [{ text: 'North side', filter: 'term..beds:north-side', on: true }] }] } };

test('every step of the trail is said, and takes itself away', () => {
  const said = steps(query);
  assert.deepEqual(said.map(step => step.text), ['“deep shade”', 'Room: hall', 'North side', 'Only 2 documents', '2001 to 2005', 'With what is close in meaning']);
  assert.equal(said[1].without.toString(), 'q=deep+shade&f=term..beds%3Anorth-side&f=only..3-4&y=2001-2005&m=1');
  assert.equal(said[0].without.meaning, false);
  assert.deepEqual(steps(read('')), []);
});

test('an answer has better names, and they stay while the next is on its way', () => {
  assert.deepEqual(names(answer), { 'facet.room.hall': 'Room: Great hall', 'facet.room.attic': 'Room: Attic', 'term..beds:north-side': 'North side' });
  const texts = given => chips(query, given, {}).slice(0, 2).map(chip => chip.children[0]);
  assert.deepEqual(texts(answer), ['“deep shade”', 'Room: Great hall']);
  assert.deepEqual(texts(null), ['“deep shade”', 'Room: Great hall']);
});

test('filters without an answer', () => {
  assert.deepEqual(['facet.wall.a.b', 'name.plant.fern', 'like..7', 'only..7'].map(filter => called(filter)), ['Wall: a.b', 'fern', 'Like one document', 'Only one document']);
  assert.deepEqual(['facet.lacks.date', 'facet.lacks.room'].map(filter => called(filter, [{ key: 'room', label: 'Room' }])), ['Date: none', 'Room: none']);
  assert.deepEqual([[2001, 2001], [null, 2001], [2001, null]].map(span), ['2001', 'Until 2001', 'Since 2001']);
});

test('how many there are, and what has to be said of it', () => {
  const words = parts => parts.map(part => part.children?.[0] ?? part).join('');
  assert.equal(words(howMany(answer)), '57 of 4,710 garden notes');
  assert.equal(words(howMany({ ...answer, exact: false })), '57 or more of 4,710 garden notes');
  assert.deepEqual(remarks(answer), []);
  assert.deepEqual(remarks(null), []);
  assert.match(remarks({ ...answer, total: 4212, listed: 1000 })[0], /first 1,000 are/);
  assert.deepEqual(remarks({ ...answer, exact: false }), ['There may be more than are counted here. Narrow the search to find them.']);
  assert.match(remarks({ ...answer, total: 4212, listed: 1000, exact: false })[0], /first 1,000 are/);
  assert.match(remarks({ ...answer, unknown: ['facet.x.y'] })[0], /not known/);
});

test('what cannot be read of an address is said, also of one that comes later, until the search is another', () => {
  const state = { query: read('q=one&f=mood.x.sad'), now() { return this; }, go() { this.query = read(String(this.query)); } };
  const address = reader(state);
  assert.ok(address.read());
  assert.match(address.said(), /left out: mood\.x\.sad$/);
  assert.ok(!address.read()); // told of its own correction
  assert.match(address.said(), /mood/);
  state.query = read('q=two');
  assert.ok(!address.read());
  assert.equal(address.said(), '');
  state.query = read('q=two&y=soon');
  assert.ok(address.read());
  assert.match(address.said(), /soon/);
  state.query = read(Array.from({ length: 20 }, (_, each) => `f=facet.room.${each}`).join('&'));
  address.read();
  assert.match(address.said(), /at most 20/);
});

test('a view that can be told is told, and another is mounted again', async () => {
  globalThis.seen = [];
  const script = more => `data:text/javascript,${encodeURIComponent(`export const mount = (el, c) => { seen.push(['mount', c.query.words]); }; export const unmount = () => seen.push(['unmount']); ${more}`)}`;
  const given = words => ({ query: read(`q=${words}`), answer: null });
  for (const more of ['export const update = (el, c) => { seen.push(["update", c.query.words]); };', '']) {
    const view = add({ title: 'A', script: script(more) }, new Element(), null, given('a'));
    await view.ready;
    view.update(null, given('b'));
    await view.ready; await new Promise(done => setTimeout(done, 5));
    view.leave();
  }
  assert.deepEqual(globalThis.seen, [['mount', 'a'], ['update', 'b'], ['unmount'], ['mount', 'a'], ['unmount'], ['mount', 'b'], ['unmount']]);
});

// Answers come when the test says so, and stopping a request does nothing: the worst case
const asked = [];
const later = name => new Promise((done, fail) => asked.push({ name, done, fail }));
const page = () => {
  asked.length = 0;
  const drawn = [], failed = [], state = { query: read('q=one'), now() { return this; }, results() { return later(this.query.toString()); }, ask: (path, query) => later(`${query}`) };
  return { drawn, failed, state, refresh: rounds(state, { signal: new AbortController().signal, draw: (answer, note = '') => { drawn.push(note ? [answer, note] : answer); }, failed: error => failed.push(error.message) }) };
};
const settle = () => new Promise(done => setTimeout(done, 1));

test('a slow answer never takes the place of a newer one', async () => {
  const { drawn, failed, state, refresh } = page();
  refresh();
  state.query = read('q=two');
  refresh();
  asked[1].done('two'); await settle();
  asked[0].done('one'); await settle();
  assert.deepEqual(drawn, [null, null, 'two']);
  refresh();
  state.query = read('q=three');
  refresh();
  asked[3].done('three'); await settle();
  asked[2].fail(new Error('too late')); await settle();
  assert.deepEqual([drawn.at(-1), failed], ['three', []]);
});

test('nothing is shown as current while an answer is on its way', () => {
  const { drawn, refresh } = page();
  refresh();
  assert.deepEqual(drawn, [null]);
});

test('the words come before what is close in meaning, unless they are late', async () => {
  const { drawn, state, refresh } = page();
  state.query = read('q=one&m=1');
  refresh();
  asked[0].done('words'); await settle();
  assert.equal(asked[1].name, 'q=one&m=1');
  asked[1].done('both'); await settle();
  assert.deepEqual(drawn, [null, ['words', 'Looking for what is close in meaning…'], 'both']);
});

test('a tab that is still loading is given the latest', async () => {
  let loaded;
  const told = [], tab = opener(new Element(), new AbortController().signal, () => new Promise(done => { loaded = done; }));
  tab.update({ tab: 'charts', answer: null });
  tab.update({ tab: 'charts', answer: 'new' });
  loaded({ mount() {}, update: given => told.push(given.answer) }); await settle();
  assert.deepEqual(told, ['new']);
});

test('after a search that failed, the next answer is drawn in a tab of its own again', async () => {
  const stage = new Element(), mounted = [], told = [], left = [];
  const module = { mount: element => mounted.push(element), update: given => told.push(given.answer), unmount: () => left.push(true) };
  const tab = opener(stage, new AbortController().signal, async () => module);
  await tab.update({ tab: 'results', answer: 'first' });
  let again = 0;
  tab.fail('The server does not answer.', () => { again += 1; });
  const words = made => typeof made === 'string' ? made : made.children.map(words).join('');
  assert.deepEqual([left.length, stage.children.length, words(stage)], [1, 1, 'The server does not answer.Try again']);
  for (const child of stage.children[0].children) child.dispatchEvent(new Event('click'));
  assert.equal(again, 1);
  // Back, or another step, and not "Try again": what is found takes the place of the message
  await tab.update({ tab: 'results', answer: 'second' });
  assert.deepEqual([mounted.length, told, stage.children[0]], [2, ['first', 'second'], mounted[1]]);
});

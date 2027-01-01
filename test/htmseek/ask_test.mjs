// What the tab Ask says of a question, and where its old addresses lead
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  children = []; style = { setProperty() {} }; dataset = {}; hidden = false; disabled = false; href = '';
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  classList = { add() {}, remove() {}, toggle() {} };
  remove() {} setAttribute() {} removeAttribute() {} querySelector() { return null; }
  get textContent() { return this.children.map(child => child.textContent ?? child).join(''); }
  set textContent(text) { this.children = [text]; }
}
const told = { wording: { documents: 'garden notes', examples: ['slugs', 'What eats hostas?'] }, facets: [{ key: 'room', label: 'Room' }] };
globalThis.location = { hash: '#/search/ask' };
globalThis.Node = Element;
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : null, querySelector: () => null, querySelectorAll: () => [],
  createElement: () => new Element(), createElementNS: () => new Element(), body: new Element(), documentElement: { dataset: {} },
};
globalThis.requestAnimationFrame = () => 1;
globalThis.cancelAnimationFrame = () => {};
const { read } = await import('../../public/js/query.js');
const { href } = await import('../../public/js/state.js');
const { askedOf, many, only, within } = await import('../../public/js/ask/asked_of.js');
const { about, threads } = await import('../../public/js/ask/earlier.js');
const { form, offered, reads } = await import('../../public/js/ask/form.js');
const { moved, taken } = await import('../../public/js/ask/moved.js');

const RUN = '20260101-120000-abcdef', SHADE = 'q=shade&f=facet.room.hall';
const words = nodes => nodes.map(node => node.textContent ?? node).join('');

test('the old addresses lead to the tab, and a question is asked once', () => {
  assert.equal(moved(undefined), '#/search/ask');
  assert.equal(taken(), null);
  assert.equal(moved(`page=${RUN}`), `#/search/ask?r=${RUN}`);
  assert.equal(moved('q=What+eats%20hostas%3F'), '#/search/ask');
  assert.equal(taken(), 'What eats hostas?');
  assert.equal(taken(), null);
});

test('a page says what it was asked of, with a link to it', () => {
  const state = { href }, link = askedOf({ query: SHADE, total: 57, read: 57 }, state);
  assert.equal(words(link), 'Asked of the 57 garden notes that match “shade”, Room: hall.');
  assert.equal(link[1].href, '#/search/results?q=shade&f=facet.room.hall');
  assert.equal(words(askedOf({ query: SHADE, total: 1200, exact: true, read: 1000, sort: 'newest' }, state)), 'Asked of the 1,000 newest of the 1,200 garden notes that match “shade”, Room: hall.');
  assert.equal(words(askedOf({ query: SHADE, total: 1200, exact: true, read: 1000, sort: null }, state)), 'Asked of the 1,000 first of the 1,200 garden notes that match “shade”, Room: hall.');
  assert.equal(words(askedOf({ query: SHADE, total: 1000, exact: false, read: 1000, sort: 'best' }, state)), 'Asked of the 1,000 best matches of at least 1,000 garden notes that match “shade”, Room: hall.');
  assert.equal(words(askedOf({ query: '', total: 471 }, state)), 'Asked of the whole collection, 471 garden notes.');
  assert.equal(words(askedOf({}, state)), 'Asked of the whole collection.'); // from before there was a query
  assert.equal(many({ total: 1, read: 1 }), 'the only one of the garden notes');
  assert.equal(within(undefined), '');
});

test('some of its documents are a narrower search of the same', () => {
  assert.equal(`${only({ query: SHADE }, [12, 7, 12])}`, 'q=shade&f=facet.room.hall&f=only..7-12');
  assert.equal(`${only({}, [7])}`, 'f=only..7');
  assert.equal(only({ query: SHADE }, []), null);
  assert.equal(only({}, Array.from({ length: 101 }, (_, each) => each + 1)), null);
});

/** Every element below this one */
const below = element => (element.children ?? []).flatMap(child => [child, ...below(child)]);

test('an answer leads to the graph of what it cites', async () => {
  const { sheet } = await import('../../public/js/ask/sheet.js');
  const made = sheet('What eats hostas?', { state: { href }, pop: null, changed() {} });
  made.fill({
    id: RUN, question: 'What eats hostas?', asked: 'What eats hostas?', state: 'answered', query: SHADE, total: 57, read: 57, at: '2026-01-01T12:00:00Z',
    answer: { article_ids: [12, 7], counts: { supported: 0, corrected: 0, stated: 0 }, blocks: [], numbers: {}, sources: [], removed: [], dropped: [] },
    charts: [], crew: [], evidence: [], earlier: []
  });
  const link = below(made.middle).find(element => element.textContent === 'See them in the graph');
  assert.equal(link.href, '#/search/graph?q=shade&f=facet.room.hall&f=only..7-12');
});

test('before a question it is said what will be read', () => {
  assert.equal(reads(read(''), { total: 471, listed: 471 }), 'The crew reads the whole collection, 471 garden notes.');
  assert.equal(reads(read(SHADE), { total: 1200, exact: true, listed: 1000, sort: 'newest' }), 'The crew reads only the 1,000 newest of the 1,200 garden notes that match “shade”, Room: hall.');
  assert.equal(reads(read(SHADE), { total: 1200, exact: true, listed: 1000, sort: null }), 'The crew reads only the 1,000 first of the 1,200 garden notes that match “shade”, Room: hall.');
  assert.match(reads(read(SHADE), { total: 0, listed: 0 }), /nothing to ask/);
  assert.equal(reads(read(SHADE), null), '');
});

test('the examples of the domain are about the whole collection', () => {
  const made = [{ text: 'What eats fern?', articles: 3 }];
  assert.deepEqual(offered(read(''), made).map(one => one.text), ['What eats fern?', 'What eats hostas?']);
  assert.deepEqual(offered(read(''), [{ text: 'What eats hostas?', articles: 2 }]), [{ text: 'What eats hostas?', articles: 2 }]);
  assert.deepEqual(offered(read(SHADE), made), made);
});

test('a question cannot be asked of nothing, nor twice', () => {
  const made = form({ ask() {} }), button = () => made.el.children[1].children[1].children[1];
  made.given(read(SHADE), { total: 0, listed: 0 });
  assert.ok(button().disabled);
  made.given(read(SHADE), { total: 3, listed: 3 });
  assert.ok(!button().disabled);
  made.asking('What eats hostas?');
  assert.equal(made.text, 'What eats hostas?');
  made.given(read(SHADE), { total: 3, listed: 3 });
  assert.ok(button().disabled);
});

test('a question that asks more follows the one before', () => {
  const page = (id, parent) => ({ id, parent: parent && { id: parent } });
  assert.deepEqual(threads([page('d', 'a'), page('c'), page('b', 'a'), page('a'), page('x', 'gone')]).map(one => `${one.follows ? '-' : ''}${one.id}`), ['c', 'a', '-b', '-d', 'x']);
  assert.match(about({ at: '2026-01-01T12:00:00Z', state: 'answered', articles: 2, kept: 7, query: 'q=shade' }), /2026, 2 articles, kept, asked of “shade”$/);
  assert.match(about({ at: '2026-01-01T12:00:00Z', state: 'stopped' }), /2026, stopped$/);
});

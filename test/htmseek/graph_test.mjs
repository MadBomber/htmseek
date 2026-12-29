// The Graph tab without a browser. Run by export_test.rb, or alone:
//   node --test test/htmseek/graph_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  constructor(tag = 'div') { super(); Object.assign(this, { tag, children: [], className: '', textContent: '', attributes: {}, properties: {} }); }
  style = { setProperty: (name, value) => { this.properties[name] = value; } };
  classList = { add: name => { this.className += ` ${name}`; }, toggle() {}, remove() {} };
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  setAttribute(name, value) { this.attributes[name] = value; }
  removeAttribute(name) { delete this.attributes[name]; }
  hasAttribute(name) { return name in this.attributes; }
  getContext() { return null; }
}
globalThis.Node = Element;
globalThis.document = Object.assign(new EventTarget(), { getElementById: () => null, querySelector: () => null, createElement: tag => new Element(tag), createElementNS: (_, tag) => new Element(tag), head: new Element(), documentElement: { dataset: {} } });
globalThis.requestAnimationFrame = () => 1;
globalThis.cancelAnimationFrame = () => {};

const { arrows, buildModel, forLayout, brightness, pointAt, tints, LAYERS } = await import('../../public/js/graph/model.js');
const { Layout } = await import('../../public/js/graph/layout.js');
const { fitted, zoomed, middle } = await import('../../public/js/graph/geometry.js');
const { fits, byRank, head } = await import('../../public/js/graph/labels.js');
const { Picture } = await import('../../public/js/graph/picture.js');
const { searchFor } = await import('../../public/js/graph/old_address.js');
const { Tab, tooMany, groups, lists, linked, exportOf } = await import('../../public/js/search/tabs/graph.js');

/** Every element in the tree with this tag */
const all = (element, tag) => [element, ...element.children ?? []].flatMap((one, i) => !one?.tag ? [] : i === 0 ? (one.tag === tag ? [one] : []) : all(one, tag));
const text = element => typeof element === 'string' ? element : [element.textContent, ...element.children.map(text)].join(' ').replace(/\s+/g, ' ').trim();

const thing = (kind, group, label, token, value, documents) => ({ kind, group, label, token, text: value, filter: `${kind}.${group}.${value}`, documents });
// Two documents about slugs, one of them and a third in the north bed
const DRAWING = {
  query: 'q=shade', total: 3, too_many: false, limit: 60, left_out: 0,
  documents: [{ id: 7, title: 'Ferns', date: null }, { id: 8, title: 'Hostas', date: null }, { id: 9, title: 'Mosses', date: null }],
  shared: [thing('name', 'pest', 'Pests', 'c2', 'slug', [7, 8, 8]), thing('term', 'beds', 'Beds', 'tag', 'north', [7, 9, 404]), thing('facet', 'source', 'Source', 'proposition', 'main', [7, 8])]
};

test('the documents come first, then what they share; a line counts once, and none goes nowhere', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual([made.N, made.documents], [6, 3]);
  assert.deepEqual(made.kindOf, ['document', 'document', 'document', 'name', 'term', 'facet']);
  assert.deepEqual([...made.layers.name.ends], [0, 3, 1, 3]);
  assert.deepEqual([...made.layers.term.ends], [0, 4, 2, 4]);
  assert.deepEqual([...made.links], [3, 2, 1, 2, 2, 2]);
  assert.deepEqual(made.near[3], [0, 1]);
  assert.deepEqual(made.filters.slice(2, 4), [null, 'name.pest.slug']);
  assert.ok(made.radius[0] > made.radius[2], 'more lines, a larger point');
});

test('each point has the colour of its token, in the theme as it is', () => {
  const made = buildModel(DRAWING), read = name => name === 'c2' ? '#ff0000' : '#000000';
  assert.deepEqual([...tints(made, read)].slice(9, 12), [1, 0, 0]);
  assert.equal(tints(made, read).length, 18);
});

test('one that the pointer is over stands out with what it is joined to', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual([...brightness(made)], [1, 1, 1, 1, 1, 1]);
  assert.deepEqual([...brightness(made, 3)].map(level => level === 1), [true, true, false, true, false, false]);
});

test('the point under the pointer is the nearest within reach', () => {
  const model = { N: 2, radius: [5, 5] }, places = [0, 0, 30, 0], view = { scale: 1, x: 10, y: 10 };
  assert.equal(pointAt(model, places, view, 1, 40, 12), 1);
  assert.equal(pointAt(model, places, view, 1, 12, 10), 0);
  assert.equal(pointAt(model, places, view, 1, 100, 100), -1);
});

test('views fit and zoom around the pointer', () => {
  const free = { left: 0, right: 100, top: 0, bottom: 100 }, view = fitted([0, 1], [0, 0, 60, 60], free, { left_out: 0 });
  assert.equal(30 * view.scale + view.x, 50);
  assert.equal(fitted([], [], free), null);
  const near = zoomed({ scale: 1, x: 0, y: 0 }, 10, 10, 2);
  assert.deepEqual([near.scale, 10 * near.scale + near.x], [2, 10]);
  assert.deepEqual(middle([3, 1, 2], 0), [1, 3]);
});

test('shared things are named first, and names do not cover each other', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual(byRank(made), [3, 4, 5, 0, 1, 2]);
  assert.ok(!fits([10, 5, 50], [[40, 10, 80]]));
  assert.ok(fits([10, 50, 50], [[40, 10, 80]]));
});

const layout = () => new Layout(forLayout(buildModel(DRAWING), 1.5));
test('the layout settles with every point at a place of its own, and is the same each time', () => {
  const one = layout(), two = layout();
  while (!one.cold) { one.tick(); two.tick(); }
  assert.ok([...one.x, ...one.y].every(Number.isFinite));
  assert.equal(new Set([...one.x].map((x, i) => `${x.toFixed(1)}:${one.y[i].toFixed(1)}`)).size, 6);
  assert.deepEqual(one.x, two.x);
});

test('the tree has room for points that are all in one place', () => {
  const made = layout();
  made.x.fill(1);
  made.y.fill(1);
  made.tick();
  assert.ok([...made.x].every(Number.isFinite));
});

test('a link to the old graph leads to the graph of a search', () => {
  assert.equal(searchFor(new URLSearchParams('article=12')), '#/search/graph?f=only..12&d=12');
  for (const other of ['', 'topic=3', 'article=nine', 'article=0']) assert.equal(searchFor(new URLSearchParams(other)), '#/search/graph', other);
});

function picture(act = {}) {
  const workers = [], drawn = [];
  const worker = () => {
    const made = { sent: [], stopped: false, postMessage: message => made.sent.push(message), terminate: () => { made.stopped = true; } };
    workers.push(made);
    return made;
  };
  const shown = new Picture(buildModel(DRAWING), act, {
    worker, renderer: () => ({ draw: scene => drawn.push(scene), resize() {}, recolour() {}, stop() {} }), labels: () => ({ draw() {}, resize() {} })
  });
  shown.size = [800, 600];
  return { shown, workers, drawn };
}
const places = () => new Float32Array([0, 0, 10, 0, 20, 0, 0, 10, 10, 10, 20, 10]);

test('a stopped layout is not heard, and going on starts from where it was', () => {
  const { shown, workers } = picture();
  shown.run();
  workers[0].onmessage({ data: { places: places(), cold: false } });
  shown.halt();
  assert.ok(workers[0].stopped);
  shown.run();
  assert.equal(workers[1].sent[0].at[2], 10);
  const late = places().fill(999);
  workers[0].onmessage({ data: { places: late, cold: true } });
  assert.equal(shown.places[2], 10);
  assert.ok(!shown.settled);
  workers[1].onmessage({ data: { places: places(), cold: true } });
  assert.ok(shown.settled && workers[1].stopped);
  shown.run();
  assert.equal(workers.length, 2, 'what has come to rest is not laid out again');
});

test('a click on what is shared narrows, one on a document opens it', () => {
  const done = [], { shown } = picture({ open: id => done.push(['open', id]), narrow: filter => done.push(['narrow', filter]) });
  shown.choose(3);
  shown.choose(1);
  shown.choose(-1);
  assert.deepEqual(done, [['narrow', 'name.pest.slug'], ['open', 8]]);
});

test('above the limit the filters are offered, each a click', () => {
  const chosen = [], made = tooMany({ total: 312, limit: 60, exact: true, suggestions: [{ of: 'Pests', text: 'slug', count: 19, filter: 'name.pest.slug' }] }, filter => chosen.push(filter));
  assert.match(text(made), /There are 312 documents\. A graph is drawn for 60 or fewer/);
  all(made, 'button')[0].dispatchEvent(new Event('click'));
  assert.deepEqual(chosen, ['name.pest.slug']);
  assert.match(text(tooMany({ total: 40, limit: 60, exact: false, suggestions: [] })), /Not all documents of this search can be listed/);
});

test('what is shared is listed by what it is, and every document can be opened', () => {
  assert.deepEqual(groups(DRAWING.shared).map(one => [one.label, one.kind, one.things.length]), [['Pests', 'name', 1], ['Beds', 'term', 1], ['Source', 'facet', 1]]);
  const done = [], made = lists({ ...DRAWING, left_out: 2 }, { narrow: filter => done.push(filter), open: id => done.push(id) });
  const buttons = made.flatMap(each => all(each, 'button'));
  [buttons[0], buttons.at(-1)].forEach(button => button.dispatchEvent(new Event('click')));
  assert.deepEqual(done, ['name.pest.slug', 9]);
  assert.match(made.map(text).join(' '), /2 more things that fewer of them share are not drawn/);
  assert.match(text(lists({ documents: DRAWING.documents, shared: [], left_out: 0 }, {})[1]), /share nothing/);
});

function tab() {
  const asked = [], made = [], steps = [];
  let query = 'q=shade';
  const state = {
    now: () => ({ query: { toString: () => query }, open: null }),
    ask: (path, given) => new Promise((done, failed) => asked.push({ path, query: given.toString(), done, failed })),
    narrow: filter => steps.push(filter), go: (change, how) => steps.push([change, how])
  };
  const make = () => { const one = { element: new Element(), calls: [], start() { this.calls.push('start'); }, run() { this.calls.push('run'); }, halt() { this.calls.push('halt'); }, destroy() { this.calls.push('destroy'); } }; made.push(one); return one; };
  const element = new Element();
  return { made, asked, steps, element, search: value => { query = value; }, shown: new Tab(element, state, undefined, make) };
}

test('only the answer to the present search is drawn, however late another comes', async () => {
  const { shown, asked, made, search, element } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  search('q=sun');
  const second = shown.update({ answer: { query: 'q=sun' } });
  asked[1].done({ ...DRAWING, query: 'q=sun' });
  await second;
  asked[0].done(DRAWING);
  await first;
  assert.equal(made.length, 1);
  assert.equal(JSON.parse(shown.drawn).query, 'q=sun');
  assert.ok(!element.hasAttribute('aria-busy'));
});

test('while an answer is on its way the layout stops, and the same drawing goes on', async () => {
  const { shown, asked, made, element } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  await shown.update({ answer: null });
  await shown.update({ answer: { query: 'q=shade&m=0' } });
  assert.equal(asked.length, 1, 'an answer of another search asks for nothing');
  assert.equal(element.attributes['aria-busy'], 'true');
  assert.equal(made[0].calls.at(-1), 'halt');
  const again = shown.update({ answer: { query: 'q=shade' } });
  asked[1].done(DRAWING);
  await again;
  assert.deepEqual([made.length, made[0].calls.at(-1)], [1, 'run']);
});

test('a click while the answer to the last one is on its way does nothing', async () => {
  const { shown, asked, steps } = tab();
  let act;
  const make = shown.make;
  shown.make = (model, given) => { act = given; return make(model, given); };
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  act.narrow('name.pest.slug');
  act.narrow('name.pest.slug');
  assert.deepEqual(steps, ['name.pest.slug']);
  await shown.update({ answer: null });
  act.narrow('term..beds:north');
  assert.equal(steps.length, 1);
  const again = shown.update({ answer: { query: 'q=shade' } });
  asked[1].done(DRAWING);
  await again;
  act.narrow('term..beds:north');
  assert.deepEqual(steps, ['name.pest.slug', 'term..beds:north']);
});

test('above the limit a filter is offered once per click', async () => {
  const { shown, asked, steps } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done({ query: 'q=shade', total: 90, limit: 60, exact: true, too_many: true, suggestions: [{ of: 'Pests', text: 'slug', count: 19, filter: 'name.pest.slug' }] });
  await first;
  const button = all(shown.body, 'button')[0];
  button.dispatchEvent(new Event('click'));
  button.dispatchEvent(new Event('click'));
  assert.deepEqual(steps, ['name.pest.slug']);
});

test('a suggestion that leaves more than are drawn is said to', () => {
  const said = count => text(tooMany({ total: 312, limit: 60, exact: true, suggestions: [{ of: 'Pests', text: 'slug', count, filter: 'name.pest.slug' }] }, () => {}));
  assert.match(said(80), /None of these leaves 60 or fewer by itself/);
  assert.match(said(80), /slug 80/);
  assert.doesNotMatch(said(19), /None of these/);
});

test('a page that is not looked at is not laid out, and leaving ends it', async () => {
  const { shown, asked, made } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  shown.seen(false);
  shown.seen(true);
  assert.deepEqual(made[0].calls.slice(-2), ['halt', 'run']);
  shown.leave();
  assert.equal(made[0].calls.at(-1), 'destroy');
});

test('above the limit there is no picture', async () => {
  const { shown, asked, made } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done({ query: 'q=shade', total: 90, limit: 60, exact: true, too_many: true, suggestions: [] });
  await first;
  assert.equal(made.length, 0);
  assert.match(text(shown.body), /Too many to draw/);
});

test('without a way to draw, the lists still say it', async () => {
  const { shown, asked } = tab(), log = console.error;
  shown.make = () => { throw new Error('The graph needs a browser with WebGL 2.'); };
  console.error = () => {};
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  console.error = log;
  assert.match(text(shown.body), /WebGL 2.*Shared by these documents/);
});

// Ferns lead to Mosses, which share nothing with them but the north bed; and Mosses lead back
const LINKS = [{ from: 7, to: 9, kind: 'embed' }, { from: 7, to: 9, kind: 'link' }, { from: 7, to: 9, kind: 'link' }, { from: 9, to: 7, kind: null },
  { from: 8, to: 8, kind: 'link' }, { from: 8, to: 404, kind: 'link' }];

test('a link is a line of its own from one document to another, once for each direction, with every kind it has', () => {
  const made = buildModel({ ...DRAWING, links: LINKS });
  assert.deepEqual(made.arrows, [{ from: 0, to: 2, kinds: ['embed', 'link'] }, { from: 2, to: 0, kinds: [] }]);
  assert.deepEqual([...made.layers.link.ends], [0, 2, 2, 0]);
  assert.deepEqual([made.near[0].filter(i => i === 2), made.near[2].filter(i => i === 0)], [[2], [0]], 'each is near the other once');
  assert.deepEqual([...buildModel(DRAWING).layers.link.ends], [], 'a drawing from before has none');
  assert.equal(forLayout(made).layers.at(-1).count, 2, 'and the layout pulls them together');
  assert.deepEqual(arrows([{ from: 1, to: 2, kind: 'x' }], new Map()), []);
});

test('two documents that share nothing are joined by their link', () => {
  const made = buildModel({ documents: DRAWING.documents.slice(0, 2), shared: [], links: [{ from: 7, to: 8, kind: 'link' }] });
  assert.deepEqual([made.near, [...made.links]], [[[1], [0]], [1, 1]]);
  assert.equal(brightness(made, 0)[1], 1);
});

test('a link is drawn in the ink of the theme, thicker than what is shared', () => {
  assert.equal(LAYERS.link.token, 'ink');
  assert.ok(LAYERS.link.wide > 1 && LAYERS.link.alpha > Math.max(LAYERS.name.alpha, LAYERS.term.alpha, LAYERS.facet.alpha));
});

test('the head of an arrow is at the rim of the document it leads to, and points there', () => {
  const [tip, left, right] = head([0, 0], [100, 0], 10);
  assert.deepEqual(tip, [90, 0]);
  assert.deepEqual([left[0], right[0], left[1] + right[1]], [81, 81, 0]);
  assert.ok(left[1] !== right[1]);
  assert.equal(head([5, 5], [5, 5], 10), null);
});

test('the links are listed in words: from which to which, and of what kind', () => {
  const done = [], drawing = { ...DRAWING, links: LINKS.slice(0, 2), links_left_out: 3 };
  const made = lists(drawing, { narrow() {}, open: id => done.push(id) });
  const list = made.find(one => one.className === 'linked');
  assert.match(text(made[0]), /Leads to/);
  assert.match(text(list), /2 links between these documents/);
  assert.deepEqual(all(list, 'li').map(text), ['Ferns → Mosses embed', 'Ferns → Mosses link']);
  assert.match(text(list), /3 more links between them are not drawn/);
  all(list, 'button')[1].dispatchEvent(new Event('click'));
  assert.deepEqual(done, [9]);
  assert.equal(lists(DRAWING, {}).find(one => one.className === 'linked'), undefined, 'none, no list');
  assert.doesNotMatch(text(lists(DRAWING, {})[0]), /Leads to/);
});

test('documents that only links join are not said to have nothing that joins them', () => {
  const said = text(lists({ documents: DRAWING.documents, shared: [], left_out: 0, links: LINKS.slice(0, 1) }, {})[1]);
  assert.match(said, /share nothing\. Links join them\./);
});

test('the kind of a link is text, whatever its source wrote', () => {
  const hostile = '<img src=x onerror=alert(1)>';
  const list = linked(DRAWING.documents, [{ from: 7, to: 8, kind: hostile }], 0, () => {});
  assert.deepEqual(all(list, 'img'), []);
  assert.ok(all(list, 'small')[0].children.includes(hostile));
});

test('the page to take away is of the search that is drawn', () => {
  assert.equal(exportOf({ toString: () => 'q=shade&f=facet.room.hall' }), '/export/graph.html?q=shade&f=facet.room.hall');
  assert.equal(exportOf({ toString: () => '' }), '/export/graph.html');
});

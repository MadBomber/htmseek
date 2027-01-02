// The start page, the column, the results, the drawer and the palette: what they work out
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  constructor(tag) { super(); this.tag = tag; }
  children = []; style = { setProperty() {} }; dataset = {}; isConnected = true;
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  toggleAttribute() {} remove() {} setAttribute(name, value) { this[name] = value; }
  get text() { return this.textContent ?? this.children.map(child => child.text ?? child).join(''); }
}
const told = { collection: { name: 'Garden', path: '/c/garden' }, facets: [{ key: 'room', narrow: true, type: 'text' }, { key: 'lent', narrow: true, type: 'boolean' }, { key: 'isbn', narrow: false }],
  wording: { documents: 'garden notes', examples: ['shade', 'What grows in shade?'] }, kinds: [{ type: 'plant', place: 2 }] };
globalThis.location = { hash: '#/search/results?q=shade&d=4' };
globalThis.history = { pushState: (_, __, to) => { location.hash = to; }, replaceState: (_, __, to) => { location.hash = to; } };
globalThis.Node = Element;
globalThis.matchMedia = () => ({ matches: false });
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : new Element(), addEventListener() {}, querySelector: () => null, querySelectorAll: () => [],
  createElement: tag => new Element(tag), createElementNS: (_, tag) => new Element(tag), body: new Element(), documentElement: { dataset: {} },
};
globalThis.addEventListener ??= () => {};
const { read } = await import('../../public/js/query.js');
const { between, bins, named, typed, within, yearsChart } = await import('../../public/js/search/years.js');
const { label, narrower } = await import('../../public/js/search/narrower.js');
const { fold, remember } = await import('../../public/js/search/folds.js');
const { colourOf, row } = await import('../../public/js/search/values.js');
const { groupsOf, newestOf } = await import('../../public/js/views/start.js');
const { missingOf, nearSays, nothing, numbered, offersNear, silence, soleSource } = await import('../../public/js/search/tabs/results.js');
const { byName, line } = await import('../../public/js/search/by_name.js');
const { finder, searches } = await import('../../public/js/components/palette.js');
const { filterOf } = await import('../../public/js/drawer/facets.js');
const { narrowTo } = await import('../../public/js/drawer/parts.js');

test('a bar for each year, also for those without a document', () => {
  assert.deepEqual(bins([[1998, 3], [2001, 4]], [[2001, 2]]).map(Object.values), [[1998, 1998, 3, 0], [1999, 1999, 0, 0], [2000, 2000, 0, 0], [2001, 2001, 4, 2]]);
  assert.deepEqual(bins([], []), []);
});

test('many years share the bars, and none is lost', () => {
  const many = Array.from({ length: 300 }, (_, i) => [1700 + i, 1]), bars = bins(many, many.slice(0, 7));
  assert.ok(bars.length <= 60);
  assert.equal(bars.reduce((sum, bar) => sum + bar.all, 0), 300);
  assert.equal(bars[0].now + bars[1].now, 7);
  assert.equal(bars[1].from, bars[0].to + 1);
  assert.equal(bins([[3, 1], [900, 1]], [])[0].from, 1);
});

test('what is chosen with the pointer or typed is in order', () => {
  const bars = bins([[1998, 3], [2001, 4]], []);
  assert.deepEqual([between(bars, 2, 0), between(bars, 1, 1)], [[1998, 2000], [1999, 1999]]);
  assert.deepEqual([typed('2005', '1998'), typed('', '1998'), typed('', '')], [[1998, 2005], [null, 1998], [null, null]]);
  assert.deepEqual([null, [1999, 2000], [null, 1998], [2001, null]].map(years => bars.map(bar => within(bar, years)).join()), ['true,true,true,true', 'false,true,true,false', 'true,false,false,false', 'false,false,false,true']);
  assert.deepEqual([{ from: 1900, to: 1904 }, { from: 7, to: 7 }].map(named), ['1900 to 1904', '7']);
});

test('a drag over the bars chooses their years, and choosing the same again takes them away', () => {
  const chosen = [], counts = { all: [[1998, 3], [2001, 4]], now: [[1998, 1]], undated: 2 };
  const drag = (years, from, to) => {
    const chart = yearsChart(counts, { years, choose: (...pair) => chosen.push(pair) }).children[0];
    chart.getBoundingClientRect = () => ({ left: 0, width: 400 });
    chart.setPointerCapture = () => {};
    const event = (name, clientX) => Object.assign(new Event(name), { clientX, button: 0, pointerId: 1 });
    [event('pointerdown', from), event('pointermove', to), event('pointerup', to)].forEach(each => chart.dispatchEvent(each));
  };
  drag(null, 350, 120);
  drag(null, 10, 10);
  drag([1998, 1998], 10, 10);
  assert.deepEqual(chosen, [[1999, 2001], [1998, 1998], [null, null]]);
  assert.equal(yearsChart({ all: [], now: [], undated: 2 }, { choose() {} }), null);
});

test('those without a date can be asked for where somebody says how', () => {
  const counts = { all: [[1998, 3]], now: [[1998, 1]], undated: 2 }, asked = [];
  const last = given => yearsChart(counts, { choose() {}, ...given }).children.at(-1).children[0];
  assert.equal(last({}), '2 without a date');
  last({ undated: () => asked.push('none') }).dispatchEvent(new Event('click'));
  assert.deepEqual(asked, ['none']);
});

test('a value has the colour of its kind and gives its filter', () => {
  assert.deepEqual(['facet.room', 'term.beds.', 'name.plant', 'name.stone'].map(of => colourOf(of)), ['var(--document)', 'var(--tag)', 'var(--c2)', 'var(--entity)']);
  const chosen = [], made = row({ text: 'Hall', count: 5, filter: 'facet.room.hall' }, { choose: filter => chosen.push(filter), most: 10 });
  made.dispatchEvent(new Event('click'));
  assert.deepEqual([chosen, made.text], [['facet.room.hall'], 'Hall5']);
});

test('the start page leaves out what tells no documents apart', () => {
  const value = (text, below) => ({ text, below }), eight = Array.from({ length: 8 }, (_, i) => value(`${i}`));
  const groups = groupsOf({ facets: [{ of: 'facet.room', more: false, values: eight }, { of: 'facet.source', more: false, values: [value('One')] }], terms: [{ of: 'term.beds.', more: false, values: [value('Beds', true)] }], names: [] });
  assert.deepEqual(groups.map(({ of, more, values }) => [of, more, values.length]), [['facet.room', true, 7], ['term.beds.', false, 1]]);
});

test('the newest have a date, also when there are too many to sort them all', async () => {
  const hit = (id, date) => ({ id, date }), counts = { years: { all: [[1998, 3], [2005, 4]] } }, asked = [];
  const ask = async query => { asked.push(query.toString()); return { hits: [hit(7, '2005-02-01')] }; };
  const ids = async answer => (await newestOf(answer, ask, 2)).hits.map(one => one.id);
  assert.deepEqual(await ids({ counts, sort: 'newest', hits: [hit(1, '2005-01-01'), hit(2, null), hit(3, '2001-01-01'), hit(4, '1998-01-01')] }), [1, 3]);
  assert.deepEqual(asked, []);
  assert.deepEqual(await ids({ counts, sort: null, hits: [hit(2, null)] }), [7]);
  assert.deepEqual(asked, ['y=1998-2005']);
});

test('the panel says what it lists: the newest of those with a date, or else the latest to arrive', async () => {
  const hit = (id, date) => ({ id, date }), dated = { years: { all: [[2001, 1]] } }, none = { years: { all: [] } };
  const panel = async (counts, hits, sort = 'newest') => { const { title, hits: listed } = await newestOf({ counts, hits, sort }, () => assert.fail('asked again'), 2); return [title, listed.map(one => one.id)]; };
  assert.deepEqual(await panel(dated, [hit(3, '2001-02-01'), hit(1, '2001-01-01')]), ['The newest', [3, 1]]);
  assert.deepEqual(await panel(dated, [hit(1, '2001-01-01'), hit(3, null)]), ['The newest', [1]]);
  assert.deepEqual(await panel(none, [hit(3, null), hit(2, null), hit(1, null)]), ['The latest to arrive', [3, 2]]);
  assert.deepEqual(await panel(none, [hit(3, null)], null), ['The latest to arrive', [3]]);
});

test('why a source has more documents than are found', () => {
  assert.equal(soleSource(read('f=facet.source.3')), '3');
  assert.deepEqual(['', 'q=a&f=facet.source.3', 'f=facet.source.3&y=2001', 'f=facet.source.3&f=facet.source.4', 'f=facet.room.3'].map(each => soleSource(read(each))), [null, null, null, null, null]);
  assert.equal(missingOf({ waiting: 0, failed: 0, twins: 0 }), null);
  assert.equal(missingOf({ waiting: 3, failed: 1, twins: 0 }), 'This source has 4 more documents: 3 wait to be read into the memory, 1 could not be read.');
  assert.match(missingOf({ waiting: 0, failed: 0, twins: 1 }), /1 more document: 1 has the same text/);
});

test('what is close in meaning is asked for only while it is not taken in', () => {
  const offered = { meaning: { offered: true } }, not = { meaning: { offered: false } };
  assert.equal(offersNear(read('q=shade'), offered), true);
  assert.equal(offersNear(read('q=shade'), not), false);
  // the words alone are drawn first, and their answer offers what the search has taken in already
  assert.equal(offersNear(read('q=shade&m=1'), offered), false);
});

test('beside what is close in meaning it says that taking it in can bring more', () => {
  assert.equal(nearSays(3), 'These do not have the words. Taking them in can bring more than are listed here.');
  assert.equal(nearSays(0), 'No document has all of the words. These are about the same. Taking them in can bring more than are listed here.');
});

test('with the number it says how many there are, and that needs no more room', () => {
  assert.equal(nearSays(3, { total: 16, exact: true }), 'These do not have the words. Taking them in gives 16 results.');
  assert.equal(nearSays(0, { total: 1, exact: true }), 'No document has all of the words. These are about the same. Taking them in gives 1 result.');
  assert.equal(nearSays(3, { total: 1000, exact: false }), 'These do not have the words. Taking them in gives at least 1,000 results.');
  assert.ok(nearSays(3, { total: 1e9, exact: false }).length <= nearSays(3).length + 1);
});

test('the number takes the place of the sentence when it comes, and only then', async () => {
  const query = read('q=shade'), asked = [];
  const after = async answer => {
    const says = new Element('p');
    says.append(new Element('span'), new Element('span'));
    await numbered(says, query, 3, async path => { asked.push(path); return answer(says); });
    return [says['data-known'], says.children[1].textContent];
  };
  const number = { taken_in: { total: 16, exact: true } };
  assert.deepEqual(await after(() => number), ['', nearSays(3, number.taken_in)]);
  assert.deepEqual(await after(() => ({ taken_in: null })), [undefined, undefined]);
  assert.deepEqual(await after(() => { throw Object.assign(new Error(), { name: 'AbortError' }); }), [undefined, undefined]);
  assert.deepEqual(await after(says => { says.isConnected = false; return number; }), [undefined, undefined]);
  assert.deepEqual([...new Set(asked)], ['/api/close/total']);
});

test('what is close in meaning is not left out without a word', () => {
  assert.match(silence({ status: 429, message: 'x' }, null, false), /searched a lot.*or sign in\.$/);
  assert.doesNotMatch(silence({ status: 429, message: 'x' }, null, true), /sign in/);
  assert.match(silence({ message: 'The server is gone.' }), /not listed: The server is gone\./);
  assert.match(silence(null, 'The model does not answer.'), /not listed\. The model/);
});

test('the palette asks once for what was typed last, and drops what was overtaken', async () => {
  const asked = [], shown = [], answers = {};
  const find = finder(found => shown.push(found), text => { asked.push(text); return new Promise(done => { answers[text] = done; }); }, 5);
  const wait = () => new Promise(done => setTimeout(done, 15));
  find.typed('f'); find.typed('fe'); await wait();
  find.typed('fern'); await wait();
  answers.fern(['Fern']); answers.fe(['Fence']); await wait();
  assert.deepEqual([asked, shown], [['fe', 'fern'], [['Fern']]]);
  find.typed('');
  assert.deepEqual(shown.at(-1), []);
});

test('the palette says when it cannot look, and always offers the search', async () => {
  const said = [], find = finder((found, error) => said.push(error?.message), () => Promise.reject(new Error('Too many')), 0);
  find.typed('x');
  await new Promise(done => setTimeout(done, 10));
  assert.deepEqual(said, ['Too many']);
  assert.deepEqual(searches('a&b').map(({ href }) => href), ['#/search/results?q=a%26b']);
  assert.deepEqual(searches(''), []);
});

test('a facet in the drawer narrows when it is one to narrow by', () => {
  assert.deepEqual([filterOf('room', 'hall', told.facets), filterOf('lent', 'yes', told.facets), filterOf('isbn', '7', told.facets), filterOf('other', '7', told.facets)], ['facet.room.hall', 'facet.lent.true', null, null]);
});

test('a link of the drawer adds to the search, once', () => {
  assert.equal(narrowTo('name.plant.fern').href, '#/search/results?q=shade&f=name.plant.fern');
  assert.equal(narrowTo(null), null);
  location.hash = '#/search/charts?f=name.plant.fern';
  assert.equal(narrowTo('name.plant.fern'), false);
  assert.equal(narrowTo('facet.room.hall').href, '#/search/charts?f=name.plant.fern&f=facet.room.hall');
  location.hash = '#/graph';
  assert.equal(narrowTo('facet.room.hall').href, '#/search/results?f=facet.room.hall');
});

test('the button of a narrow screen says how many choices narrow the search, without the words', () => {
  assert.deepEqual(['q=shade', 'q=shade&f=facet.room.hall', 'f=facet.room.hall&f=name.plant.fern&y=2001-2005'].map(text => label(read(text))), ['Narrow', 'Narrow (1)', 'Narrow (3)']);
});

test('a section is closed until it is opened, and is open again when it is drawn anew', () => {
  const kept = new Set(), made = () => fold({ key: 'facet.room', title: 'Room', chosen: 2 }, 'values', kept);
  assert.ok(!made().open);
  assert.match(made().text, /Room.*2 chosen/);
  remember('facet.room', true, kept);
  assert.equal(made().open, '');
  remember('facet.room', false, kept);
  assert.ok(!made().open);
  assert.doesNotMatch(fold({ key: 'years', title: 'Years' }, 'chart', kept).text, /chosen/);
});

test('the column opens, and closing it leads back to where the reader was', () => {
  const classes = new Set(), stage = { scrollTop: 120 }, page = new Element(), side = new Element();
  page.classList = { toggle: (name, on) => on ? classes.add(name) : classes.delete(name) };
  const focused = [], button = narrower({ page, side, scrolled: () => stage });
  side.focus = () => { focused.push('side'); document.activeElement = side; };
  side.contains = one => one === side;
  button.button.focus = () => focused.push('button');
  const press = () => button.button.dispatchEvent(new Event('click'));
  button.close();
  assert.equal(stage.scrollTop, 120);
  press();
  assert.deepEqual([[...classes], button.button.textContent, button.button['aria-expanded']], [['narrowing'], 'Close', 'true']);
  button.update(read('f=facet.room.hall'));
  assert.equal(button.button.textContent, 'Close');
  stage.scrollTop = 900;
  press();
  assert.deepEqual([[...classes], button.button.textContent, stage.scrollTop, focused], [[], 'Narrow (1)', 120, ['side', 'button']]);
});

// ── what is called by the words: by_name.js ──
const KYLE = { text: 'Kyle Reed', of: 'authors', count: 1, filter: 'facet.authors.Kyle Reed' };

test('what has the words for its name is offered with its number, and nothing is said when nothing has', () => {
  const chosen = [], made = line([KYLE], 'kyle', filter => chosen.push(filter));
  assert.match(made.text, /Found by the name “kyle”:.*Authors:.*Kyle Reed.*1/);
  made.children[1].children[0].dispatchEvent(new Event('click'));
  assert.deepEqual(chosen, [KYLE.filter]);
  assert.equal(line([], 'kyle', () => {}), false);
});

test('it is asked for once for a search, when the results are there, and takes the place of the words', async () => {
  const asked = [], went = [], query = read('q=kyle&f=facet.room.hall&m=1');
  const state = { ask: async path => { asked.push(path); return { called: [KYLE] }; }, now: () => ({ query }), go: change => went.push(change.query.toString()) };
  const named = byName(state, {});
  await named.update({ query, answer: null });
  assert.deepEqual(asked, []);
  await named.update({ query, answer: {} });
  await named.update({ query: query.onPage(2), answer: {} });
  assert.deepEqual(asked, ['/api/called']);
  named.element.children[0].children[1].children[0].dispatchEvent(new Event('click'));
  assert.deepEqual(went.map(each => read(each).filters), [['facet.room.hall', KYLE.filter]]);
  assert.deepEqual([read(went[0]).words, read(went[0]).meaning], [null, false]);
  await named.update({ query: read('f=facet.room.hall'), answer: {} });
  assert.deepEqual([asked.length, named.element.children.length], [1, 0], 'without words there is no line');
});

test('an answer that comes after another search draws nothing', async () => {
  let end;
  const named = byName({ ask: () => new Promise(done => { end = done; }) }, {});
  const late = named.update({ query: read('q=kyle'), answer: {} });
  await named.update({ query: read(''), answer: {} });
  end({ called: [KYLE] });
  await late;
  assert.equal(named.element.children.length, 0);
});

test('a search without results says where the words were looked for', () => {
  assert.match(nothing(read('q=kyle'), { total: 0 }).text, /No text has “kyle” in it.*not in what is only noted beside them/);
  assert.match(nothing(read('f=facet.room.hall'), { total: 0 }).text, /Nothing matches all of that/);
  assert.match(nothing(read('q=kyle&p=9'), { total: 3 }).text, /There is no such page/);
});

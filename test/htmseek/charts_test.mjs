// The charts of the Distributions tab: what they are drawn from, and what a mark narrows to
import test from 'node:test';
import assert from 'node:assert/strict';

const told = { collection: { slug: 'garden', path: '/c/garden' }, views: {}, wording: { documents: 'books' }, vocabularies: [] };
globalThis.location = { hash: '' };
globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: JSON.stringify(told) } : null, addEventListener() {},
  querySelector: () => null, querySelectorAll: () => [], body: { dataset: {} }, documentElement: { dataset: { theme: 'light' } },
  createElement: () => ({ getContext: () => ({ measureText: text => ({ width: text.length * 6 }) }) }),
};

const { read } = await import('../../public/js/query.js');
const { chartsOf } = await import('../../public/js/search/tabs/charts.js');
const { yearRows, pick } = await import('../../public/js/observatory/years.js');
const { both, cells, spanned, gridChart } = await import('../../public/js/observatory/grid.js');
const { valuesChart } = await import('../../public/js/observatory/values.js');

const years = { now: [[2001, 2], [2003, 1]], all: [[1999, 4], [2001, 5], [2003, 1]], undated: 1 };
const grid = { spans: [[2001, 2001], [2002, 2003]], rows: [{ text: 'fern', label: 'Plants', place: 2, filter: 'name.plant.fern', total: 3, cells: [2, 0] }] };
const group = { of: 'facet.room', label: 'room', under: null, more: false, values: [{ text: 'hall', count: 3, filter: 'facet.room.hall', on: false }] };

test('every year from the first to the last has a row', () => {
  assert.deepEqual(yearRows(years).map(row => [row.year, row.these, row.all]), [[1999, 0, 4], [2000, 0, 0], [2001, 2, 5], [2002, 0, 0], [2003, 1, 1]]);
  assert.deepEqual(yearRows(years, [2001, null]).map(row => row.on), [false, false, true, true, true]);
  assert.deepEqual(yearRows({ now: [], all: [] }), []);
});

test('a click on a year takes it, another click lets it go, and a drag takes all between', () => {
  const none = read('q=shade'), one = pick(none, 2001, 2001);
  assert.equal(one.toString(), 'q=shade&y=2001');
  assert.equal(pick(one, 2001, 2001).toString(), 'q=shade');
  assert.equal(pick(one, 2005, 1998).toString(), 'q=shade&y=1998-2005');
});

test('a square narrows to its name and its years, in one step', () => {
  assert.equal(both(read('q=shade&y=1990-2005'), 'name.plant.fern', 2002, 2003).toString(), 'q=shade&f=name.plant.fern&y=2002-2003');
  assert.equal(both(read('f=name.plant.fern'), 'name.plant.fern', 2001, 2001).toString(), 'f=name.plant.fern&y=2001');
  assert.deepEqual(cells({ grid }).map(cell => [cell.from, cell.to, cell.count, cell.colour]), [[2001, 2001, 2, 'var(--c2)'], [2002, 2003, 0, 'var(--c2)']]);
  assert.deepEqual([spanned([2001, 2001]), spanned([2001, 2004]), spanned([2001, 2004], true)], ['2001', '2001 to 2004', '’01–’04']);
});

test('a mark tells what to narrow by, and an empty square nothing', () => {
  const told = [], context = { query: read(''), narrow: filter => told.push(filter), go: query => told.push(query.toString()) };
  valuesChart(group, 'books').click({ filter: 'facet.room.hall' }, context);
  gridChart('books').click(cells({ grid })[0], context);
  gridChart('books').click(cells({ grid })[1], context);
  assert.deepEqual(told, ['facet.room.hall', 'f=name.plant.fern&y=2001']);
});

test('the words are those of the collection, the titles those of the counts', () => {
  const made = chartsOf({ total: 3, years, grid, groups: [group] }, read(''));
  assert.deepEqual(made.map(one => [one.chart.title, Boolean(one.wide)]), [['These books over time', true], ['What they name, and when', true], ['Room', false]]);
  assert.equal(made[2].chart.says(made[2].data), 'hall has the most, 3 of 3 books.');
  assert.deepEqual(chartsOf({ total: 0, years, grid: null, groups: [] }, read('')), []);
});

const { load, hold } = await import('../../public/js/search/tabs/charts.js');
const { asView } = await import('../../public/js/observatory/extension.js');
const { carried, restore } = await import('../../public/js/observatory/figure.js');
const { leadsNowhere, yearsChart } = await import('../../public/js/observatory/years.js');

const element = () => ({ inert: false, setAttribute() {}, removeAttribute() {} });
const never = () => new Promise(() => {});

test('while another search is counted nothing can be clicked', () => {
  const mine = { element: element(), panels: element(), others: element(), status: {}, figures: [], turn: 0, state: { ask: never } };
  load(mine, read('q=shade'));
  assert.deepEqual([mine.panels.inert, mine.others.inert], [true, true]);
});

test('a chart of a plugin cannot be clicked until it is drawn anew', async () => {
  globalThis.ResizeObserver = class { observe() {} disconnect() {} };
  const figure = { root: { inert: false, classList: { add() {}, remove() {} } }, focusKey: () => null, refocus() {}, leave() {}, fill() {}, draw: async () => {} };
  let answered;
  const view = asView({}, '/api/x/shelf/rooms', () => figure), place = { replaceChildren() {} };
  const first = view.mount(place, { query: read(''), ask: () => new Promise(done => { answered = done; }) });
  assert.equal(figure.root.inert, true);
  answered({});
  await first;
  assert.equal(figure.root.inert, false);
});

test('a table stays a table, and keeps the focus, when the numbers are new', () => {
  const figure = (name, table, focus) => ({ chart: { name }, table, focusKey: () => focus, flipped: 0, flip() { this.flipped += 1; }, refocus(key) { this.focused = key; } });
  const kept = carried([figure('years', null, null), figure('facet.room', {}, 'hall')]);
  assert.deepEqual([[...kept.tables], kept.focus], [['facet.room'], { name: 'facet.room', key: 'hall' }]);
  const made = [figure('years'), figure('facet.room')];
  restore(made, kept);
  assert.deepEqual(made.map(one => [one.flipped, one.focused]), [[0, undefined], [1, 'hall']]);
});

test('where a second value widens, no number is said to be part of the total', () => {
  const [, chart] = chartsOf({ total: 2, years, grid: null, groups: [{ ...group, widens: true }] }, read('f=facet.room.cellar'));
  const said = chart.chart.says(chart.data);
  assert.equal(said, 'hall has the most, 3. These are counted as if no room were chosen: choosing another adds it.');
});

test('what most documents have is a value, and "none" only when there is nothing else', () => {
  const says = values => valuesChart(group, 'books').says({ values, total: 9 });
  const none = { text: 'none', count: 5, filter: 'facet.lacks.room', on: false };
  assert.equal(says([none, ...group.values]), 'hall has the most, 3 of 9 books.');
  assert.equal(says([none]), 'none has the most, 5 of 9 books.');
});

test('the year with the most is one of those chosen', () => {
  const chart = yearsChart('books');
  assert.equal(chart.says({ years, chosen: [2002, 2003] })[0], '2003 has the most, 1.');
});

test('one without a date is one', () => {
  const chart = yearsChart('books');
  assert.equal(chart.says({ years, chosen: null })[1], ' 1 without a date is not shown.');
  assert.equal(chart.says({ years: { ...years, undated: 1200 }, chosen: null })[1], ' 1,200 without a date are not shown.');
  assert.equal(chart.says({ years: { ...years, undated: 0 }, chosen: null })[1], '');
});

test('a year in which there is nothing is not chosen', () => {
  assert.equal(leadsNowhere(read('y=2001'), 2002, 2002, 0), true);
  assert.equal(leadsNowhere(read(''), 2002, 2002, 0), true);
  assert.equal(leadsNowhere(read('y=2002'), 2002, 2002, 0), false); // it is let go
  assert.equal(leadsNowhere(read(''), 2001, 2002, 0), false);
  globalThis.Node = class { append() {} setAttribute() {} addEventListener() {} };
  const make = document.createElement;
  document.createElement = () => new Node();
  const told = [], table = yearsChart('books').table({ years: { now: [[2001, 2]], all: [[1999, 4], [2001, 5]], undated: 0 }, chosen: null }, { query: read(''), go: query => told.push(query) });
  assert.deepEqual(table.rows.map(row => typeof row[0]), ['object', 'string']);
  document.createElement = make;
});

test('a drag that is let go outside the plot is over', () => {
  let outside;
  globalThis.addEventListener = (name, work) => { if (name === 'mouseup') outside = work; };
  const told = [], context = { query: read(''), go: query => told.push(query.toString()) }, { events } = yearsChart('books');
  events.mousedown({ year: 2001 }, context);
  outside();
  events.mouseup({ year: 2003, these: 1 }, context);
  assert.deepEqual(told, []);
});

const { Figure } = await import('../../public/js/observatory/figure.js');

test('focus is given back once what holds the chart is released', () => {
  const holder = new EventTarget();
  let held = holder, focused = 0;
  const figure = Object.assign(Object.create(Figure.prototype), { root: { closest: () => held }, toggle: { focus: () => { focused += 1; } }, table: null });
  figure.refocus('hall');
  assert.equal(focused, 0);
  held = null;
  holder.dispatchEvent(new Event('released'));
  assert.equal(focused, 1);
});

test('the tab says when it releases the charts of plugins', async () => {
  const others = Object.assign(new EventTarget(), element()), released = [];
  others.addEventListener('released', () => released.push(others.inert));
  const mine = { element: element(), panels: element(), others, status: {}, figures: [], turn: 0, signal: { aborted: false }, state: { ask: async () => { throw Object.assign(new Error('stopped'), { name: 'AbortError' }); } } };
  hold(mine, true);
  hold(mine, false);
  assert.deepEqual(released, [false]);
});

const plain = () => ({ classList: { add() {}, remove() {}, toggle() {} }, replaceChildren() {}, setAttribute() {} });

test('a table of the last numbers does not stay when there is nothing to draw', () => {
  let removed = 0;
  const figure = Object.assign(Object.create(Figure.prototype), { chart: { empty: () => true }, root: plain(), toggle: plain(), says: plain(), extra: plain(), table: { remove: () => { removed += 1; } } });
  figure.fill({});
  assert.deepEqual([removed, figure.table], [1, null]);
});

// a chart of a plugin, and the element it is in
const pluginChart = () => {
  globalThis.ResizeObserver = class { observe() {} disconnect() {} };
  const place = { held: [], replaceChildren(...all) { this.held = all; } };
  const root = { inert: false, classList: { add() {}, remove() {} }, get isConnected() { return place.held.includes(root); } };
  const figure = { root, filled: [], focusKey: () => null, refocus() {}, leave() {}, fill(data) { this.filled.push(data.total); }, draw: async () => {} };
  return { place, figure, view: asView({}, '/api/x/shelf/rooms', () => figure) };
};

test('after an error the next good answer shows', async () => {
  const { place, figure, view } = pluginChart();
  await assert.rejects(view.mount(place, { query: read('q=a'), ask: async () => { throw new Error('too many'); } }));
  place.replaceChildren('the message'); // as components/extensions.js does
  await view.update(place, { query: read('q=a'), ask: async () => ({ total: 2 }) });
  assert.deepEqual([place.held, figure.filled], [[figure.root], [2]]);
});

test('a chart of a plugin is asked for again when the collection has another total', async () => {
  const { place, figure, view } = pluginChart();
  let total = 3;
  const given = answer => ({ query: read('q=a'), answer, ask: async () => ({ total }) });
  await view.mount(place, given(null));
  await view.update(place, given({ total: 3 }));
  total = 4;
  await view.update(place, given({ total: 4 }));
  await view.update(place, given(null));
  assert.deepEqual(figure.filled, [3, 4]);
});

const { said, teller } = await import('../../public/js/charts.js');

test('what a mark says is the card of a tooltip: the field called title heads it, the others are lines', () => {
  assert.deepEqual(said({ title: 'Hall', Year: 2001, Notes: '1,234' }), { title: 'Hall', lines: [['Year', '2001'], ['Notes', '1,234']] });
  assert.deepEqual(said({ Year: 2001 }), { title: undefined, lines: [['Year', '2001']] });
  assert.equal(said('a word'), 'a word');
  assert.equal(said(7), '7');
  assert.deepEqual(said(['a', 2]), { lines: ['a', '2'] });
  assert.deepEqual(said({ title: 'Hall', more: { a: 1 } }).lines, [['more', '{"a":1}']]);
  assert.deepEqual([said(null), said(undefined), said('')], [null, null, null]);
});

test('the tooltip of a mark follows the pointer: it is written once for a mark, and taken away when the pointer leaves it', () => {
  const did = [], tell = teller({ show: what => did.push(what), hide: () => did.push('hidden') });
  tell(null, {}, {}, { title: 'Hall', Notes: 9 });
  tell(null, {}, {}, { title: 'Hall', Notes: 9 }); // the pointer moves on the same mark
  tell(null, {}, {}, { title: 'Stairs', Notes: 2 });
  tell(null, {}, {}, null);
  tell(null, {}, {}, null);
  assert.deepEqual(did, [{ title: 'Hall', lines: [['Notes', '9']] }, { title: 'Stairs', lines: [['Notes', '2']] }, 'hidden']);
});

test('a chart that goes takes its tooltip with it, and one that showed none takes nothing away', () => {
  const did = [], tell = teller({ show: what => did.push(what), hide: () => did.push('hidden') });
  tell.stop();
  assert.deepEqual(did, []);
  tell(null, {}, {}, 'a word');
  tell.stop();
  tell.stop();
  assert.deepEqual(did, ['a word', 'hidden']);
});

const { numbersOf, told: toldBy } = await import('../../public/js/numbers.js');
const { heard } = await import('../../public/js/charts.js');

test('the table under a chart says what its tooltips say, wherever in the specification they are', () => {
  const tooltip = [{ field: 'year', title: 'Year' }, { field: 'n' }], rows = [{ year: 2001, n: 2, other: 'x' }, { year: 2002 }];
  const table = { head: ['Year', 'n'], data: rows, rows: [[2001, 2], [2002, '']] };
  assert.deepEqual(toldBy({ data: { values: rows }, encoding: { tooltip }, layer: [{ mark: 'bar' }] }), table);
  assert.deepEqual(toldBy({ data: { values: rows }, layer: [{ mark: 'rule' }, { mark: 'bar', encoding: { tooltip } }] }), table, 'a layer has the rows of the whole');
  assert.deepEqual(toldBy({ layer: [{ data: { values: [{}] }, encoding: {} }, { data: { values: rows }, encoding: { tooltip } }] }), table, 'or its own');
  assert.equal(toldBy({ data: { values: rows }, encoding: {} }), null);
  assert.equal(numbersOf({ data: { values: rows } }, 'A chart'), null, 'nothing to open where no tooltip says anything');
  assert.equal(numbersOf({ data: { values: [] }, encoding: { tooltip } }, 'A chart'), null);
});

test('a chart of a plugin cannot bring a tooltip handler of its own', () => {
  const spec = { mark: 'bar', usermeta: { mine: 1, embedOptions: { tooltip: false, renderer: 'canvas' } } };
  assert.deepEqual(heard(spec), { mark: 'bar', usermeta: { mine: 1, embedOptions: { renderer: 'canvas' } } });
  assert.equal(spec.usermeta.embedOptions.tooltip, false, 'the plugin\'s own is as it was');
  const plain = { mark: 'bar' };
  assert.equal(heard(plain), plain);
});

test('what a finger brings stays when it is lifted, and comes again when the same mark is touched again', () => {
  let finger = true;
  const told = [], tell = teller({ show: what => told.push(what.lines[0][1]), hide: () => told.push('gone'), fingered: () => finger });
  const touch = type => ({ type, pointerType: 'touch' });
  tell(null, touch('pointerdown'), null, { n: 1 });
  tell(null, { type: 'mouseout' }, null, null); // as a browser says it after a tap
  tell(null, touch('pointerdown'), null, { n: 1 });
  assert.deepEqual(told, ['1', '1']);
  finger = false;
  tell(null, { type: 'mouseout' }, null, null);
  assert.deepEqual(told, ['1', '1', 'gone']);
});

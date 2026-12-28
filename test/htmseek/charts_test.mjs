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

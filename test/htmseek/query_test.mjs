// The query as the browser reads and writes it. Run by query_test.rb, or alone:
//   node --test test/htmseek/query_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { Query, filter, parts, read } from '../../public/js/query.js';

const cases = JSON.parse(readFileSync(new URL('../fixtures/queries.json', import.meta.url)));
const many = (count, text) => Array.from({ length: count }, (_, index) => text(index + 1)).join('&');

test('the cases Ruby reads too', () => {
  for (const { given, canonical, fingerprint, malformed } of cases) {
    const query = read(given);
    assert.equal(String(query), canonical, given);
    assert.equal(query.fingerprint(), fingerprint, given);
    assert.equal(query.dropped.length > 0, malformed, given);
    assert.ok(read(String(query)).equals(query), given);
  }
});

test('what cannot be read is named', () => {
  assert.deepEqual(read('q=shade&f=mood.x.sad&y=2010-2005').dropped, ['mood.x.sad', '2010-2005']);
  assert.deepEqual(read(null).dropped, []);
});

test('the fields', () => {
  const query = read('q=deep+shade&f=facet.room.hall&y=1998-&m=1&s=oldest&p=2');
  assert.deepEqual({ ...query }, { words: 'deep shade', filters: ['facet.room.hall'], years: [1998, null], meaning: true, sort: 'oldest', page: 2, dropped: [] });
  assert.deepEqual(read('y=2005').years, [2005, 2005]);
});

test('the limits', () => {
  assert.equal([...read(`q=${'🌿'.repeat(300)}`).words].length, 300);
  assert.equal(read(`q=${'é'.repeat(301)}`).words, null);
  assert.equal(read(`f=facet.room.${'x'.repeat(501)}`).filters.length, 0);
  assert.equal(read(`f=only..${many(101, String).replaceAll('&', '-')}`).filters.length, 0);
  const crowded = read(many(21, each => `f=facet.room.${each}`));
  assert.deepEqual([crowded.filters.length, crowded.dropped], [20, ['facet.room.21']]);
  assert.deepEqual([read(`x=${'x'.repeat(3998)}`).dropped.length, read(`x=${'x'.repeat(3999)}`).dropped.length], [0, 1]);
});

test('a filter is text, and has parts', () => {
  assert.equal(filter('term', '', 'beds:north'), 'term..beds:north');
  assert.equal(filter('only', null, '1-2'), 'only..1-2');
  assert.deepEqual(parts('facet.title.No. 5'), { kind: 'facet', key: 'title', value: 'No. 5' });
});

test('every change but the page goes back to page one, and leaves the old query as it was', () => {
  const query = read('q=shade&f=facet.room.hall&p=3');
  const written = {
    with: query.with('name.plant.fern'), without: query.without('facet.room.hall'), toggle: query.toggle('facet.room.hall'),
    search: query.search('  the   sun '), nothing: query.search(' '), years: query.inYears(2001, 2004), open: query.inYears(null, 2004),
    all: query.inYears(2001, 2004).inYears(null, null), meaning: query.byMeaning(true), sort: query.sortedBy('newest'), page: query.onPage(7), clear: query.clear()
  };
  assert.deepEqual(Object.fromEntries(Object.entries(written).map(([name, each]) => [name, String(each)])), {
    with: 'q=shade&f=facet.room.hall&f=name.plant.fern', without: 'q=shade', toggle: 'q=shade',
    search: 'q=the+sun&f=facet.room.hall', nothing: 'f=facet.room.hall', years: 'q=shade&f=facet.room.hall&y=2001-2004', open: 'q=shade&f=facet.room.hall&y=-2004',
    all: 'q=shade&f=facet.room.hall', meaning: 'q=shade&f=facet.room.hall&m=1', sort: 'q=shade&f=facet.room.hall&s=newest', page: 'q=shade&f=facet.room.hall&p=7', clear: ''
  });
  assert.equal(String(query), 'q=shade&f=facet.room.hall&p=3');
  assert.throws(() => { query.words = 'sun'; });
});

test('nothing changes when a filter is there already, or not at all', () => {
  const query = read('f=facet.room.hall&p=2');
  assert.equal(query.with('facet.room.hall'), query);
  assert.equal(query.without('name.plant.fern'), query);
});

test('one document to be like takes the place of the other', () => {
  assert.equal(String(read('f=like..1&f=facet.room.hall').with('like..2')), 'f=facet.room.hall&f=like..2');
});

test('there is an end to adding', () => {
  const full = read(many(20, each => `f=facet.room.${each}`)), like = read(`${many(19, each => `f=facet.room.${each}`)}&f=like..1`);
  assert.deepEqual([full.isFull, full.without('facet.room.1').isFull], [true, false]);
  assert.equal(full.with('facet.room.hall'), full);
  assert.equal(full.toggle('facet.room.20').filters.length, 19);
  assert.ok(like.with('like..2').has('like..2'));
});

test('the same search, and an empty one', () => {
  assert.ok(read('f=facet.room.hall&f=name.plant.fern').equals(read('f=name.plant.fern&f=facet.room.hall')));
  assert.ok(!read('q=shade').equals(read('q=shade&p=2')));
  assert.ok(!read('').equals(null));
  assert.ok(new Query().isEmpty && read('p=2&s=newest').isEmpty && !read('y=1998').isEmpty);
});

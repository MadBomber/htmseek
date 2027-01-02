// The page that was taken away, and how it is filled, without a browser. Run by export_test.rb, or alone:
//   node --test test/htmseek/taken_graph_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

class Element {
  constructor(tag) { Object.assign(this, { tag, children: [], attributes: {}, className: '', listeners: {} }); }
  append(...all) { this.children.push(...all); }
  setAttribute(name, value) { this.attributes[name] = value; }
  addEventListener(name, act) { this.listeners[name] = act; }
}
globalThis.Node = Element;
globalThis.document = { createElement: tag => new Element(tag), getElementById: () => null, querySelector: () => null };

const { filled, named, save } = await import('../../public/js/graph/save.js');
const { about, documentCard, fitting, sharedCard } = await import('../../public/js/graph/alone.js');
const { onPaper, recoloured } = await import('../../public/js/graph/sheet.js');

const PAGE = '<p></p><script type="application/json" id="kept">null</script><p></p>';
const DATA = {
  wording: 'notes', total: 2, exact: true, links: [{ from: 1, to: 2, kind: 'embed' }, { from: 1, to: 404, kind: null }],
  documents: [{ id: 1, title: 'Ferns', date: '2001-02-03' }, { id: 2, title: 'Mosses', date: null }],
  shared: [{ label: 'Room', text: 'hall', filter: 'facet.room.hall', documents: [1, 2] }],
  details: { 1: { text: 'Shade.', url: 'https://example.org/ferns', facts: [['Room', 'hall']] }, 2: { url: 'javascript:alert(1)' } }
};
const flat = parts => parts.flatMap(one => one?.children ? [one, ...flat(one.children)] : [one]);
const words = parts => flat(parts).filter(one => typeof one === 'string');
const press = (parts, name) => flat(parts).find(one => one?.tag === 'button' && one.children.includes(name)).listeners.click();

test('what is kept is written into the page, and cannot end the element it stands in', () => {
  const kept = { searched: ['</script><b>$& $1'] }, made = filled(PAGE, kept), inside = made.match(/id="kept">(.*?)<\/script>/)[1];
  assert.deepEqual(JSON.parse(inside), kept);
  assert.equal(made.split('</script>').length, 2);
  assert.throws(() => filled('<p></p>', kept), /no graph that could be kept/);
});

test('the file has the name that the server gives it', () => {
  assert.equal(named('attachment; filename="garden-graph.html"; filename*=UTF-8\'\'garden-graph.html'), 'garden-graph.html');
  assert.equal(named(null), 'graph.html');
});

test('the file is put by when it is whole; a server that refuses or is silent is told in words', async () => {
  const put = [], keep = (...given) => put.push(given), before = globalThis.fetch;
  try {
    globalThis.fetch = async () => ({ ok: true, text: async () => PAGE, headers: new Map([['content-disposition', 'attachment; filename="a.html"']]) });
    await save('/export', { theme: 'dark' }, { put: keep });
    assert.deepEqual([put[0][1], put[0][0].includes('{"theme":"dark"}')], ['a.html', true]);
    globalThis.fetch = async () => ({ ok: false, status: 429, json: async () => ({ error: 'Too many.' }) });
    await assert.rejects(save('/export', {}, { put: keep }), /Too many/);
    globalThis.fetch = async () => { throw new TypeError('failed'); };
    await assert.rejects(save('/export', {}, { put: keep }), /does not answer/);
    assert.equal(put.length, 1);
  } finally { globalThis.fetch = before; }
});

test('the page says how much it shows of what, and what was searched for', () => {
  assert.equal(about(DATA), '2 notes.');
  assert.equal(about({ ...DATA, total: 41 }, ['“shade”', '2006']), '2 of 41 notes. Searched for: “shade”, 2006.');
  assert.equal(about(DATA, [], ['Room', 'hall']), '2 notes. Hidden by who sent it: Room, hall.');
  assert.equal(about({ ...DATA, total: 1000, exact: false }), '2 of more than 1,000 notes.');
});

test('how a picture stood is used only when it is one of this drawing', () => {
  const standing = { places: [[1, 2, 3], [4, 5, 6]] };
  assert.equal(fitting(standing, 2), standing);
  for (const none of [null, undefined, {}, { places: [[1, 2, 3]] }, { places: [[1, 2, 3], [4, null, 6]] }]) assert.equal(fitting(none, 2), null);
});

test('a document shows its text, what it shares and what it leads to, and leads on from there', () => {
  const went = [], card = documentCard(DATA.documents[0], DATA, id => went.push(id), filter => went.push(filter));
  for (const one of ['Ferns', '2001-02-03', 'Shade.', 'Room: hall', 'It leads to', 'Mosses']) assert.ok(words(card).includes(one), one);
  assert.ok(!words(card).includes('To it leads'));
  press(card, 'Room: hall');
  press(card, 'Mosses');
  assert.deepEqual(went, ['facet.room.hall', 2]);
  assert.ok(words(documentCard(DATA.documents[1], DATA)).includes('To it leads'));
});

test('only an address of the web is a link', () => {
  const links = one => flat(documentCard(one, DATA)).filter(each => each?.tag === 'a').length;
  assert.deepEqual(DATA.documents.map(links), [1, 0]);
});

test('what is shared shows the documents that have it', () => {
  const went = [], card = sharedCard(DATA.shared[0], DATA, id => went.push(id));
  assert.ok(words(card).includes('Room. Notes that have it: 2'));
  press(card, 'Ferns');
  assert.deepEqual(went, [1]);
});

test('on paper the documents get their names first', () => {
  assert.deepEqual(onPaper({ N: 4, documents: 2, links: [1, 5, 2, 9] }), [1, 0, 3, 2]);
});

test('for the paper the things of the scene get other colours, and their own again after it', () => {
  class MeshLambertMaterial { constructor(given) { Object.assign(this, given); } dispose() { this.disposed = true; } }
  const own = [{ token: 'document' }, {}, {}, {}];
  const things = [{ __graphObjType: 'node', material: own[0] }, { __graphObjType: 'link', __data: { layer: 'name' }, material: own[1] }, { __linkThreeObjType: 'arrow', material: own[2] }, { material: own[3] }, {}];
  const back = recoloured({ traverse: act => things.forEach(act) }, { ink: 'ink', points: { document: 'blue one' }, lines: { name: 'orange one' } }, { MeshLambertMaterial });
  assert.deepEqual(things.map(one => one.material?.color), ['blue one', 'orange one', 'ink', undefined, undefined]);
  const [lent] = things.map(one => one.material);
  back();
  assert.deepEqual(things.slice(0, 4).map(one => one.material), own);
  assert.ok(lent.disposed);
});

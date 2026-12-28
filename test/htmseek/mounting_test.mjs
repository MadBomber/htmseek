// Views of plugins that are mounted again before they are ready
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  children = []; parent = null; style = { setProperty() {} }; dataset = {};
  classList = { add() {}, remove() {}, toggle() {} };
  append(...all) { for (const one of all) { if (one instanceof Element) one.parent = this; this.children.push(one); } }
  replaceChildren(...all) { for (const one of this.children) if (one instanceof Element) one.parent = null; this.children = []; this.append(...all); }
  remove() { if (this.parent) this.parent.children = this.parent.children.filter(one => one !== this); this.parent = null; }
  setAttribute() {}
}
globalThis.Node = Element;
globalThis.document = { getElementById: () => null, addEventListener() {}, querySelector: () => null, querySelectorAll: () => [], createElement: () => new Element(), createElementNS: () => new Element(), body: new Element(), documentElement: { dataset: {} } };
const { add } = await import('../../public/js/components/extensions.js');

// A plugin's script: mount waits until it is told, and draws; unmount takes away what is in that element
globalThis.waiting = [];
globalThis.alive = new Map();
const script = `data:text/javascript,${encodeURIComponent(`
  export async function mount(element, { item }) { await new Promise(go => waiting.push(go)); alive.set(element, item); element.append(item); }
  export function unmount(element) { alive.delete(element); }`)}`;
const view = { title: 'A', script }, turn = () => new Promise(done => setTimeout(done, 5));

test('a round that is late does not stop the one after it', async () => {
  const place = new Element();
  const first = add(view, place, 'first'); await turn();
  first.leave();
  const second = add(view, place, 'second'); await turn();
  waiting[1](); await second.ready;
  waiting[0](); await first.ready;
  assert.deepEqual([...alive.values()], ['second']);
  assert.deepEqual(place.children.map(one => one.children), [['second']]);
  second.leave();
  assert.equal(alive.size, 0);
  assert.equal(place.children.length, 0);
});

test('one that was left before its script came is never mounted', async () => {
  globalThis.waiting = [];
  const { leave, ready } = add(view, new Element(), 'x');
  leave(); await ready;
  assert.equal(waiting.length, 0);
});

test('one that breaks says so in its own place, unless it was left', async () => {
  const place = new Element(), bad = { title: 'B', script: 'data:text/javascript,export const mount = () => { throw new Error("no"); }' }, log = console.error;
  console.error = () => {};
  await add(bad, place, 1).ready;
  console.error = log;
  assert.equal(place.children.length, 1);
  assert.equal(place.children[0].children.length, 1);
});

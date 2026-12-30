// Tooltips that a large pointer does not cover: where they go, what the browser keeps of the pointer, what they say
import test from 'node:test';
import assert from 'node:assert/strict';

class Element {
  constructor(tag) { this.localName = tag; this.className = ''; this.textContent = ''; this.children = []; this.attributes = {}; }
  append(...all) { this.children.push(...all); }
  setAttribute(name, value) { this.attributes[name] = String(value); }
  get text() { return this.textContent + this.children.map(one => typeof one === 'string' ? one : one.text).join(''); }
}
globalThis.document = { createElement: tag => new Element(tag) };

const { arrow, beside, clear, touching, GAP, WIDE } = await import('../../public/js/tips/place.js');
const { read, KEY, LARGEST, SMALLEST, USUAL } = await import('../../public/js/tips/pointer.js');
const { card, words } = await import('../../public/js/tips/card.js');
const { describing, saidBy } = await import('../../public/js/tips/anchored.js');
const { offsets } = await import('../../public/js/tips/following.js');
const { tipped } = await import('../../public/js/tips.js');

const WINDOW = { across: 1440, down: 1000 }, TIP = { width: 240, height: 90 };
const thing = (left, top, width = 80, height = 24) => ({ left, top, right: left + width, bottom: top + height });
const room = ({ left, top }, { width, height } = TIP) => ({ left, top, right: left + width, bottom: top + height });
const inside = (box, { across, down } = WINDOW) => box.left >= 0 && box.top >= 0 && box.right <= across && box.bottom <= down;
// every place a pointer can be at while it is on the thing: its corners and its middle
const pointersOn = (it, height) => [[it.left, it.top], [it.right, it.top], [it.left, it.bottom], [it.right, it.bottom], [(it.left + it.right) / 2, (it.top + it.bottom) / 2]].map(([x, y]) => arrow(x, y, height));

test('a tooltip of a thing stands above it, at its left edge, a gap away', () => {
  assert.deepEqual(beside(thing(300, 400), TIP, 32, WINDOW), { left: 300, top: 400 - GAP - 90, side: 'above' });
});

test('above is clear of a pointer of any height, so its height changes nothing there', () => {
  const at = [16, 32, 96, 128, 160].map(height => beside(thing(300, 400), TIP, height, WINDOW));
  assert.ok(at.every(one => one.top === at[0].top && one.left === at[0].left && one.side === 'above'));
});

test('with no room above it goes below, under the foot of a pointer that is anywhere on the thing', () => {
  const it = thing(300, 40);
  assert.deepEqual(beside(it, TIP, 16, WINDOW), { left: 300, top: 64 + 16 + GAP, side: 'below' });
  assert.deepEqual(beside(it, TIP, 160, WINDOW), { left: 300, top: 64 + 160 + GAP, side: 'below' });
  for (const height of [16, 96, 160]) {
    const tip = room(beside(it, TIP, height, WINDOW));
    assert.ok(pointersOn(it, height).every(pointer => !touching(tip, pointer)), `covered at ${height}`);
  }
});

test('the keyboard has no pointer to keep clear of: below is then a gap under the thing', () => {
  assert.deepEqual(beside(thing(300, 40), TIP, 0, WINDOW), { left: 300, top: 64 + GAP, side: 'below' });
});

test('with room neither above nor below it stands beside the thing, right of where the pointer reaches', () => {
  const low = { across: 1440, down: 220 }, it = thing(300, 90), spot = beside(it, TIP, 96, low);
  assert.deepEqual(spot, { left: 380 + 96 * WIDE + GAP, top: 90, side: 'right' });
  assert.ok(inside(room(spot), low));
  assert.ok(pointersOn(it, 96).every(pointer => !touching(room(spot), pointer)));
});

test('and left of the thing when the right has no room either: a pointer never reaches left of its hot spot', () => {
  const low = { across: 700, down: 220 }, it = thing(600, 90), spot = beside(it, TIP, 96, low);
  assert.deepEqual(spot, { left: 600 - GAP - 240, top: 90, side: 'left' });
  assert.ok(pointersOn(it, 96).every(pointer => !touching(room(spot), pointer)));
});

test('a window with no room anywhere still shows all of it, over the thing', () => {
  const tiny = { across: 300, down: 200 }, spot = beside(thing(100, 80, 120), TIP, 160, tiny);
  assert.equal(spot.side, 'over');
  assert.ok(inside(room(spot), tiny));
});

test('at the right edge it is moved in, and at the left edge it does not leave the window', () => {
  assert.equal(beside(thing(1400, 400, 30), TIP, 32, WINDOW).left, 1440 - 240 - GAP);
  assert.equal(beside(thing(-30, 400), TIP, 32, WINDOW).left, GAP);
  assert.equal(beside(thing(2, 400), TIP, 32, WINDOW).left, GAP);
});

test('a tooltip wider than the window begins at its left edge', () => {
  assert.equal(beside(thing(100, 400), { width: 400, height: 90 }, 32, { across: 390, down: 844 }).left, GAP);
});

test('wherever the thing is, the tooltip is all in the window and no pointer on the thing covers it, at 16 and at 160', () => {
  for (const height of [16, 32, 96, 128, 160]) {
    for (let left = 0; left <= 1360; left += 170) {
      for (let top = 0; top <= 976; top += 61) {
        const it = thing(left, top), spot = beside(it, TIP, height, WINDOW), tip = room(spot);
        assert.ok(inside(tip), `outside at ${left}, ${top} for ${height}`);
        assert.notEqual(spot.side, 'over', `no place at ${left}, ${top} for ${height}`);
        assert.ok(pointersOn(it, height).every(pointer => !touching(tip, pointer)), `covered at ${left}, ${top} for ${height}`);
      }
    }
  }
});

test('the same at twice the size, where the window is half as large', () => {
  const half = { across: 720, down: 500 };
  for (const height of [32, 128]) {
    for (let left = 0; left <= 640; left += 80) {
      for (let top = 0; top <= 476; top += 34) {
        const it = thing(left, top), tip = room(beside(it, TIP, height, half));
        assert.ok(inside(tip, half) && pointersOn(it, height).every(pointer => !touching(tip, pointer)), `at ${left}, ${top} for ${height}`);
      }
    }
  }
});

test('a tooltip that follows the pointer goes above the hot spot or under the foot, as chosen', () => {
  const at = { x: 500, y: 400, ...TIP };
  assert.deepEqual(clear('above', 96, at, WINDOW), { left: 500, top: 400 - GAP - 90, side: 'above' });
  assert.deepEqual(clear('below', 96, at, WINDOW), { left: 500, top: 400 + 96 + GAP, side: 'below' });
  assert.equal(clear('below', 16, at, WINDOW).top, 400 + 16 + GAP);
  assert.equal(clear('below', 160, at, WINDOW).top, 400 + 160 + GAP);
});

test('it changes side only when the chosen one has no room', () => {
  assert.equal(clear('above', 96, { x: 500, y: 60, ...TIP }, WINDOW).side, 'below');
  assert.equal(clear('below', 96, { x: 500, y: 850, ...TIP }, WINDOW).side, 'above');
  assert.equal(clear('below', 96, { x: 500, y: 60, ...TIP }, WINDOW).side, 'below');
  assert.equal(clear('above', 96, { x: 500, y: 850, ...TIP }, WINDOW).side, 'above');
});

test('what is no place is taken for above, which is what a new browser has', () => {
  assert.equal(clear('shipped', 96, { x: 500, y: 400, ...TIP }, WINDOW).side, 'above');
});

test('with room neither above nor below it goes beside the pointer: right of the arrow, or left of the hot spot', () => {
  const low = { across: 1440, down: 220 };
  assert.deepEqual(clear('above', 96, { x: 500, y: 80, ...TIP }, low), { left: 500 + 96 * WIDE + GAP, top: 80, side: 'right' });
  assert.deepEqual(clear('above', 96, { x: 1300, y: 80, ...TIP }, low), { left: 1300 - GAP - 240, top: 80, side: 'left' });
  assert.equal(clear('above', 160, { x: 150, y: 80, ...TIP }, { across: 300, down: 200 }).side, 'over');
});

test('wherever the pointer is, the tooltip that follows is all in the window and clear of it', () => {
  for (const place of ['above', 'below']) {
    for (const height of [16, 32, 96, 128, 160]) {
      for (let x = 0; x <= 1440; x += 90) {
        for (let y = 0; y <= 1000; y += 50) {
          const spot = clear(place, height, { x, y, ...TIP }, WINDOW), tip = room(spot);
          assert.ok(inside(tip), `outside at ${x}, ${y} for ${height} ${place}`);
          assert.ok(!touching(tip, arrow(x, y, height)), `covered at ${x}, ${y} for ${height} ${place}: ${spot.side}`);
        }
      }
    }
  }
});

test('the library is told across in px, and down in px or, for above, by the tooltip\'s own height', () => {
  assert.deepEqual(offsets({ left: 500, top: 300, side: 'above' }, { x: 500, y: 400 }), ['0px', `calc(-100% - ${GAP}px)`]);
  assert.deepEqual(offsets({ left: 1190, top: 506, side: 'below' }, { x: 1300, y: 400 }), ['-110px', '106px']);
  assert.deepEqual(offsets({ left: 574, top: 80, side: 'right' }, { x: 500, y: 80 }), ['74px', '0px']);
});

test('an arrow reaches down and to the right of its hot spot, two thirds as wide as tall', () => {
  assert.deepEqual(arrow(10, 20, 96), { left: 10, top: 20, right: 74, bottom: 116 });
});

test('what the browser keeps of the pointer is read with care: the usual for what is missing or no sense', () => {
  assert.equal(KEY, 'htmseek-pointer');
  assert.deepEqual(read(null), USUAL);
  assert.deepEqual(read(''), USUAL);
  assert.deepEqual(read('not json'), USUAL);
  assert.deepEqual(read('null'), USUAL);
  assert.deepEqual(read('{"size":96,"place":"below"}'), { size: 96, place: 'below' });
  assert.deepEqual(read('{"size":"128"}'), { size: 128, place: 'above' });
  assert.deepEqual(read('{"size":4,"place":"shipped"}'), { size: SMALLEST, place: 'above' });
  assert.deepEqual(read('{"size":9000}'), { size: LARGEST, place: 'above' });
  assert.deepEqual(read('{"size":"tall","place":7}'), USUAL);
  assert.deepEqual(read('{"size":null}'), USUAL);
});

test('the usual already clears an ordinary pointer', () => {
  assert.ok(USUAL.size >= 24 && USUAL.size <= 48);
  assert.deepEqual([SMALLEST, LARGEST], [16, 160]);
});

test('a text is one line, and a card has its kind, its name, its lines and what a click does', () => {
  assert.deepEqual(card('Take this away').map(one => [one.localName, one.className, one.text]), [['span', 'tt-text', 'Take this away']]);
  assert.deepEqual(card('').length + card(null).length + card({}).length, 0);
  const made = card({ kind: 'Room', title: 'Hall', lines: ['On 9 notes', ['Notes', '1,234']], act: 'Click to narrow by it' });
  assert.deepEqual(made.map(one => [one.localName, one.className, one.text]),
    [['span', 'tt-kind', 'Room'], ['strong', 'tt-title', 'Hall'], ['div', 'tt-line', 'On 9 notes'], ['div', 'tt-pair', 'Notes 1,234'], ['div', 'tt-act', 'Click to narrow by it']]);
  assert.deepEqual(card({ title: 'Only a name' }).map(one => one.className), ['tt-text']);
  assert.deepEqual(card(() => ['a', null, ['b']]), ['a', 'b']);
});

test('markup in what a tooltip says is text, never elements', () => {
  const [made] = card('<img src=x onerror=alert(1)>');
  assert.equal(made.textContent, '<img src=x onerror=alert(1)>');
  assert.equal(made.children.length, 0);
});

test('the same in one text', () => {
  assert.equal(words('Take this away'), 'Take this away');
  assert.equal(words({ kind: 'Room', title: 'Hall', lines: [['Notes', 9]], act: 'Click' }), 'Room. Hall. Notes 9. Click');
});

test('aria-describedby gets the tooltip and loses it again, and keeps what it had', () => {
  assert.equal(describing(null, 'tip', true), 'tip');
  assert.equal(describing('help-size', 'tip', true), 'help-size tip');
  assert.equal(describing('help-size tip', 'tip', true), 'help-size tip');
  assert.equal(describing('help-size tip', 'tip', false), 'help-size');
  assert.equal(describing('tip', 'tip', false), null);
});

test('an element is given its tooltip as data-tip, and becomes a stop of the Tab key when it is none', () => {
  const span = tipped(new Element('span'), 'How close they are');
  assert.deepEqual(span.attributes, { 'data-tip': 'How close they are', tabindex: '0' });
  const button = tipped(Object.assign(new Element('button'), { tabIndex: 0 }), 'Close (Esc)');
  assert.deepEqual(button.attributes, { 'data-tip': 'Close (Esc)' });
  assert.deepEqual(tipped(new Element('i'), 'Room: 4', { reach: false }).attributes, { 'data-tip': 'Room: 4' });
  assert.deepEqual(tipped(new Element('span'), '').attributes, {});
  assert.deepEqual(tipped(new Element('span'), null).attributes, {});
});

test('what is more than a text is kept for the element, and data-tip says that it has a tooltip', () => {
  const what = { kind: 'Room', title: 'Hall', act: 'Click to narrow by it' }, button = tipped(Object.assign(new Element('button'), { tabIndex: 0 }), what);
  assert.equal(button.attributes['data-tip'], 'Hall');
  assert.equal(saidBy(button), what);
  const nodes = () => ['a card'], cited = tipped(Object.assign(new Element('button'), { tabIndex: 0 }), nodes, { wide: true });
  assert.equal(cited.attributes['data-tip'], '');
  assert.equal(saidBy(cited), nodes);
});

test('an element of a view says it all in its attributes', () => {
  assert.equal(saidBy({ dataset: { tip: 'The exact time' } }), 'The exact time');
  assert.deepEqual(saidBy({ dataset: { tip: 'Hall', tipKind: 'Room', tipAct: 'Click' } }), { kind: 'Room', title: 'Hall', act: 'Click' });
});

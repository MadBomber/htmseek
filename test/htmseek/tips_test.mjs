// Tooltips that a large pointer does not cover: where they go, what the browser keeps of the pointer, what they say
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

class Element {
  constructor(tag) { this.localName = tag; this.className = ''; this.textContent = ''; this.children = []; this.attributes = {}; }
  append(...all) { this.children.push(...all); for (const one of all) if (typeof one === 'object') one.isConnected = true; }
  setAttribute(name, value) { this.attributes[name] = String(value); }
  getAttribute(name) { return this.attributes[name] ?? null; }
  get text() { return this.textContent + this.children.map(one => typeof one === 'string' ? one : one.text).join(''); }
}
globalThis.document = { createElement: tag => new Element(tag), body: new Element('body') };

const { arrow, beside, between, clear, hull, reach, rooms, seat, shows, touching, GAP, LEAST, WIDE } = await import('../../public/js/tips/place.js');
const { read, sized, KEY, LARGEST, SMALLEST, TALLEST, USUAL } = await import('../../public/js/tips/pointer.js');
const { card, words } = await import('../../public/js/tips/card.js');
const { describing, saidBy } = await import('../../public/js/tips/anchored.js');
const { offsets } = await import('../../public/js/tips/following.js');
const { kind, none, only } = await import('../../public/js/tips/one.js');
const { said } = await import('../../public/js/tips/said.js');
const { tipped } = await import('../../public/js/tips.js');

const WINDOW = { across: 1440, down: 1000 }, TIP = { width: 240, height: 90 };
const thing = (left, top, width = 80, height = 24) => ({ left, top, right: left + width, bottom: top + height });
// the box of a tooltip where it was put; one that was made to fit is as its lines are taken to break, never more than it may be
const fitted = ({ width, height }, most) => most ? { width: Math.min(width, most.width), height: Math.min(Math.ceil(width * height / Math.min(width, most.width)), most.height) } : { width, height };
const room = (spot, size = TIP) => { const { width, height } = fitted(size, spot.most); return { left: spot.left, top: spot.top, right: spot.left + width, bottom: spot.top + height }; };
const inside = (box, { across, down } = WINDOW) => box.left >= 0 && box.top >= 0 && box.right <= across && box.bottom <= down;
// every place a pointer can be at while it is on the thing: its corners and its middle
const spotsOn = it => [[it.left, it.top], [it.right, it.top], [it.left, it.bottom], [it.right, it.bottom], [(it.left + it.right) / 2, (it.top + it.bottom) / 2]].map(([x, y]) => ({ x, y }));
const pointersOn = (it, height) => spotsOn(it).map(({ x, y }) => arrow(x, y, height));

// The grid the rule is held over: windows down to 640 by 400 (1280 by 800 at 200%), pointers to 160, a line, a
// small card and the card of a citation
const WINDOWS = [[1440, 1000], [1280, 720], [1024, 768], [720, 450], [640, 400]].map(([across, down]) => ({ across, down }));
const POINTERS = [16, 32, 64, 96, 128, 160];
const TIPS = [TIP, { width: 300, height: 150 }, { width: 400, height: 260 }];
const THINGS = [[24, 24], [80, 24], [200, 30]];

test('an arrow reaches down and to the right of its hot spot, two thirds as wide as tall', () => {
  assert.deepEqual(arrow(10, 20, 96), { left: 10, top: 20, right: 74, bottom: 116 });
  assert.equal(arrow(0, 0, 160).right, 107, 'a part of a pixel is a pixel');
  assert.deepEqual(reach(thing(100, 50), 96), { left: 100, top: 50, right: 180 + 64, bottom: 74 + 96 });
  assert.ok(touching(arrow(0, 0, 30), arrow(10, 10, 30)));
  assert.ok(!touching(arrow(0, 0, 30), arrow(20, 0, 30)), 'boxes that only meet at an edge do not touch');
});

test('the window has four rooms around a box, a gap from it and from the edges', () => {
  assert.deepEqual(rooms({ left: 300, top: 200, right: 400, bottom: 260 }, WINDOW), {
    above: { left: GAP, top: GAP, right: 1430, bottom: 190 }, below: { left: GAP, top: 270, right: 1430, bottom: 990 },
    right: { left: 410, top: GAP, right: 1430, bottom: 990 }, left: { left: GAP, top: GAP, right: 290, bottom: 990 }
  });
});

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
});

test('the keyboard has no pointer to keep clear of: below is then a gap under the thing', () => {
  assert.deepEqual(beside(thing(300, 40), TIP, 0, WINDOW), { left: 300, top: 64 + GAP, side: 'below' });
});

test('with room neither above nor below it stands beside the thing, right of where the pointer reaches', () => {
  const low = { across: 1440, down: 220 }, it = thing(300, 90);
  assert.deepEqual(beside(it, TIP, 96, low), { left: 380 + 96 * WIDE + GAP, top: 90, side: 'right' });
});

test('and left of the thing when the right has no room either: a pointer never reaches left of its hot spot', () => {
  const low = { across: 700, down: 220 }, it = thing(600, 90);
  assert.deepEqual(beside(it, TIP, 96, low), { left: 600 - GAP - 240, top: 90, side: 'left' });
});

test('at the right edge it is moved in, and at the left edge it does not leave the window', () => {
  assert.equal(beside(thing(1400, 400, 30), TIP, 32, WINDOW).left, 1440 - 240 - GAP);
  assert.equal(beside(thing(-30, 400), TIP, 32, WINDOW).left, GAP);
  assert.equal(beside(thing(2, 400), TIP, 32, WINDOW).left, GAP);
});

test('what fits nowhere as it is, is made to fit: the card of a citation in a window of 720 by 450', () => {
  // the reviewer's case, a citation at 200, 120 and a pointer of 160: the card went over the citation, under the pointer
  const half = { across: 720, down: 450 }, size = { width: 400, height: 260 }, it = thing(200, 120, 60, 18);
  const spot = beside(it, size, 160, half, { x: 230, y: 130 }), box = room(spot, size);
  assert.equal(spot.side, 'right', 'right of every arrow on the citation it is 333 wide, and all of it shows once its lines have broken');
  assert.deepEqual(spot.most, { width: 333, height: 430 });
  assert.deepEqual(spot.room, { left: 260 + 107 + GAP, top: GAP, right: 710, bottom: 440 });
  assert.ok(!spot.apart, 'every arrow on the citation is clear, not only the one that is there');
  assert.ok(inside(box, half));
  assert.ok(pointersOn(it, 160).every(pointer => !touching(box, pointer)) && !touching(box, it));
  assert.equal(beside(it, size, 32, half).side, 'below', 'with a pointer of 32 it has room below as it is');
});

test('the same for 300 by 150 on a small thing with a pointer of 128', () => {
  const half = { across: 720, down: 450 }, it = thing(300, 140, 24, 24), size = { width: 300, height: 150 };
  const spot = beside(it, size, 128, half), box = room(spot, size);
  assert.deepEqual([spot.side, spot.most], ['right', { width: 290, height: 430 }]);
  assert.ok(inside(box, half) && pointersOn(it, 128).every(pointer => !touching(box, pointer)));
});

test('a room that cuts some of it off is taken only when none shows more', () => {
  // above the thing only 40 px are free, and all else is the thing and its arrows: 90 px are cut to 40, and scrolled
  const half = { across: 720, down: 450 }, spot = beside(thing(20, 60, 680, 330), TIP, 128, half, { x: 300, y: 200 });
  assert.deepEqual([spot.side, spot.most, spot.top], ['above', { width: 700, height: 40 }, GAP]);
});

test('a tooltip that was made to fit is seated again when it has been measured', () => {
  const place = { left: 10, top: 10, right: 320, bottom: 440 }, toward = { x: 330, y: 140 };
  assert.deepEqual(seat('left', place, { width: 300, height: 150 }, toward), { left: 20, top: 140 });
  assert.deepEqual(seat('right', place, { width: 300, height: 150 }, toward), { left: 10, top: 140 });
  assert.deepEqual(seat('above', place, { width: 200, height: 100 }, toward), { left: 120, top: 340 });
  assert.deepEqual(seat('below', place, { width: 200, height: 100 }, toward), { left: 120, top: 10 });
  assert.deepEqual(seat('left', place, { width: 300, height: 430 }, { x: 330, y: 400 }), { left: 20, top: 10 }, 'never out of its room');
  assert.deepEqual(seat('above', place, { width: 900, height: 900 }, toward), { left: 10, top: 10 }, 'what is larger than its room begins where the room begins');
});

test('a thing that leaves no room with its arrows: only the arrow that is there is kept clear', () => {
  const half = { across: 720, down: 450 }, wide = thing(20, 40, 680, 370), at = { x: 300, y: 200 };
  const spot = beside(wide, TIP, 128, half, at), box = room(spot);
  assert.deepEqual(spot, { left: 20, top: 100, side: 'above', apart: true });
  assert.ok(inside(box, half));
  assert.ok(!touching(box, arrow(at.x, at.y, 128)), 'not under the pointer');
});

test('only without a mouse may a tooltip stand over its thing: the keyboard brought it, and nothing covers it', () => {
  const half = { across: 720, down: 450 }, wide = thing(20, 20, 680, 410);
  const spot = beside(wide, TIP, 0, half);
  assert.equal(spot.side, 'over');
  assert.ok(inside(room(spot), half));
  assert.equal(beside(wide, TIP, 128, half, { x: 300, y: 200 }).side === 'over', false);
});

test('the rule: wherever the thing is, in windows down to 640 by 400 and with pointers to 160, the tooltip is inside the window and under no pointer that is on the thing', () => {
  let places = 0, made = 0;
  for (const frame of WINDOWS) for (const height of POINTERS) for (const size of TIPS) for (const [wide, tall] of THINGS) {
    for (let left = 0; left <= frame.across - wide; left += Math.ceil((frame.across - wide) / 12)) {
      for (let top = 0; top <= frame.down - tall; top += Math.ceil((frame.down - tall) / 12)) {
        const it = thing(left, top, wide, tall), said = `${size.width}×${size.height} on ${wide}×${tall} at ${left}, ${top} in ${frame.across}×${frame.down}, pointer ${height}`;
        for (const at of spotsOn(it)) {
          const spot = beside(it, size, height, frame, at), box = room(spot, size);
          places += 1;
          if (spot.most) made += 1;
          assert.notEqual(spot.side, 'over', `over its thing: ${said}`);
          assert.ok(inside(box, frame), `outside: ${said}`);
          assert.ok(!touching(box, arrow(at.x, at.y, height)), `under the pointer: ${said}`);
          if (!spot.apart) assert.ok(pointersOn(it, height).every(pointer => !touching(box, pointer)) && !touching(box, it), `covered: ${said}`);
          if (spot.most) assert.ok(spot.most.width >= LEAST.width && spot.most.height >= LEAST.height, `a room too small to read in: ${said}`);
        }
      }
    }
  }
  assert.ok(places > 200000 && made > 0, `${places} places, ${made} made to fit`);
});

test('and for the keyboard, which has no pointer: inside the window and beside its thing', () => {
  for (const frame of WINDOWS) for (const size of TIPS) for (const [wide, tall] of THINGS) {
    for (let left = 0; left <= frame.across - wide; left += 40) for (let top = 0; top <= frame.down - tall; top += 25) {
      const it = thing(left, top, wide, tall), spot = beside(it, size, 0, frame), box = room(spot, size);
      assert.ok(inside(box, frame) && !touching(box, it), `${size.width}×${size.height} at ${left}, ${top} in ${frame.across}×${frame.down}: ${spot.side}`);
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
});

test('the one that follows is made to fit too: 300 by 150 with a pointer of 160 near 294, 126 in 720 by 450', () => {
  // the reviewer's case: it went over the pointer
  const half = { across: 720, down: 450 }, size = { width: 300, height: 150 }, spot = clear('above', 160, { x: 294, y: 126, ...size }, half);
  assert.notEqual(spot.side, 'over');
  assert.ok(inside(room(spot, size), half));
  assert.ok(!touching(room(spot, size), arrow(294, 126, 160)));
});

test('the rule for the one that follows: wherever the pointer is, it is inside the window and not under the pointer', () => {
  let places = 0;
  for (const frame of WINDOWS) for (const place of ['above', 'below']) for (const height of POINTERS) for (const size of TIPS) {
    for (let x = 0; x <= frame.across; x += Math.ceil(frame.across / 24)) for (let y = 0; y <= frame.down; y += Math.ceil(frame.down / 20)) {
      const spot = clear(place, height, { x, y, ...size }, frame), box = room(spot, size), said = `${size.width}×${size.height} at ${x}, ${y} in ${frame.across}×${frame.down}, pointer ${height}, ${place}: ${spot.side}`;
      places += 1;
      assert.notEqual(spot.side, 'over', `over the pointer: ${said}`);
      assert.ok(inside(box, frame), `outside: ${said}`);
      assert.ok(!touching(box, arrow(x, y, height)), `under the pointer: ${said}`);
    }
  }
  assert.ok(places > 90000, `${places} places`);
});

test('a window that an arrow fills has the tooltip from its top, inside it', () => {
  const tiny = { across: 200, down: 120 }, spot = clear('above', 160, { x: 20, y: 20, ...TIP }, tiny);
  assert.equal(spot.side, 'over');
  assert.ok(inside(room(spot), tiny));
});

test('the library is told across in px, and down in px or, for above, by the tooltip\'s own height', () => {
  assert.deepEqual(offsets({ left: 500, top: 300, side: 'above' }, { x: 500, y: 400 }), ['0px', `calc(-100% - ${GAP}px)`]);
  assert.deepEqual(offsets({ left: 1190, top: 506, side: 'below' }, { x: 1300, y: 400 }), ['-110px', '106px']);
  assert.deepEqual(offsets({ left: 574, top: 80, side: 'right' }, { x: 500, y: 80 }), ['74px', '0px']);
  assert.deepEqual(offsets({ left: 10, top: 20, side: 'above', most: { width: 700, height: 96 } }, { x: 294, y: 126 }), ['-284px', '-106px'], 'one that was made to fit has been measured');
});

test('the way from a thing to its tooltip is the corridor with both at its ends', () => {
  const it = thing(300, 40), tip = { left: 300, top: 234, right: 540, bottom: 324 }; // below, under the foot of a pointer of 160
  assert.ok(between({ x: 340, y: 150 }, it, tip), 'straight down from the thing');
  assert.ok(between({ x: 420, y: 200 }, it, tip), 'towards the far corner of the tooltip');
  assert.ok(between({ x: 320, y: 50 }, it, tip) && between({ x: 500, y: 300 }, it, tip), 'the two themselves');
  assert.ok(!between({ x: 290, y: 150 }, it, tip), 'left of both');
  assert.ok(!between({ x: 520, y: 80 }, it, tip), 'right of the thing, above the slope to the tooltip');
  assert.ok(!between({ x: 340, y: 20 }, it, tip) && !between({ x: 340, y: 340 }, it, tip), 'beyond either end');
  assert.equal(hull([[0, 0], [10, 0], [10, 10], [0, 10], [5, 5]]).length, 4, 'a point inside is no corner');
});

test('a thing that is scrolled out of what it scrolls in is not seen, though it is in the window', () => {
  const stage = { left: 0, top: 200, right: 1440, bottom: 900 };
  assert.ok(shows(thing(300, 400), [stage], WINDOW));
  assert.ok(shows(thing(300, 190), [stage], WINDOW), 'a part of it is enough');
  assert.ok(!shows(thing(300, 150), [stage], WINDOW), 'above the top of the stage');
  assert.ok(!shows(thing(300, 900), [stage], WINDOW));
  assert.ok(!shows(thing(300, 400), [stage, { left: 600, top: 0, right: 1440, bottom: 1000 }], WINDOW), 'cut off by one of two');
  assert.ok(!shows(thing(300, -40), [], WINDOW) && !shows(thing(1500, 40), [], WINDOW), 'outside the window');
  assert.ok(!shows(thing(300, 400), [{ left: 0, top: 0, right: 0, bottom: 0 }], WINDOW), 'in something without any size');
});

test('the height is kept in pixels of the screen, which the zoom of the page does not change', () => {
  assert.equal(KEY, 'htmseek-pointer');
  assert.deepEqual(read('{"device":160,"place":"below"}'), { device: 160, place: 'below' });
  // set to 80 at 200%: the same pointer is 160 at 100% and 40 at 400%
  assert.equal(sized(160, 2), 80);
  assert.equal(sized(160, 1), 160);
  assert.equal(sized(160, 4), 40);
  assert.equal(sized(160, 1.5), 107);
});

test('what results is held in: never under the smallest, never over twice what the slider offers', () => {
  assert.deepEqual([SMALLEST, LARGEST, TALLEST], [16, 160, 320]);
  assert.equal(sized(160, 0.5), 320);
  assert.equal(sized(160, 0.25), TALLEST);
  assert.equal(sized(20, 4), SMALLEST);
  assert.equal(sized(null, 2), USUAL.size, 'until a height is set it is the usual, at any zoom');
});

test('what the browser keeps is read with care: the usual for what is missing or no sense', () => {
  const usual = { device: null, place: 'above' };
  for (const text of [null, '', 'not json', 'null', '{"size":"tall","place":7}', '{"size":null}', '{"device":-4}', '{"device":"NaN"}']) assert.deepEqual(read(text, 2), usual, String(text));
  assert.deepEqual(read('{"device":96.126,"place":"shipped"}'), { device: 96.13, place: 'above' });
});

test('a height that was kept in CSS pixels is taken to have been set at the zoom of now', () => {
  assert.deepEqual(read('{"size":96,"place":"below"}', 1), { device: 96, place: 'below' });
  assert.deepEqual(read('{"size":80}', 2), { device: 160, place: 'above' });
  assert.deepEqual(read('{"size":"128"}', 1.5), { device: 192, place: 'above' });
  assert.deepEqual(read('{"size":4}', 1), { device: SMALLEST, place: 'above' });
  assert.deepEqual(read('{"size":9000}', 2), { device: LARGEST * 2, place: 'above' });
  assert.deepEqual(read('{"size":96,"device":200}', 2), { device: 200, place: 'above' }, 'what is in device pixels already is kept');
});

test('the usual already clears an ordinary pointer', () => {
  assert.ok(USUAL.size >= 24 && USUAL.size <= 48);
});

test('one tooltip at a time: showing one kind takes the other away, and Escape takes both', () => {
  const gone = [];
  kind('one', () => gone.push('one'));
  kind('other', () => gone.push('other'));
  only('one');
  assert.deepEqual(gone, ['other']);
  none();
  assert.deepEqual(gone, ['other', 'one', 'other']);
});

test('what a tooltip adds to the name of its thing, as one text', () => {
  assert.equal(words('Take this away'), 'Take this away');
  assert.equal(words({ kind: 'Room', title: 'Hall', lines: ['On 9 notes', ['Notes', 9]], act: 'Click to narrow by it' }), 'Room. On 9 notes. Notes 9. Click to narrow by it');
  assert.equal(words(() => ['a card']), '');
  assert.equal(words(null), '');
});

test('what a control will do stands in the page, hidden, once for each text', () => {
  const id = said('Remove this page, and the memory made of it');
  assert.match(id, /^said-\d+$/);
  assert.equal(said('Remove this page, and the memory made of it'), id);
  assert.notEqual(said('Take this away'), id);
  assert.equal(said(''), null);
  const [holder] = document.body.children;
  assert.deepEqual([holder.id, holder.hidden, document.body.children.length], ['tips-said', true, 1]);
  assert.deepEqual(holder.children.map(one => [one.id, one.textContent]).find(([one]) => one === id), [id, 'Remove this page, and the memory made of it']);
});

test('a control whose tooltip says what it will do is described by those words all the time', () => {
  const button = tipped(Object.assign(new Element('button'), { tabIndex: 0 }), 'Take this away', { standing: true });
  assert.deepEqual(button.attributes, { 'data-tip': 'Take this away', 'aria-describedby': said('Take this away') });
  const kept = new Element('button');
  kept.setAttribute('aria-describedby', 'help');
  tipped(Object.assign(kept, { tabIndex: 0 }), { kind: 'Room', title: 'Hall', act: 'Click to narrow by it' }, { standing: true });
  assert.equal(kept.attributes['aria-describedby'], `help ${said('Room. Click to narrow by it')}`);
});

test('the page that is exported knows no setting: its tip is above the hot spot or left of it, made to fit, and in the far corner only from the upper left one', () => {
  const page = readFileSync(new URL('../../lib/htmseek/graph/template.html', import.meta.url), 'utf8');
  const source = page.slice(page.indexOf('function clearOf('), page.indexOf('const topicAt'));
  const clearOf = new Function(`${source}; return clearOf;`)();
  assert.deepEqual(clearOf(500, 400, 240, 90, 1440, 1000), { left: 500, top: 300 });
  assert.deepEqual(clearOf(500, 60, 240, 90, 1440, 1000), { left: 250, top: 60 });
  assert.deepEqual(clearOf(30, 30, 240, 90, 1440, 1000), { left: 1190, top: 900 });
  let made = 0;
  for (const [across, down] of [[1440, 1000], [720, 450], [640, 400]]) for (const [width, height] of [[240, 90], [340, 60], [340, 200]]) {
    for (let px = 0; px <= across; px += 20) for (let py = 0; py <= down; py += 20) {
      const spot = clearOf(px, py, width, height, across, down), wide = Math.min(width, spot.most?.[0] ?? width), tall = Math.min(height, spot.most?.[1] ?? height);
      const said = `${width}×${height} at ${px}, ${py} in ${across}×${down}`;
      if (spot.most) made += 1;
      assert.ok(spot.left >= 0 && spot.top >= 0 && spot.left + wide <= across && spot.top + tall <= down, `outside: ${said}`);
      const clear = spot.top + tall <= py || spot.left + wide <= px; // above the hot spot or left of it: no arrow reaches there
      assert.ok(clear || (px < 140 && py < 60), `where an arrow may reach: ${said}`);
      if (!clear) assert.ok(spot.left > px + 100 || spot.top > py + 100, `near the pointer: ${said}`);
    }
  }
  assert.ok(made > 0);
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

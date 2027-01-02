// What is written over the picture, as elements of the page above its canvas: the names of the points, as many
// as fit, a ring around the one under the pointer, and of each link from one document to another its kind.
// They are text of the page: sharp at any distance, in its type and its theme, and never behind a point.
// Nobody can point at them, so that the picture under them is turned and clicked; the lists below say the same.
import { h, shorten } from '../elements.js';
import { onScreen } from './camera.js';

const LINE = 17, MARGIN = 6; // px: height of a name, and what is left free around it
const SHORT = 32, LONG = 60; // letters of a name, and of the one under the pointer
const GAP = 7;               // px between a point and its name
export const MARK = 1.5;     // height of the question mark, of the radius of its ball

/** Whether [left, middle, right] is free of the boxes. */
export const fits = ([left, y, right], boxes) =>
  !boxes.some(b => left < b[2] + MARGIN && right > b[0] - MARGIN && Math.abs(y - b[1]) < LINE);

/** Points in the order in which they get a name: what is shared first, the most shared first; then the documents */
export const byRank = ({ N, documents, links }) =>
  Array.from({ length: N }, (_, i) => i).sort((a, b) => (a < documents) - (b < documents) || links[b] - links[a] || a - b);

/** Where the name of a point begins: to its right, or to its left where the picture ends. point: { x, y, reach }, reach
 *  being the px from its middle to its rim; wide: px of the name */
export function beside({ x, reach }, wide, width) {
  const gap = reach + GAP;
  return x + gap + wide > width - 4 && x - gap - wide > 4 ? x - gap - wide : x + gap;
}

/** Which names are written and where: [{ i, left, y }]. order: the points that may have one; points[i]: { x, y, reach } on the
 *  screen, or null; widths[i]: px of its name; always: the first of the order is written whatever is in its way.
 *  boxes: what is taken already, and it is added to */
export function written(order, points, widths, { width, height }, boxes = [], always = false) {
  const made = [];
  order.forEach((i, rank) => {
    const point = points[i];
    if (!point || point.x < 0 || point.y < 0 || point.x > width || point.y > height) return;
    const left = beside(point, widths[i], width), box = [left, point.y, left + widths[i]];
    if (!(always && rank === 0) && !fits(box, boxes)) return;
    boxes.push(box);
    made.push({ i, left, y: point.y });
  });
  return made;
}

/** Which kinds of link are written, each in the middle of its line: [{ k, x, y }]. always: whatever is in their way */
export function inMiddle(arrows, points, widths, { width, height }, boxes, always = false) {
  const made = [];
  arrows.forEach(({ from, to, kinds }, k) => {
    if (!kinds.length || !points[from] || !points[to]) return;
    const x = (points[from].x + points[to].x) / 2, y = (points[from].y + points[to].y) / 2;
    if (x < 0 || y < 0 || x > width || y > height) return;
    const box = [x - widths[k] / 2, y, x + widths[k] / 2];
    if (!always && !fits(box, boxes)) return;
    boxes.push(box);
    made.push({ k, x, y });
  });
  return made;
}

/** Whether the middle of a point is seen: none that is nearer covers it. points: [{ x, y, reach, scale }], what is nearer being larger in scale */
export const open = (points, i) => Boolean(points[i]) && !points.some(one => one && one.scale > points[i].scale && Math.hypot(one.x - points[i].x, one.y - points[i].y) < one.reach);

const move = (element, x, y) => { element.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`; };

export class Labels {
  constructor(model) {
    this.model = model;
    this.order = byRank(model);
    this.names = model.labels.map((label, i) => h(`span.name.off${i < model.documents ? '' : i === model.asked ? '.asked' : '.shared'}`, { 'data-point': i }, shorten(label, SHORT)));
    this.kinds = model.arrows.map(one => h('span.kind.off', shorten(one.kinds.join(', '), 24)));
    this.ring = h('span.ring.off');
    this.mark = h('span.mark.off', '?'); // on the ball that is the search itself
    this.element = h('div.names', { 'aria-hidden': 'true' }, this.mark, this.ring, this.names, this.kinds);
    this.long = -1; // the point whose name is written out
    this.widths = null;
  }

  /** How wide each name is. Once they are on the page, and again when the type has come */
  measure() {
    this.widths = { names: Float32Array.from(this.names, one => one.offsetWidth), kinds: Float32Array.from(this.kinds, one => one.offsetWidth) };
  }

  /** The one under the pointer has more of its name */
  lengthen(hovered) {
    if (hovered === this.long) return;
    for (const [i, most] of [[this.long, SHORT], [hovered, LONG]]) {
      if (i < 0) continue;
      this.names[i].textContent = shorten(this.model.labels[i], most);
      if (this.widths) this.widths.names[i] = this.names[i].offsetWidth;
    }
    this.long = hovered;
  }

  /** places(i): { x, y, z } of a point; seen: of view(); hovered: the point under the pointer, or -1 */
  draw({ places, seen, width, height, hovered }) {
    if (!this.widths) this.measure();
    this.lengthen(hovered);
    const { model } = this, size = { width, height }, boxes = [];
    const points = Array.from({ length: model.N }, (_, i) => {
      const at = onScreen(seen, places(i), width, height);
      return at && { x: at.x, y: at.y, reach: model.radius[i] * at.scale, scale: at.scale };
    });
    const names = written(hovered < 0 ? this.order : [hovered, ...model.near[hovered]], points, this.widths.names, size, boxes, hovered >= 0);
    const arrows = model.arrows.map(one => hovered < 0 || one.from === hovered || one.to === hovered ? one : { ...one, kinds: [] });
    const kinds = inMiddle(arrows, points, this.widths.kinds, size, boxes, hovered >= 0);
    this.show(this.names, names.map(one => [one.i, one.left, one.y]), (element, i) => {
      element.dataset.x = Math.round(points[i].x);
      element.dataset.y = Math.round(points[i].y);
      element.classList.toggle('over', i === hovered);
    });
    this.show(this.kinds, kinds.map(one => [one.k, one.x, one.y]));
    this.circle(hovered < 0 ? null : points[hovered]);
    this.question(open(points, model.asked) ? points[model.asked] : null);
  }

  // Those of the list are moved to their places, the others are taken away
  show(elements, placed, each = () => {}) {
    const on = new Set();
    for (const [i, x, y] of placed) {
      on.add(i);
      move(elements[i], x, y);
      elements[i].classList.remove('off');
      each(elements[i], i);
    }
    elements.forEach((element, i) => { if (!on.has(i)) element.classList.add('off'); });
  }

  question(point) {
    this.mark.classList.toggle('off', !point);
    if (!point) return;
    this.mark.style.fontSize = `${(point.reach * MARK).toFixed(1)}px`;
    move(this.mark, point.x, point.y);
  }

  circle(point) {
    this.ring.classList.toggle('off', !point);
    if (!point) return;
    const across = (point.reach + 4) * 2;
    Object.assign(this.ring.style, { width: `${across}px`, height: `${across}px` });
    move(this.ring, point.x, point.y);
  }
}

// What is written over the points, on a 2D canvas: the names, as many as fit, a ring around the one
// under the pointer, and of each link from one document to another the head of its arrow and its kind.
import { shorten } from '../ui.js';
import { token, faded } from '../tokens.js';

const FONT = '12px Archivo, system-ui, sans-serif';
const LINE = 17, MARGIN = 6;
const KIND = 'italic 11px Archivo, system-ui, sans-serif';
const HEAD = 9, HALF = 4.5; // px: length of the head of an arrow, and half its width

/** The head of an arrow that ends at the rim of a point: three corners [x, y], the tip first; null when both ends are one place.
 *  from, to: [x, y] on the screen; rim: px from the middle of the point it leads to */
export function head([fx, fy], [tx, ty], rim) {
  const long = Math.hypot(tx - fx, ty - fy);
  if (!long) return null;
  const ux = (tx - fx) / long, uy = (ty - fy) / long, tip = [tx - ux * rim, ty - uy * rim], back = [tip[0] - ux * HEAD, tip[1] - uy * HEAD];
  return [tip, [back[0] - uy * HALF, back[1] + ux * HALF], [back[0] + uy * HALF, back[1] - ux * HALF]];
}

/** Whether [left, middle, right] is free of the boxes. */
export const fits = ([left, y, right], boxes) =>
  !boxes.some(b => left < b[2] + MARGIN && right > b[0] - MARGIN && Math.abs(y - b[1]) < LINE);

/** Points in the order in which they get a name: what is shared first, the most shared first; then the documents */
export const byRank = ({ N, documents, links }) =>
  Array.from({ length: N }, (_, i) => i).sort((a, b) => (a < documents) - (b < documents) || links[b] - links[a] || a - b);

export class Labels {
  constructor(canvas, model) {
    this.canvas = canvas;
    this.ink = canvas.getContext('2d');
    this.model = model;
    this.order = byRank(model);
  }

  resize(width, height, dpr) {
    this.canvas.width = Math.max(1, Math.round(width * dpr));
    this.canvas.height = Math.max(1, Math.round(height * dpr));
    Object.assign(this, { width, height, dpr });
  }

  /** at: x, y of each point; view: { scale, x, y }; magnify: size of the points; hovered: the point under the pointer, or -1 */
  draw(scene) {
    const { ink, dpr, width, height } = this, { hovered } = scene;
    ink.setTransform(dpr, 0, 0, dpr, 0, 0);
    ink.clearRect(0, 0, width, height);
    Object.assign(ink, { textBaseline: 'middle', lineJoin: 'round', font: FONT, lineWidth: 3.5, strokeStyle: faded('field', 0.88) });
    const boxes = [], shown = hovered < 0 ? this.order : [hovered, ...this.model.near[hovered]];
    const arrows = this.model.arrows.filter(one => hovered < 0 || one.from === hovered || one.to === hovered);
    this.heads(scene, arrows);
    for (const i of shown) this.name(scene, i, boxes, i === hovered);
    Object.assign(ink, { font: KIND, textAlign: 'center' });
    for (const one of arrows) this.kind(scene, one, boxes, hovered >= 0);
    Object.assign(ink, { font: FONT, textAlign: 'start' });
    if (hovered >= 0) this.ring(scene, hovered);
  }

  /** Which way each link goes: a head at the document it leads to, in the ink of the theme */
  heads(scene, arrows) {
    const { ink, model } = this;
    ink.fillStyle = token('ink');
    ink.beginPath();
    for (const { from, to } of arrows) {
      const corners = head(this.place(scene, from), this.place(scene, to), model.radius[to] * scene.magnify + 2);
      if (!corners) continue;
      ink.moveTo(...corners[0]);
      ink.lineTo(...corners[1]);
      ink.lineTo(...corners[2]);
      ink.closePath();
    }
    ink.fill();
  }

  // What kind of link it is, in the middle of its line: where there is room, and always for the links of the point under the pointer
  kind(scene, { from, to, kinds }, boxes, always) {
    if (!kinds.length) return;
    const { ink, width, height } = this, [fx, fy] = this.place(scene, from), [tx, ty] = this.place(scene, to), px = (fx + tx) / 2, py = (fy + ty) / 2;
    if (px < 0 || py < 0 || px > width || py > height) return;
    const text = shorten(kinds.join(', '), 24), wide = ink.measureText(text).width, box = [px - wide / 2, py, px + wide / 2];
    if (!always && !fits(box, boxes)) return;
    boxes.push(box);
    ink.strokeText(text, px, py);
    ink.fillStyle = token('ink-2');
    ink.fillText(text, px, py);
  }

  place({ at, view }, i) { return [at[i * 2] * view.scale + view.x, at[i * 2 + 1] * view.scale + view.y]; }

  ring(scene, i) {
    const { ink } = this, [px, py] = this.place(scene, i);
    ink.strokeStyle = token('ink');
    ink.lineWidth = 2;
    ink.beginPath();
    ink.arc(px, py, this.model.radius[i] * scene.magnify + 4, 0, 7);
    ink.stroke();
  }

  // To the right of its point, or to the left where the picture ends, or shorter. Nothing is written over another
  name(scene, i, boxes, always) {
    const { ink, width, height, model } = this, [px, py] = this.place(scene, i);
    if (px < 0 || py < 0 || px > width || py > height) return;
    const gap = model.radius[i] * scene.magnify + 7;
    let text, wide, left;
    for (const most of [always ? 60 : 32, 18]) {
      text = shorten(model.labels[i], most);
      wide = ink.measureText(text).width;
      left = px + gap + wide > width - 4 && px - gap - wide > 4 ? px - gap - wide : px + gap;
      if (left + wide <= width - 4) break;
    }
    if (!always && !fits([left, py, left + wide], boxes)) return;
    boxes.push([left, py, left + wide]);
    ink.strokeText(text, left, py);
    ink.fillStyle = token(always || i >= model.documents ? 'ink' : 'ink-2');
    ink.fillText(text, left, py);
  }
}

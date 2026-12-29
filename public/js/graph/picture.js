// The picture of one drawing: the points and lines in WebGL, the names over them, and
// the layout in a worker of its own. One drawing, one picture, one worker: when there
// is another drawing this one is destroyed, so no layout can overtake a newer one.
import { h, shorten } from '../ui.js';
import { THEME_CHANGE } from '../tokens.js';
import { Renderer } from './renderer.js';
import { Labels } from './labels.js';
import { brightness, forLayout, pointAt } from './model.js';
import { fitted, zoomed } from './geometry.js';

const MARGIN = 24, SIDE = 90; // px around the fitted points; at the sides there is room for names
const WARM = 60;              // steps before a layout is first shown

export class Picture {
  /** act: { open(documentId), narrow(filter) }.  make: { worker, renderer, labels }, a test seam
   *  @throws when the browser has no WebGL 2 */
  constructor(model, act, make = {}) {
    this.model = model;
    this.act = act;
    this.make = {
      worker: () => new Worker('/js/graph/worker.js', { type: 'module' }),
      renderer: canvas => new Renderer(canvas, model),
      labels: canvas => new Labels(canvas, model),
      ...make
    };
    this.view = { scale: 1, x: 0, y: 0 };
    this.places = null;
    this.settled = false; // the layout has come to rest
    this.moved = false;   // the view is the reader's, and is not fitted any more
    this.hovered = -1;
    this.levels = brightness(model);
    this.size = [0, 0];
    this.points = h('canvas.points', { 'aria-hidden': 'true' });
    this.names = h('canvas.names', { role: 'img', 'aria-label': 'A graph of these documents, what they share and which of them leads to which. The lists below say the same.' });
    this.tip = h('div.tip', { hidden: true });
    this.element = h('div.picture', { 'data-links': model.arrows.length }, this.points, this.names, this.tip); // how many arrows it has
    this.renderer = this.make.renderer(this.points);
    this.labels = this.make.labels(this.names);
    this.listening = new AbortController();
  }

  /** Once the element is on the page */
  start() {
    const { signal } = this.listening;
    this.observer = new ResizeObserver(() => this.resize());
    this.observer.observe(this.element);
    this.resize();
    addEventListener(THEME_CHANGE, () => { this.renderer.recolour(); this.paint(); }, { signal });
    document.fonts?.ready.then(() => { if (!signal.aborted) this.paint(); });
    this.gestures(signal);
    this.run();
  }

  /** Lays out, or goes on with it from where it was stopped */
  run() {
    if (this.worker || this.settled || this.listening.signal.aborted) return;
    const worker = this.worker = this.make.worker();
    worker.onmessage = ({ data }) => this.placed(worker, data);
    const [width, height] = this.size;
    worker.postMessage({ type: 'start', ...forLayout(this.model, width && height ? width / height : 1), ...(this.places ? { at: this.places, heat: 0.3 } : { warm: WARM }) });
  }

  /** Stops the worker. What is drawn stays */
  halt() {
    this.worker?.terminate();
    this.worker = null;
  }

  destroy() {
    this.halt();
    this.listening.abort();
    this.observer?.disconnect();
    cancelAnimationFrame(this.frame);
    this.renderer.stop();
  }

  // A worker that was stopped is not heard any more
  placed(worker, { places, cold }) {
    if (worker !== this.worker) return;
    this.places = places.slice();
    worker.postMessage({ type: 'free', places }, [places.buffer]);
    if (cold) { this.settled = true; this.halt(); }
    if (!this.moved) this.fit();
    this.paint();
  }

  resize() {
    const { width, height } = this.element.getBoundingClientRect(), dpr = Math.min(devicePixelRatio || 1, 2);
    this.size = [width, height];
    this.renderer.resize(width, height, dpr);
    this.labels.resize(width, height, dpr);
    if (!this.moved) this.fit();
    this.paint();
  }

  /** All of it, as large as it goes */
  fit() {
    const [width, height] = this.size;
    if (!this.places || !width) return;
    const side = Math.min(SIDE, width / 6);
    this.view = fitted(Array.from({ length: this.model.N }, (_, i) => i), this.places,
      { left: side, top: MARGIN, right: width - side, bottom: height - MARGIN }, { most: 1.6, left_out: 0 });
  }

  refit() { this.moved = false; this.fit(); this.paint(); }

  zoom(factor, px = this.size[0] / 2, py = this.size[1] / 2) {
    this.moved = true;
    this.view = zoomed(this.view, px, py, factor);
    this.paint();
  }

  pan(dx, dy) {
    this.moved = true;
    this.view = { ...this.view, x: this.view.x + dx, y: this.view.y + dy };
    this.paint();
  }

  magnify() { return Math.min(Math.max(Math.sqrt(this.view.scale), 0.7), 1.5); }

  paint() {
    if (this.listening.signal.aborted) return;
    this.frame ||= requestAnimationFrame(() => { this.frame = 0; this.draw(); });
  }

  draw() {
    if (!this.places) return;
    const scene = { at: this.places, view: this.view, magnify: this.magnify(), levels: this.levels, hovered: this.hovered, thickness: 1.4 };
    this.renderer.draw(scene);
    this.labels.draw(scene);
    this.element.classList.add('ready');
  }

  hover(i, px = 0, py = 0) {
    this.names.classList.toggle('over', i >= 0);
    this.tip.hidden = i < 0;
    if (i >= 0) {
      this.tip.textContent = `${shorten(this.model.labels[i], 160)}. ${this.says(i)}`;
      Object.assign(this.tip.style, { left: `${Math.min(px + 14, Math.max(this.size[0] - 260, 0))}px`, top: `${py + 14}px` });
    }
    if (i === this.hovered) return;
    this.hovered = i;
    this.levels = brightness(this.model, i);
    this.paint();
  }

  /** What a click on a point does, in words */
  says(i) { return this.model.filters[i] ? 'Click to narrow by it' : 'Click to read it'; }

  choose(i) {
    if (i < 0) return;
    if (this.model.filters[i]) this.act.narrow(this.model.filters[i]);
    else this.act.open(this.model.ids[i]);
  }

  under(px, py) { return this.places ? pointAt(this.model, this.places, this.view, this.magnify(), px, py) : -1; }

  // Dragging moves the picture; a click that did not move chooses. The wheel zooms with
  // Ctrl or ⌘ held, as a pinch on a trackpad does, and scrolls the page otherwise
  gestures(signal) {
    const { names } = this, on = (type, handler, options) => names.addEventListener(type, handler, { signal, ...options });
    const at = event => { const box = names.getBoundingClientRect(); return [event.clientX - box.left, event.clientY - box.top]; };
    let held = null;
    on('pointerdown', event => {
      if (event.button !== 0) return;
      held = { from: at(event), last: at(event), dragged: false };
      names.setPointerCapture(event.pointerId);
    });
    on('pointermove', event => {
      const [px, py] = at(event);
      if (!held) { this.hover(this.under(px, py), px, py); return; }
      held.dragged ||= Math.hypot(px - held.from[0], py - held.from[1]) > 4;
      if (held.dragged) { this.hover(-1); this.pan(px - held.last[0], py - held.last[1]); }
      held.last = [px, py];
    });
    on('pointerup', event => {
      if (held && !held.dragged) this.choose(this.under(...at(event)));
      held = null;
    });
    on('pointercancel', () => { held = null; });
    on('pointerleave', () => this.hover(-1));
    on('wheel', event => {
      if (!event.ctrlKey && !event.metaKey) return;
      event.preventDefault();
      this.zoom(Math.exp(-event.deltaY * 0.01), ...at(event));
    }, { passive: false });
  }
}

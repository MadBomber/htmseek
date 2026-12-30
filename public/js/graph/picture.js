// The picture of one drawing, in three dimensions: 3d-force-graph lays the points out, draws them and their lines with
// WebGL and says which one the pointer is on; the names are written over it (labels.js). The library is fetched
// when the first picture is drawn, from this server.
//
// It rests: the layout ends after TICKS steps, and from then nothing is drawn unless somebody is at it. When the
// drawing goes, so does what WebGL held.
import { h, shorten } from '../ui.js';
import { THEME_CHANGE } from '../tokens.js';
import { Labels } from './labels.js';
import { brightness, DIM } from './model.js';
import { arrowColour, lineColour, linksOf, nodesOf, palette } from './scene.js';
import { closer, fitted, lens, turned, view } from './camera.js';

const WARM = 60;    // steps of the layout before it is first shown
const TICKS = 300;  // steps after which it has come to rest
const IDLE = 1200;  // ms without anybody at it until it stops drawing
const FLIGHT = 400; // ms the camera takes to a new place; none for who wants no motion
const MARGIN = 28, SIDE = 90; // px around the points when all of them are shown; at the sides there is room for names
const STEP = Math.PI / 8; // one turn by a button
const BUNDLED = 2500; // lines from which the library draws them together: fewer calls, and a first frame that takes longer
const REACH = 260; // how far a point pushes others away: one that nothing joins stays near

/** The library, once for the page. Its name is in the page's import map (config/importmap.rb) */
export const library = () => import('3d-force-graph');

/** What a point is made of, by LOOKS[kind].shape: a ball, a box, a diamond, a ring. three: what vendor/npm/entries/graph/3d-force-graph.js gives
 *  of the library's own three.js */
export function shapes(three) {
  return [new three.SphereGeometry(1, 20, 14), new three.BoxGeometry(1.5, 1.5, 1.5), new three.OctahedronGeometry(1.25), new three.TorusGeometry(0.85, 0.32, 10, 24)];
}

export class Picture {
  /** act: { open(documentId), narrow(filter) }.  make: { library, labels, still, later }, a test seam */
  constructor(model, act, make = {}) {
    this.model = model;
    this.act = act;
    this.make = {
      library,
      labels: () => new Labels(model),
      still: () => matchMedia('(prefers-reduced-motion: reduce)').matches, // who wants no motion gets none
      later: (act, ms) => setTimeout(act, ms),
      ...make
    };
    this.graph = null;
    this.settled = false; // the layout has come to rest
    this.halted = false;  // nobody looks: stopped from outside
    this.awake = false;   // frames are drawn
    this.moved = false;   // the view is the reader's, and is not fitted any more
    this.hovered = -1;
    this.levels = brightness(model);
    this.colours = palette(model);
    this.materials = new Map();
    this.pointer = [0, 0];
    this.size = { width: 0, height: 0 }; // of the picture on the page, px
    this.scene = h('div.scene', { role: 'img', 'aria-label': 'A graph of these documents, what they share and which of them leads to which, in three dimensions. The lists below say the same.' });
    this.labels = this.make.labels();
    this.tip = h('div.tip', { hidden: true });
    // for the tests, which cannot ask a canvas: how much it has, what it does, the point under the pointer, and its field
    this.element = h('div.picture', { 'data-links': model.arrows.length, 'data-points': model.N, 'data-lines': linksOf(model).length, 'data-state': 'loading', 'data-over': -1, 'data-field': this.colours.field },
      this.scene, this.labels.element, this.tip);
    this.listening = new AbortController();
  }

  /** Once the element is on the page. @throws when the library does not come, or the browser has no WebGL */
  async start() {
    const made = await this.make.library();
    if (!this.listening.signal.aborted) this.build(made);
  }

  /** The library's graph in the element of the picture. @throws in words, when the browser gives no WebGL */
  canvas(ForceGraph3D) {
    try {
      return new ForceGraph3D(this.scene, { controlType: 'orbit' });
    } catch (error) {
      throw new Error('The picture cannot be drawn here: it needs WebGL. The lists below say the same.', { cause: error });
    }
  }

  build({ default: ForceGraph3D, ...three }) {
    const { signal } = this.listening, still = this.make.still(), { width, height } = this.size = this.measured();
    this.three = three;
    this.geometries = shapes(three);
    this.nodes = nodesOf(this.model);
    const links = linksOf(this.model);
    const graph = this.graph = this.canvas(ForceGraph3D);
    graph.width(width).height(height).showNavInfo(false).backgroundColor(this.colours.field)
      .nodeRelSize(1).nodeVal('val').nodeThreeObject(node => this.shape(node))
      .linkOpacity(1).linkWidth('width').linkResolution(5).linkColor(link => lineColour(this.colours, link, this.levels))
      .linkDirectionalArrowLength('arrow').linkDirectionalArrowRelPos(1).linkDirectionalArrowColor(link => arrowColour(this.colours, link, this.levels))
      .enableNodeDrag(false).optimizeLinkRendering(links.length > BUNDLED)
      .onNodeHover(node => this.hover(node ? node.id : -1))
      .onNodeClick(node => this.choose(node.id))
      .warmupTicks(still ? TICKS : WARM).cooldownTicks(still ? 0 : TICKS - WARM).cooldownTime(Infinity)
      .onEngineTick(() => this.ticked())
      .onEngineStop(() => this.rested());
    graph.d3Force('link').distance(link => link.distance).strength(link => link.strength);
    graph.d3Force('charge').strength(node => node.charge).distanceMax(REACH);
    graph.graphData({ nodes: this.nodes, links });
    graph.controls().addEventListener('start', () => { this.moved = true; });
    graph.scene().onAfterRender = () => this.paint();
    this.observer = new ResizeObserver(() => this.resize());
    this.observer.observe(this.element);
    addEventListener(THEME_CHANGE, () => this.recolour(), { signal });
    document.fonts?.ready.then(() => { if (!signal.aborted) { this.labels.measure(); this.wake(); } });
    this.gestures(signal);
    this.element.dataset.state = 'drawing';
    if (this.halted) graph.pauseAnimation(); else this.wake();
  }

  /** The body of a point: of the shape of its kind, as large as its lines make it, in the colour of its token */
  shape(node) {
    const made = new this.three.Mesh(this.geometries[node.shape], this.material(node.token, this.levels[node.id] < 1));
    made.scale.setScalar(node.radius);
    return made;
  }

  /** One for each colour, and one for it stepped back */
  material(token, dim) {
    const key = `${token} ${dim}`;
    if (!this.materials.has(key)) {
      this.materials.set(key, Object.assign(new this.three.MeshLambertMaterial({ color: this.colours.points[token], transparent: dim, opacity: dim ? DIM : 1, depthWrite: !dim }), { token }));
    }
    return this.materials.get(key);
  }

  // While the layout moves, all of it stays in the picture
  ticked() { if (!this.moved) this.aim(0); }

  // The layout has come to rest: all of it is shown, unless the reader looks at something
  rested() {
    this.settled = true;
    this.element.dataset.state = 'settled';
    if (!this.moved) this.fit(0);
  }

  /** All of it, as large as it goes, from where the camera looks. ms: how long the camera takes */
  fit(ms = this.flight()) {
    this.aim(ms);
    this.wake(ms + IDLE);
  }
  
  aim(ms) {
    const { graph } = this, { width, height } = this.size, { x, y, z } = graph.controls().target;
    if (!width || !height) return;
    const to = fitted(this.nodes, { position: graph.cameraPosition(), target: { x, y, z } }, lens(1 / graph.camera().projectionMatrix.elements[5], width, height, MARGIN, Math.min(SIDE, width / 6)));
    if (to) graph.cameraPosition(to.position, to.target, ms);
  }

  flight() { return this.make.still() ? 0 : FLIGHT; }

  /** Goes on drawing, as long as somebody is at it */
  run() {
    this.halted = false;
    this.wake();
  }

  /** Stops drawing. What is drawn stays */
  halt() {
    this.halted = true;
    this.sleep();
  }

  /** Draws for a while: until the layout has come to rest and nobody was at it for ms */
  wake(ms = IDLE) {
    if (!this.graph || this.halted || this.listening.signal.aborted) return;
    this.graph.resumeAnimation();
    this.awake = true;
    this.element.dataset.awake = 'true';
    clearTimeout(this.dozing);
    this.dozing = this.make.later(() => { if (this.settled) this.sleep(); else this.wake(); }, ms);
  }

  sleep() {
    clearTimeout(this.dozing);
    this.graph?.pauseAnimation();
    this.awake = false;
    this.element.dataset.awake = 'false';
  }

  destroy() {
    this.listening.abort();
    this.observer?.disconnect();
    clearTimeout(this.dozing);
    if (!this.graph) return;
    const { graph } = this, renderer = graph.renderer(), scene = graph.scene();
    graph._destructor();
    renderer.forceContextLoss(); // the browser gives the context back now, not when it collects
    [...this.geometries, ...this.materials.values()].forEach(one => one.dispose());
    this.materials.clear();
    if (globalThis.scene === scene) delete globalThis.scene; // the library leaves it there
    this.scene.replaceChildren();
    this.graph = null;
    this.awake = false;
  }

  measured() { const { width, height } = this.element.getBoundingClientRect(); return { width, height }; }

  // A picture of another size shows all of it again, unless the reader looks at something
  resize() {
    const { width, height } = this.measured();
    if (!width || !height || (width === this.size.width && height === this.size.height)) return;
    this.size = { width, height };
    this.graph.width(width).height(height);
    if (this.settled && !this.moved) this.aim(0);
    this.wake();
  }

  /** All of it, as large as it goes */
  refit() {
    if (!this.graph) return;
    this.moved = false;
    this.fit();
  }

  /** Nearer (factor above 1) or farther, on the line to what the camera looks at */
  zoom(factor) { this.fly(closer, factor); }

  /** Around what the camera looks at: steps to the right, or to the left when negative */
  turn(steps) { this.fly(turned, steps * STEP); }

  fly(to, by) {
    if (!this.graph) return;
    const { x, y, z } = this.graph.controls().target, target = { x, y, z }, ms = this.flight();
    this.moved = true;
    this.graph.cameraPosition(to(this.graph.cameraPosition(), target, by), target, ms);
    this.wake(ms + IDLE);
  }

  // After each frame the names are where the points are
  paint() {
    const { graph, nodes } = this, camera = graph.camera(), { width, height } = this.size;
    this.labels.draw({ places: i => nodes[i], seen: view(camera.projectionMatrix.elements, camera.matrixWorldInverse.elements), width, height, hovered: this.hovered });
    this.element.classList.add('ready');
  }

  /** In the colours of the theme as it is now */
  recolour() {
    this.colours = palette(this.model);
    this.element.dataset.field = this.colours.field;
    if (!this.graph) return;
    for (const material of this.materials.values()) material.color.set(this.colours.points[material.token]);
    this.graph.backgroundColor(this.colours.field);
    this.lines();
    this.wake();
  }

  // The lines and the heads of the arrows are made anew of their colours
  lines() { this.graph.linkColor(this.graph.linkColor()); }

  /** i and what it is joined to stand out, the rest steps back; -1: all are as bright as each other */
  hover(i) {
    this.tip.hidden = i < 0;
    if (i >= 0) this.tip.textContent = `${shorten(this.model.labels[i], 160)}. ${this.says(i)}`;
    this.point();
    if (i === this.hovered) return;
    this.hovered = i;
    this.element.dataset.over = i;
    this.levels = brightness(this.model, i);
    if (!this.graph) return;
    for (const node of this.nodes) if (node.__threeObj) node.__threeObj.material = this.material(node.token, this.levels[node.id] < 1);
    this.lines();
    this.wake();
  }

  // The tip is beside the pointer
  point() {
    const [px, py] = this.pointer, { width } = this.size;
    Object.assign(this.tip.style, { left: `${Math.min(px + 14, Math.max(width - 260, 0))}px`, top: `${py + 14}px` });
  }

  /** What a click on a point does, in words */
  says(i) { return this.model.filters[i] ? 'Click to narrow by it' : 'Click to read it'; }

  choose(i) {
    if (i < 0) return;
    if (this.model.filters[i]) this.act.narrow(this.model.filters[i]);
    else this.act.open(this.model.ids[i]);
  }

  // The pointer has gone. The library goes on believing it where it last was, and would not say when it comes
  // back to the same point: so it is told that the pointer is far away
  left() {
    this.hover(-1);
    this.scene.querySelector('canvas')?.parentElement.dispatchEvent(new PointerEvent('pointermove', { clientX: -1e5, clientY: -1e5 }));
    this.wake();
  }

  // Whoever is at the picture wakes it. The wheel zooms with Ctrl or ⌘ held, as a pinch on a trackpad does, and
  // scrolls the page otherwise: the library does not hear of it then
  gestures(signal) {
    const on = (type, handler, options) => this.element.addEventListener(type, handler, { signal, capture: true, ...options });
    on('pointermove', event => {
      const box = this.element.getBoundingClientRect();
      this.pointer = [event.clientX - box.left, event.clientY - box.top];
      this.point();
      this.wake();
    }, { passive: true });
    for (const type of ['pointerdown', 'pointerup', 'touchstart', 'keydown']) on(type, () => this.wake(), { passive: true });
    on('pointerleave', () => this.left(), { capture: false });
    on('wheel', event => { if (event.ctrlKey || event.metaKey) this.wake(); else event.stopPropagation(); }, { passive: true });
  }
}

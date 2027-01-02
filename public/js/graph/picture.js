// The picture of one drawing, in three dimensions: 3d-force-graph lays the points out, draws them and their lines with
// WebGL and says which one the pointer is on; the names are written over it (labels.js). The library is fetched
// when the first picture is drawn, from this server.
//
// It rests: the layout ends after TICKS steps, and from then nothing is drawn unless somebody is at it. When the
// drawing goes, so does what WebGL held.
import { h, shorten } from '../elements.js';
import { THEME_CHANGE } from '../tokens.js';
import { Labels } from './labels.js';
import { brightness, DIM } from './model.js';
import { arrowColour, inward, lineColour, linksOf, nodesOf, palette } from './scene.js';
import { closer, fitted, framed, held, lens, turned, view } from './camera.js';
import { follow, unfollow } from '../tips/following.js';

const WARM = 60;    // steps of the layout before it is first shown
const TICKS = 300;  // steps after which it has come to rest
const IDLE = 1200;  // ms without anybody at it until it stops drawing
const FLIGHT = 400; // ms the camera takes to a new place; none for who wants no motion
const MARGIN = 28, SIDE = 90; // px around the points when all of them are shown; at the sides there is room for names
const LARGEST = 3; // px that a length of 1 gets at most when all of them are shown: two documents side by side would else be at the two ends of the picture
const STEP = Math.PI / 8; // one turn by a button
const SLACK = 8; // px that a press may stray and still be a click: a hand that is not steady, or a large pointer, moves that much
const BUNDLED = 2500; // lines from which the library draws them together: fewer calls, and a first frame that takes longer
const REACH = 260; // how far a point pushes others away
const FLOW = 400; // ms without a turn of the wheel after which the next one is a new gesture

/** The library, once for the page. Its name is in the page's import map (config/importmap.rb) */
export const library = () => import('3d-force-graph');

/** What a point is made of, by LOOKS[kind].shape: a ball, a box, a diamond, a ring. three: what vendor/npm/entries/graph/3d-force-graph.js gives
 *  of the library's own three.js */
export function shapes(three) {
  return [new three.SphereGeometry(1, 20, 14), new three.BoxGeometry(1.5, 1.5, 1.5), new three.OctahedronGeometry(1.25), new three.TorusGeometry(0.85, 0.32, 10, 24)];
}

export class Picture {
  /** act: { open(documentId), narrow(filter), says(i) }; says, which may be missing: what a click on a point does, in words.
   *  make: { base, scrolls } of a page that has the picture alone, and { library, labels, still, later, tip, frame }, a test seam.
   *  from: how the picture before this one stood, when this is the same with more or fewer points: { places: one for each point or
   *  nothing, position, target }; it goes on from there, seen from the same side, and all of it is shown. base: how a picture of the same drawing stood (standing()): this one begins so and comes back to it. scrolls: whether the
   *  page around it does; where it does not, the wheel and every finger are the picture's */
  constructor(model, act, make = {}) {
    this.model = model;
    this.act = act;
    this.make = {
      base: null,
      from: null,
      scrolls: true,
      library,
      labels: () => new Labels(model),
      still: () => matchMedia('(prefers-reduced-motion: reduce)').matches, // who wants no motion gets none
      later: (act, ms) => setTimeout(act, ms),
      // A point of a canvas is no element, so its tooltip follows the pointer, clear of it (tips/following.js). It says the
      // name, which is written at the point and stands in the lists below the picture, where the keyboard comes to it
      tip: { show: follow, hide: unfollow },
      frame: act => requestAnimationFrame(act), // with the next frame
      ...make
    };
    this.graph = null;
    this.settled = false; // the layout has come to rest
    this.halted = false;  // nobody looks: stopped from outside
    this.awake = false;   // frames are drawn
    this.moved = false;   // the reader turned, moved or zoomed it: the view is theirs, and is not fitted any more
    this.hovered = -1;
    this.press = null;    // { id, x, y, moved } of the pointer that is down: where it went down, and whether the view was the reader's then
    this.dragged = false; // the last press turned or moved the picture, and was no click
    this.levels = brightness(model);
    this.colours = palette(model);
    this.materials = new Map();
    this.size = { width: 0, height: 0 }; // of the picture on the page, px
    this.scene = h('div.scene', { role: 'img', 'aria-label': 'A graph of these documents, what they share and which of them leads to which, in three dimensions. The lists below say the same.' });
    this.labels = this.make.labels();
    // for the tests, which cannot ask a canvas: what it does, and the point under the pointer
    this.element = h('div.picture', { 'data-state': 'loading', 'data-over': -1 },
      this.scene, this.labels.element);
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
    const { base, from, scrolls } = this.make, warm = from ? 0 : WARM, done = still || base; // where the points are is known, or worked out before the first frame
    this.nodes = nodesOf(this.model);
    base?.places.forEach(([x, y, z], i) => Object.assign(this.nodes[i], { x, y, z }));
    from?.places.forEach((place, i) => { if (place) Object.assign(this.nodes[i], { x: place[0], y: place[1], z: place[2] }); });
    const links = linksOf(this.model);
    const graph = this.graph = this.canvas(ForceGraph3D);
    graph.width(width).height(height).showNavInfo(false).showPointerCursor(one => one?.id !== this.model.asked || this.model.asked < 0).backgroundColor(this.colours.field)
      .nodeRelSize(1).nodeVal('val').nodeThreeObject(node => this.shape(node))
      .linkOpacity(1).linkWidth('width').linkResolution(5).linkColor(link => lineColour(this.colours, link, this.levels))
      .linkDirectionalArrowLength('arrow').linkDirectionalArrowRelPos(1).linkDirectionalArrowColor(link => arrowColour(this.colours, link, this.levels))
      .enableNodeDrag(false).pointerRaycasterThrottleMs(0) // which point a press is on is known in its first frame
      .optimizeLinkRendering(links.length > BUNDLED)
      .onNodeHover(node => this.hover(node ? node.id : -1))
      .onNodeClick(node => this.clicked(node.id))
      .warmupTicks(base ? 0 : still ? TICKS : warm).cooldownTicks(done ? 0 : TICKS - warm).cooldownTime(Infinity)
      .onEngineTick(() => this.ticked())
      .onEngineStop(() => this.rested());
    graph.d3Force('link').distance(link => link.distance).strength(link => link.strength);
    graph.d3Force('charge').strength(node => node.charge).distanceMax(REACH);
    graph.d3Force('inward', inward());
    graph.graphData({ nodes: this.nodes, links });
    if (from) graph.cameraPosition(from.position, from.target, 0);
    // the library forbids it on the canvas itself: a finger that goes up or down scrolls the page, one that goes sideways turns
    graph.renderer().domElement.style.touchAction = scrolls ? 'pan-y' : 'none';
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
  ticked() { if (!this.moved) this.show(0); }

  // The layout has come to rest: all of it is shown, unless the reader looks at something
  rested() {
    this.settled = true;
    this.element.dataset.state = 'settled';
    if (!this.moved) this.home(0);
  }

  /** As it began: as it stood when it was taken away, or else all of it. ms: how long the camera takes */
  home(ms = this.flight()) {
    if (!this.graph) return;
    this.moved = false;
    this.show(ms);
    this.wake(ms + IDLE);
  }

  // What is seen as long as the reader does not move it
  show(ms) {
    const { base } = this.make, { width, height } = this.size;
    if (!base) this.aim(ms);
    else if (width && height) { const to = framed(base, width, height); this.graph.cameraPosition(to.position, to.target, ms); }
  }

  /** How it stands now: { width, height, position, target, places: [[x, y, z]] }; null before there is a picture */
  standing() {
    if (!this.graph) return null;
    const place = ({ x, y, z }) => ({ x, y, z }), short = value => Math.round(value * 100) / 100;
    return { ...this.size, position: place(this.graph.cameraPosition()), target: place(this.graph.controls().target), places: this.nodes.map(({ x, y, z }) => [x, y, z].map(short)) };
  }

  /** All of it, as large as it goes up to LARGEST, from where the camera looks. ms: how long the camera takes */
  fit(ms = this.flight()) {
    this.aim(ms);
    this.wake(ms + IDLE);
  }
  
  aim(ms) {
    const { graph } = this, { width, height } = this.size, { x, y, z } = graph.controls().target, focal = graph.camera().projectionMatrix.elements[5];
    if (!width || !height) return;
    const to = fitted(this.nodes, { position: graph.cameraPosition(), target: { x, y, z } }, lens(1 / focal, width, height, MARGIN, Math.min(SIDE, width / 6)));
    if (to) graph.cameraPosition(held(to.position, to.target, focal * height / (2 * LARGEST)), to.target, ms);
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
    if (this.hovered >= 0) this.make.tip.hide();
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
    if (this.settled && !this.moved) this.show(0);
    this.wake();
  }

  /** All of it, as large as it goes up to LARGEST */
  refit() {
    if (!this.graph) return;
    this.moved = Boolean(this.make.base); // all of it is then not what it comes back to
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

  // After each frame the names are where the points are. The library takes a new size a moment after it is told: a frame before
  // that has the proportions of the old one, and is not shown as the first, nor are the names put where they would not stay
  paint() {
    const { graph, nodes } = this, camera = graph.camera(), { width, height } = this.size;
    if (Math.abs(camera.aspect - width / height) > 0.001) return;
    this.labels.draw({ places: i => nodes[i], seen: view(camera.projectionMatrix.elements, camera.matrixWorldInverse.elements), width, height, hovered: this.hovered });
    this.element.classList.add('ready');
  }

  /** In the colours of the theme as it is now */
  recolour() {
    this.colours = palette(this.model);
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
    if (i === this.hovered) return;
    if (i < 0) this.make.tip.hide(); else this.make.tip.show(this.told(i));
    this.hovered = i;
    this.element.dataset.over = i;
    this.levels = brightness(this.model, i);
    if (!this.graph) return;
    for (const node of this.nodes) if (node.__threeObj) node.__threeObj.material = this.material(node.token, this.levels[node.id] < 1);
    this.lines();
    this.wake();
  }

  /** What the tooltip of a point says: its name, and what a click on it does */
  told(i) { return i === this.model.asked ? this.model.tip : { title: shorten(this.model.labels[i], 160), act: this.act.says?.(i) ?? this.says(i) }; }

  /** What a click on a point does, in words */
  says(i) { return this.model.filters[i] ? 'Click to narrow by it' : 'Click to read it'; }

  /** The library says of a click one frame after the release. One that came at the end of a drag is none: the library
   *  takes a slow finger for one that did not move */
  clicked(i) { if (!this.dragged) this.choose(i); }

  /** A pointer went down: a click until it strays. A second finger makes it none */
  pressed({ isPrimary, pointerId, clientX, clientY }) {
    this.dragged = !isPrimary;
    if (isPrimary) this.press = { id: pointerId, x: clientX, y: clientY, moved: this.moved };
  }

  /** Whether the pointer that is down is still where it went down, or near enough. Once it was not, it is a drag to its end,
   *  and the view is the reader's. A press alone does not make it theirs: after a click the picture is fitted as before */
  steady({ pointerId, clientX, clientY }) {
    const { press } = this;
    if (!press) return false;
    if (press.id === pointerId && Math.hypot(clientX - press.x, clientY - press.y) > SLACK) this.dragged = true;
    if (this.dragged) this.moved = true;
    return press.id === pointerId && !this.dragged;
  }

  /** The browser took the finger to scroll the page. The library does not hear of that and would wait for the release, and
   *  take the next tap for the end of this drag: it is told of one, by a button that it has no click for */
  taken() {
    if (this.press) this.moved = this.press.moved; // to scroll is not to turn
    this.press = null;
    this.dragged = true;
    this.tell('pointerup', { button: 1 });
  }

  /** Says something of the pointer to the library alone: what it listens to is the element around its canvas */
  tell(type, what) { this.scene.querySelector('canvas')?.parentElement.dispatchEvent(new PointerEvent(type, what)); }

  choose(i) {
    if (i < 0 || i === this.model.asked) return; // a click on the search would lead to where one is
    if (this.model.filters[i]) this.act.narrow(this.model.filters[i]);
    else this.act.open(this.model.ids[i]);
  }

  // The pointer has gone. The library goes on believing it where it last was, and would not say when it comes
  // back to the same point: so it is told that the pointer is far away
  left() {
    if (this.listening.signal.aborted) return;
    this.hover(-1);
    this.tell('pointermove', { clientX: -1e5, clientY: -1e5 });
    this.wake();
  }

  // Whoever is at the picture wakes it. The wheel zooms. Only when it was scrolling the page, and the picture came under the
  // pointer on the way, does it go on with the page until it rests: the library does not hear of it then
  gestures(signal) {
    const on = (type, handler, options) => this.element.addEventListener(type, handler, { signal, capture: true, ...options });
    for (const type of ['pointermove', 'pointerdown', 'pointerup', 'touchstart', 'keydown']) on(type, () => this.wake(), { passive: true });
    on('pointerdown', event => this.pressed(event), { passive: true });
    on('pointermove', event => { if (this.steady(event)) event.stopPropagation(); }, { passive: true }); // the library would take it for a drag
    on('pointerup', () => { this.press = null; }, { passive: true });
    on('pointercancel', () => this.taken(), { passive: true });
    // A finger that is lifted leaves at once, and the library says of its click with the next frame: it is told after that
    on('pointerleave', () => this.make.frame(() => this.left()), { capture: false });
    let paged = -Infinity; // when the wheel last scrolled the page
    addEventListener('wheel', event => { if (!event.composedPath().includes(this.element)) paged = event.timeStamp; }, { signal, capture: true, passive: true });
    on('wheel', event => {
      const passing = this.make.scrolls && !event.ctrlKey && !event.metaKey && event.timeStamp - paged < FLOW;
      if (passing) { paged = event.timeStamp; event.stopPropagation(); } else { this.moved = true; this.wake(); }
    }, { passive: true });
  }
}

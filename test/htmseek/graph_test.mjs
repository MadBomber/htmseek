// The Graph tab without a browser. Run by export_test.rb, or alone:
//   node --test test/htmseek/graph_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  constructor(tag = 'div') { super(); Object.assign(this, { tag, children: [], className: '', textContent: '', attributes: {}, properties: {}, dataset: {} }); }
  style = { setProperty: (name, value) => { this.properties[name] = value; } };
  classList = { add: name => { this.className += ` ${name}`; }, toggle() {}, remove() {} };
  append(...all) { this.children.push(...all); }
  replaceChildren(...all) { this.children = all; }
  setAttribute(name, value) { this.attributes[name] = value; }
  removeAttribute(name) { delete this.attributes[name]; }
  hasAttribute(name) { return name in this.attributes; }
  getContext() { return null; }
  getBoundingClientRect() { return { left: 0, top: 0, width: 800, height: 600 }; }
  querySelector() { return null; }
}
globalThis.Node = Element;
globalThis.document = Object.assign(new EventTarget(), { getElementById: () => null, querySelector: () => null, createElement: tag => new Element(tag), createElementNS: (_, tag) => new Element(tag), head: new Element(), documentElement: { dataset: {} } });
globalThis.requestAnimationFrame = () => 1;
globalThis.cancelAnimationFrame = () => {};
globalThis.ResizeObserver = class { observe() {} disconnect() {} };
// The page, as far as a picture knows it: its theme, and the word that the theme has changed
const page = new EventTarget(), THEME = { field: '#101010', ink: '#f0f0f0', document: '#0000ff', c2: '#ff0000', tag: '#00ff00', proposition: '#808080', entity: '#ffa500' };
globalThis.addEventListener = page.addEventListener.bind(page);
globalThis.getComputedStyle = () => ({ getPropertyValue: name => THEME[name.slice(2)] ?? '' });

const { arrows, buildModel, brightness, DIM, keysOf, LAYERS } = await import('../../public/js/graph/model.js');
const { nodesOf, linksOf, palette, lineColour, arrowColour, end, inward } = await import('../../public/js/graph/scene.js');
const { closer, framed, held, turned, times, view, onScreen, middle, fitted, lens, sides, spread, away, level } = await import('../../public/js/graph/camera.js');
const { fits, byRank, beside, written, inMiddle, open } = await import('../../public/js/graph/labels.js');
const { Picture, shapes } = await import('../../public/js/graph/picture.js');
const { ALL, KEY, asked: askedSize, chooser, keep, read, size } = await import('../../public/js/graph/size.js');
const { searchFor } = await import('../../public/js/graph/old_address.js');
const { Hidden, hiddenOf, kindOf, LINKS: ARROWS } = await import('../../public/js/graph/hidden.js');
const { foundIn, pointOf } = await import('../../public/js/graph/asked.js');
const { read: readQuery } = await import('../../public/js/query.js');
const { styled, Tab, narrower, groups, lists, without, linked, exportOf, download } = await import('../../public/js/search/tabs/graph.js');
const { THEME_CHANGE } = await import('../../public/js/tokens.js');

/** Every element in the tree with this tag */
const all = (element, tag) => [element, ...element.children ?? []].flatMap((one, i) => !one?.tag ? [] : i === 0 ? (one.tag === tag ? [one] : []) : all(one, tag));
const text = element => typeof element === 'string' ? element : [element.textContent, ...element.children.map(text)].join(' ').replace(/\s+/g, ' ').trim();

const thing = (kind, group, label, token, value, documents) => ({ kind, group, label, token, text: value, filter: `${kind}.${group}.${value}`, documents });
// Two documents about slugs, one of them and a third in the north bed
const DRAWING = {
  query: 'q=shade', total: 3, exact: true, limit: 60, shared_limit: 28, choices: { documents: [], shared: [] }, suggestions: [], left_out: 0,
  documents: [{ id: 7, title: 'Ferns', date: null }, { id: 8, title: 'Hostas', date: null }, { id: 9, title: 'Mosses', date: null }],
  shared: [thing('name', 'pest', 'Pests', 'c2', 'slug', [7, 8, 8]), thing('term', 'beds', 'Beds', 'tag', 'north', [7, 9, 404]), thing('facet', 'source', 'Source', 'proposition', 'main', [7, 8])]
};

test('the documents come first, then what they share; a line counts once, and none goes nowhere', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual([made.N, made.documents], [6, 3]);
  assert.deepEqual(made.kindOf, ['document', 'document', 'document', 'name', 'term', 'facet']);
  assert.deepEqual([...made.layers.name.ends], [0, 3, 1, 3]);
  assert.deepEqual([...made.layers.term.ends], [0, 4, 2, 4]);
  assert.deepEqual([...made.links], [3, 2, 1, 2, 2, 2]);
  assert.deepEqual(made.near[3], [0, 1]);
  assert.deepEqual(made.filters.slice(2, 4), [null, 'name.pest.slug']);
  assert.ok(made.radius[0] > made.radius[2], 'more lines, a larger point');
});

test('one that the pointer is over stands out with what it is joined to', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual([...brightness(made)], [1, 1, 1, 1, 1, 1]);
  assert.deepEqual([...brightness(made, 3)].map(level => level === 1), [true, true, false, true, false, false]);
});

// ── what the library is given: scene.js ──
test('the library gets a node for each point, of the shape and size of its kind', () => {
  const made = buildModel(DRAWING), nodes = nodesOf(made);
  assert.deepEqual(nodes.map(one => [one.id, one.kind, one.token, one.shape]), [[0, 'document', 'document', 0], [1, 'document', 'document', 0], [2, 'document', 'document', 0], [3, 'name', 'c2', 2], [4, 'term', 'tag', 1], [5, 'facet', 'proposition', 3]]);
  assert.ok(nodes.every((one, i) => one.radius === made.radius[i] && Math.abs(Math.cbrt(one.val) - one.radius) < 1e-6), 'the library takes the radius from the volume');
  assert.ok(nodes[0].charge < nodes[3].charge && nodes[3].charge < 0, 'a document pushes harder than what is shared');
});

test('the library gets a link for each line, with the spring of its layer, and an arrow only from document to document', () => {
  const links = linksOf(buildModel({ ...DRAWING, links: [{ from: 7, to: 9, kind: 'embed' }] }));
  assert.deepEqual(links.map(one => [one.source, one.target, one.layer]), [[0, 3, 'name'], [1, 3, 'name'], [0, 4, 'term'], [2, 4, 'term'], [0, 5, 'facet'], [1, 5, 'facet'], [0, 2, 'link']]);
  assert.deepEqual(links.map(one => one.arrow > 0), [false, false, false, false, false, false, true]);
  assert.deepEqual([links[0].distance, links[0].strength], [LAYERS.name.rest, LAYERS.name.pull]);
  assert.ok(links.at(-1).width > links[0].width, 'a link is thicker than what is shared');
  assert.deepEqual(linksOf(buildModel({ documents: DRAWING.documents, shared: [] })), []);
});

test('every colour of the picture is one of the theme, read when it is asked for', () => {
  const made = buildModel(DRAWING), asked = [], colours = palette(made, name => { asked.push(name); return `<${name}>`; });
  assert.deepEqual(colours, { field: '<field>', ink: '<ink>', points: { document: '<document>', c2: '<c2>', tag: '<tag>', proposition: '<proposition>' },
    lines: { name: '<entity>', term: '<tag>', facet: '<proposition>', link: '<ink>', asked: '<ink>' } });
  assert.deepEqual(new Set(asked), new Set(['field', 'ink', 'document', 'c2', 'tag', 'proposition', 'entity']));
  assert.equal(palette(made).points.c2, '#ff0000', 'by default from the page');
});

test('a line lets through what its layer says, and steps back with either of its ends', () => {
  const made = buildModel({ ...DRAWING, links: [{ from: 7, to: 9, kind: 'embed' }] }), colours = palette(made), links = linksOf(made);
  assert.equal(lineColour(colours, links[0], brightness(made)), '#ffa50080');
  assert.equal(lineColour(colours, links[0], brightness(made, 2)), '#ffa5001a', 'neither end is near the third document');
  assert.equal(lineColour(colours, { ...links[0], source: { id: 0 }, target: { id: 3 } }, brightness(made, 3)), '#ffa50080', 'the layout has put the nodes where the numbers were');
  assert.equal(end({ id: 4 }), 4);
  assert.equal(arrowColour(colours, links.at(-1), brightness(made)), '#f0f0f0ff');
  assert.equal(arrowColour(colours, links.at(-1), brightness(made, 1)), `#f0f0f0${Math.round(DIM / 3 * 255).toString(16).padStart(2, '0')}`);
});

// ── where the camera is: camera.js ──
const near = (a, b) => Object.keys(b).every(key => Math.abs(a[key] - b[key]) < 1e-9);
const IDENTITY = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
// A camera at z = 10 that looks at the middle; of what is at distance 1, 1 upwards is the rim of the picture
const PROJECTION = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, -1, -1, 0, 0, -0.2, 0], AWAY = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, -10, 1];

test('the camera comes closer on its line, and turns around what it looks at', () => {
  assert.ok(near(closer({ x: 0, y: 0, z: 100 }, { x: 0, y: 0, z: 0 }, 2), { x: 0, y: 0, z: 50 }));
  assert.ok(near(closer({ x: 10, y: 20, z: 110 }, { x: 10, y: 20, z: 10 }, 0.5), { x: 10, y: 20, z: 210 }));
  const quarter = turned({ x: 0, y: 5, z: 100 }, { x: 0, y: 0, z: 0 }, Math.PI / 2);
  assert.ok(near(quarter, { x: 100, y: 5, z: 0 }), 'as far away, as high');
  assert.ok(near(turned(quarter, { x: 0, y: 0, z: 0 }, -Math.PI / 2), { x: 0, y: 5, z: 100 }));
});

test('a place in the graph is a place on the screen, larger when it is nearer, and none behind the camera', () => {
  assert.deepEqual(times(IDENTITY, AWAY), AWAY);
  const seen = view(PROJECTION, AWAY);
  assert.deepEqual(onScreen(seen, { x: 0, y: 0, z: 0 }, 800, 600), { x: 400, y: 300, scale: 30 });
  const up = onScreen(seen, { x: 0, y: 5, z: 0 }, 800, 600), nearer = onScreen(seen, { x: 0, y: 0, z: 5 }, 800, 600);
  assert.deepEqual([up.x, up.y], [400, 150]);
  assert.equal(nearer.scale, 60);
  assert.equal(onScreen(seen, { x: 0, y: 0, z: 20 }, 800, 600), null);
});

test('all of it fits: the camera keeps its direction and stands as near as the widest of them lets it', () => {
  const balls = [{ x: -50, y: 0, z: 0, radius: 10 }, { x: 50, y: 20, z: 0, radius: 10 }], camera = { position: { x: 0, y: 0, z: 500 }, target: { x: 0, y: 0, z: 0 } };
  assert.deepEqual(middle(balls), { x: 0, y: 10, z: 0 });
  const to = fitted(balls, camera, { tall: 1, wide: 2 });
  assert.ok(near(to.target, { x: 0, y: 10, z: 0 }));
  assert.ok(near(to.position, { x: 0, y: 10, z: 30 }), 'sideways it is 60 from the middle to the rim of a ball, and the lens sees twice its distance');
  const seen = view([0.5, 0, 0, 0, 0, 1, 0, 0, 0, 0, -1, -1, 0, 0, -0.2, 0], [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, -10, -30, 1]);
  assert.ok(Math.abs(onScreen(seen, { x: 60, y: 10, z: 0 }, 800, 400).x - 800) < 1e-6, 'the rim of the ball is at the rim of the picture');
  assert.equal(fitted([], camera, { tall: 1, wide: 2 }), null);
  assert.ok(Number.isFinite(fitted(balls, { position: { x: 0, y: 0, z: 0 }, target: { x: 0, y: 0, z: 0 } }, { tall: 1, wide: 2 }).position.z), 'a camera that looks nowhere looks ahead');
});

test('what is nearer is larger, so the camera looks at the middle of the picture and not of the box', () => {
  const balls = [{ x: -50, y: 0, z: 0, radius: 10 }, { x: 50, y: 20, z: 0, radius: 10 }, { x: 0, y: -60, z: 40, radius: 5 }], glass = { tall: 1, wide: 2 };
  for (const position of [{ x: 500, y: 0, z: 0 }, { x: 300, y: 200, z: -100 }, { x: 0, y: 0, z: 500 }]) {
    const camera = { position, target: { x: 0, y: 0, z: 0 } }, to = fitted(balls, camera, glass), facing = sides(camera);
    assert.ok(near(sides(to).forward, facing.forward), 'it looks the way it looked');
    const far = Math.hypot(to.position.x - to.target.x, to.position.y - to.target.y, to.position.z - to.target.z);
    assert.ok(Math.abs(far - away(balls, to.target, facing, glass)) < 1e-9);
    const { across, upwards } = spread(balls, to.target, far, facing);
    assert.ok(Math.max(-across[0], across[1]) <= glass.wide + 1e-9 && Math.max(-upwards[0], upwards[1]) <= glass.tall + 1e-9, 'all of them are in the picture');
    assert.ok(Math.max(-across[0], across[1]) > glass.wide * 0.97 || Math.max(-upwards[0], upwards[1]) > glass.tall * 0.97, 'and one is at its rim');
    assert.ok(Math.abs(across[0] + across[1]) < 0.06 && Math.abs(upwards[0] + upwards[1]) < 0.06, 'as much is left free on one side as on the other');
  }
});

test('the middle of a picture is nearer to what is near the camera', () => {
  assert.ok(Math.abs(level([{ at: -10, radius: 0, deep: 100 }, { at: 10, radius: 0, deep: 100 }])) < 1e-6);
  const by = level([{ at: -10, radius: 2, deep: 100 }, { at: 10, radius: 2, deep: 20 }]);
  assert.ok(Math.abs((-12 - by) / 100 + (12 - by) / 20) < 1e-6 && by > 5);
});

test('the lens leaves room at the rims, more at the sides, where the names are', () => {
  const made = lens(0.5, 800, 400, 20, 80);
  assert.ok(near(made, { tall: 0.5 * 0.9, wide: 0.5 * 2 * 0.8 }));
  assert.ok(lens(0.5, 100, 400, 500, 500).tall > 0, 'however small the picture is');
});

// ── the names over the picture: labels.js ──
test('shared things are named first, and names do not cover each other', () => {
  const made = buildModel(DRAWING);
  assert.deepEqual(byRank(made), [3, 4, 5, 0, 1, 2]);
  assert.ok(!fits([10, 5, 50], [[40, 10, 80]]));
  assert.ok(fits([10, 50, 50], [[40, 10, 80]]));
});

test('a name stands to the right of its point, or to the left where the picture ends', () => {
  assert.equal(beside({ x: 100, reach: 5 }, 60, 800), 112);
  assert.equal(beside({ x: 780, reach: 5 }, 60, 800), 708);
  assert.equal(beside({ x: 30, reach: 5 }, 790, 800), 42, 'one that fits on neither side begins at its point');
});

test('names are written where there is room, in their order, and never for a point that is not seen', () => {
  const points = [{ x: 100, y: 100, reach: 5 }, { x: 104, y: 104, reach: 5 }, null, { x: 900, y: 100, reach: 5 }, { x: 100, y: 300, reach: 5 }];
  const widths = [50, 50, 50, 50, 50], size = { width: 800, height: 600 };
  assert.deepEqual(written([0, 1, 2, 3, 4], points, widths, size), [{ i: 0, left: 112, y: 100 }, { i: 4, left: 112, y: 300 }]);
  assert.deepEqual(written([1, 0], points, widths, size).map(one => one.i), [1], 'the first in the order has the place');
  const boxes = [[100, 104, 200]];
  assert.deepEqual(written([1, 4], points, widths, size, boxes, true).map(one => one.i), [1, 4], 'the one under the pointer is written whatever is there');
  assert.equal(boxes.length, 3, 'and what is written takes its place');
});

test('the kind of a link is written in the middle of its line, where there is room', () => {
  const points = [{ x: 100, y: 100, reach: 5 }, { x: 300, y: 100, reach: 5 }, null], size = { width: 800, height: 600 };
  const arrows = [{ from: 0, to: 1, kinds: ['embed'] }, { from: 1, to: 0, kinds: ['link'] }, { from: 0, to: 2, kinds: ['link'] }, { from: 0, to: 1, kinds: [] }];
  assert.deepEqual(inMiddle(arrows, points, [40, 40, 40, 40], size, []), [{ k: 0, x: 200, y: 100 }]);
  assert.deepEqual(inMiddle(arrows, points, [40, 40, 40, 40], size, [], true).map(one => one.k), [0, 1], 'those of the point under the pointer are all written');
});

test('a link to the old graph leads to the graph of a search', () => {
  assert.equal(searchFor(new URLSearchParams('article=12')), '#/search/graph?f=only..12&d=12');
  for (const other of ['', 'topic=3', 'article=nine', 'article=0']) assert.equal(searchFor(new URLSearchParams(other)), '#/search/graph', other);
});

// ── the picture: picture.js, with a library that draws nothing ──
/** 3d-force-graph as far as a picture uses it: what it was told, and what it was asked to do */
function library({ fails = false } = {}) {
  const graphs = [];
  class Solid { constructor(...given) { this.given = given; this.disposed = false; } dispose() { this.disposed = true; } }
  class Material extends Solid { constructor(given) { super(given); Object.assign(this, given, { color: { now: given.color, set: value => { this.color.now = value; } } }); } }
  class Mesh { constructor(geometry, material) { Object.assign(this, { geometry, material, scale: { setScalar: size => { this.size = size; } } }); } }
  class ForceGraph3D {
    constructor(element, options) {
      if (fails) throw new Error('Error creating WebGL context.');
      Object.assign(this, { element, options, told: {}, forces: {}, did: [], running: true, flights: [], heard: {}, shown: {} });
      this.target = { x: 0, y: 0, z: 0 };
      this.position = { x: 0, y: 0, z: 1000 };
      graphs.push(this);
      // whatever else it is told, it keeps, and says again when asked: graph.width(800) and graph.width()
      this.self = new Proxy(this, { get: (graph, name) => name in graph ? graph[name] : (...given) => given.length ? (graph.told[name] = given[0], graph.self) : graph.told[name] });
      return this.self;
    }
    d3Force(name, made) { if (made) { this.forces[name] = made; return this.self; } const force = this.forces[name] ??= { told: {} }; return new Proxy(force, { get: (_, key) => key === 'told' ? force.told : value => { force.told[key] = value; return this.d3Force(name); } }); }
    graphData(data) { if (!data) return this.data; this.data = data; data.nodes.forEach(node => { node.__threeObj = this.told.nodeThreeObject(node); if (node.x === undefined) Object.assign(node, { x: node.id * 10, y: 0, z: 0 }); }); return this.self; }
    controls() { return { target: this.target, addEventListener: (type, heard) => { this.heard[type] = heard; } }; }
    scene() { return this.shown; }
    aspect = 800 / 600;
    camera() { return { aspect: this.aspect, projectionMatrix: { elements: PROJECTION }, matrixWorldInverse: { elements: AWAY } }; }
    canvas = { style: { touchAction: 'none' } }; // as the library leaves it
    renderer() { return { domElement: this.canvas, forceContextLoss: () => this.did.push('lost') }; }
    cameraPosition(position, target, ms) { if (!position) return { ...this.position }; this.flights.push(ms); this.position = position; this.target = target; return this.self; }
    pauseAnimation() { this.running = false; return this.self; }
    resumeAnimation() { this.running = true; return this.self; }
    _destructor() { this.did.push('destroyed'); }
  }
  const made = { default: ForceGraph3D, Mesh, MeshLambertMaterial: Material, SphereGeometry: Solid, BoxGeometry: Solid, OctahedronGeometry: Solid, TorusGeometry: Solid };
  return { graphs, made };
}

/** A picture with such a library. still: whether the reader wants no motion */
async function picture({ act = {}, still = false, fails = false, drawing = DRAWING, make = {} } = {}) {
  const { graphs, made } = library({ fails }), timers = [], painted = [], tips = [], frames = [];
  const shown = new Picture(buildModel(drawing), act, {
    library: async () => made, still: () => still, later: (run, ms) => { timers.push({ run, ms }); return timers.length; },
    frame: act => frames.push(act),
    labels: () => ({ element: new Element(), draw: scene => painted.push(scene), measure() {} }),
    tip: { show: what => tips.push(what), hide: () => tips.push(null) }, // the tooltip that follows the pointer
    ...make
  });
  await shown.start();
  return { shown, graph: graphs[0], graphs, timers, painted, made, tips, frames };
}

test('the library is told the points, the lines and the colours of the theme, and nothing is written in', async () => {
  const { shown, graph } = await picture({ drawing: { ...DRAWING, links: [{ from: 7, to: 9, kind: 'embed' }] } });
  assert.equal(graph.options.controlType, 'orbit');
  assert.deepEqual([graph.data.nodes.length, graph.data.links.length], [6, 7]);
  assert.equal(graph.told.backgroundColor, '#101010');
  assert.deepEqual(graph.data.nodes.map(node => node.__threeObj.material.color.now), ['#0000ff', '#0000ff', '#0000ff', '#ff0000', '#00ff00', '#808080']);
  assert.deepEqual(graph.data.nodes.map(node => node.__threeObj.size), [...shown.model.radius]);
  assert.equal(new Set(graph.data.nodes.map(node => node.__threeObj.geometry)).size, 4, 'a shape for each kind');
  assert.equal(graph.told.linkColor(graph.data.links[0]), '#ffa50080');
  assert.equal(graph.told.linkDirectionalArrowColor(graph.data.links.at(-1)), '#f0f0f0ff');
  assert.deepEqual([graph.told.linkDirectionalArrowLength, graph.told.linkWidth, graph.told.nodeVal], ['arrow', 'width', 'val']);
  assert.equal(graph.forces.link.told.distance(graph.data.links[0]), LAYERS.name.rest);
  assert.equal(graph.forces.charge.told.strength(graph.data.nodes[0]), graph.data.nodes[0].charge);
  assert.deepEqual([graph.told.showNavInfo, graph.told.enableNodeDrag, graph.told.width, graph.told.height], [false, false, 800, 600]);
  assert.equal(shapes(Object.fromEntries(['SphereGeometry', 'BoxGeometry', 'OctahedronGeometry', 'TorusGeometry'].map(name => [name, class { constructor() { this.name = name; } }]))).map(one => one.name).join(' '),
    'SphereGeometry BoxGeometry OctahedronGeometry TorusGeometry', 'in the order of LOOKS: ball, box, diamond, ring');
});

test('it rests: the layout ends after its steps, and then nothing is drawn unless somebody is at it', async () => {
  const { shown, graph, timers } = await picture();
  assert.ok(Number.isFinite(graph.told.cooldownTicks) && graph.told.cooldownTicks > 0, 'the layout has an end');
  assert.equal(graph.told.cooldownTime, Infinity, 'which is a number of steps, not a time: a page that was hidden is not cut short');
  assert.ok(graph.running && shown.awake);
  timers.at(-1).run();
  assert.ok(graph.running, 'not while it is laid out');
  graph.told.onEngineStop();
  assert.deepEqual([shown.settled, shown.element.dataset.state], [true, 'settled']);
  timers.at(-1).run();
  assert.deepEqual([graph.running, shown.awake, shown.element.dataset.awake], [false, false, 'false']);
  shown.element.dispatchEvent(new Event('pointermove'));
  assert.ok(graph.running, 'the pointer wakes it');
  timers.at(-1).run();
  assert.ok(!graph.running, 'and it rests again');
  for (const act of [() => shown.zoom(1.3), () => shown.turn(1), () => shown.refit()]) { act(); assert.ok(graph.running); timers.at(-1).run(); assert.ok(!graph.running); }
});

test('while it is laid out all of it stays in the picture, until the reader looks at something', async () => {
  const { shown, graph } = await picture();
  graph.told.onEngineTick();
  assert.deepEqual(graph.flights, [0]);
  assert.ok(graph.position.z < 1000 && Math.abs(graph.target.x - 25) < 5, 'the camera looks at the middle of the points, which lie from 0 to 50');
  shown.moved = true;
  graph.told.onEngineTick();
  graph.told.onEngineStop();
  assert.equal(graph.flights.length, 1, 'the view is the reader\'s');
  shown.refit();
  assert.equal(graph.flights.length, 2);
  assert.ok(!shown.moved);
});

test('a page that nobody looks at draws nothing, and goes on when it is looked at', async () => {
  const { shown, graph, timers } = await picture();
  shown.halt();
  assert.ok(!graph.running);
  shown.element.dispatchEvent(new Event('pointermove'));
  assert.ok(!graph.running, 'whatever the pointer does');
  shown.run();
  assert.ok(graph.running);
  assert.ok(timers.length > 0);
});

test('a picture that was stopped before the library came does not start drawing', async () => {
  const { made, graphs } = library();
  let arrive;
  const shown = new Picture(buildModel(DRAWING), {}, { library: () => new Promise(done => { arrive = done; }), still: () => false, later: () => 1, labels: () => ({ element: new Element(), draw() {}, measure() {} }) });
  const started = shown.start();
  shown.halt();
  arrive(made);
  await started;
  assert.ok(!graphs[0].running);
});

test('who wants no motion gets none: the layout is done before it is shown, and the camera does not fly', async () => {
  const { shown, graph } = await picture({ still: true });
  assert.deepEqual([graph.told.cooldownTicks, graph.told.warmupTicks > 100], [0, true]);
  graph.told.onEngineStop();
  shown.zoom(1.3);
  shown.turn(-1);
  shown.refit();
  assert.deepEqual(graph.flights, [0, 0, 0, 0]);
  const moving = await picture();
  moving.shown.zoom(1.3);
  assert.ok(moving.graph.flights[0] > 0, 'who does not mind sees the camera go there');
});

test('the buttons bring the camera closer and turn it around what it looks at', async () => {
  const { shown, graph } = await picture();
  shown.zoom(2);
  assert.deepEqual(graph.position, { x: 0, y: 0, z: 500 });
  shown.turn(4);
  assert.ok(Math.abs(graph.position.x - 500) < 1e-6 && Math.abs(graph.position.z) < 1e-6, 'four steps are a quarter');
  assert.ok(shown.moved);
});

test('leaving frees what WebGL held, and a library that comes too late draws nothing', async () => {
  const { shown, graph } = await picture();
  const held = [...shown.geometries, ...shown.materials.values()];
  shown.destroy();
  assert.deepEqual(graph.did, ['destroyed', 'lost']);
  assert.ok(held.length >= 8 && held.every(one => one.disposed));
  assert.deepEqual([shown.graph, shown.awake], [null, false]);
  shown.wake();
  shown.zoom(2);
  shown.refit();
  assert.ok(!graph.running || graph.flights.length === 0, 'what is gone is not moved');
  const { made, graphs } = library();
  const late = new Picture(buildModel(DRAWING), {}, { library: async () => made, labels: () => ({ element: new Element(), draw() {}, measure() {} }) });
  const started = late.start();
  late.destroy();
  await started;
  assert.equal(graphs.length, 0);
});

test('a browser that cannot draw it says so in words', async () => {
  await assert.rejects(picture({ fails: true }), /cannot be drawn here: it needs WebGL\. The lists below say the same/);
});

test('the one under the pointer stands out with what it is joined to, in the picture and for who asks', async () => {
  const { shown, graph, tips } = await picture();
  graph.told.onNodeHover(graph.data.nodes[3]);
  assert.deepEqual(graph.data.nodes.map(node => node.__threeObj.material.opacity), [1, 1, DIM, 1, DIM, DIM]);
  assert.equal(graph.data.nodes[2].__threeObj.material.color.now, '#0000ff', 'what steps back keeps its colour');
  assert.deepEqual([shown.element.dataset.over, tips], [3, [{ title: 'slug', act: 'Click to narrow by it' }]]);
  graph.told.onNodeHover(graph.data.nodes[3]);
  assert.equal(tips.length, 1, 'the same point does not write its tooltip anew');
  assert.equal(graph.told.linkColor(graph.data.links[2]), '#00ff0017', 'a line of the others steps back');
  graph.told.onNodeHover(null);
  assert.deepEqual([shown.element.dataset.over, tips.at(-1)], [-1, null]);
  assert.ok(graph.data.nodes.every(node => node.__threeObj.material.opacity === 1));
});

test('the names are written anew after each frame, where the camera sees the points', async () => {
  const { shown, graph, painted } = await picture();
  graph.scene().onAfterRender();
  assert.deepEqual([painted[0].width, painted[0].height, painted[0].hovered], [800, 600, -1]);
  assert.deepEqual(painted[0].places(2), graph.data.nodes[2]);
  assert.equal(painted[0].seen.focal, 1);
  assert.match(shown.element.className, /ready/);
});

test('a frame in the proportions of another size is not shown, and no name is put by it', async () => {
  const { shown, graph, painted } = await picture();
  graph.aspect = 1440 / 1000; // the window's, as the library begins
  graph.scene().onAfterRender();
  assert.deepEqual([painted.length, /ready/.test(shown.element.className)], [0, false]);
  graph.aspect = 800 / 600;
  graph.scene().onAfterRender();
  assert.deepEqual([painted.length, /ready/.test(shown.element.className)], [1, true]);
});

test('the style of the tab is waited for once; one that did not come is asked for again', async () => {
  const before = { find: document.getElementById, append: document.head.append }, links = [];
  document.getElementById = () => links.at(-1) ?? null;
  document.head.append = link => { link.remove = () => links.pop(); links.push(link); };
  try {
    let there = false;
    const first = styled().then(() => { there = true; }), second = styled();
    assert.equal(links.length, 1);
    await null;
    assert.ok(!there);
    links[0].dispatchEvent(new Event('error'));
    await Promise.all([first, second]);
    assert.equal(links.length, 0);
    const again = styled();
    links[0].dispatchEvent(new Event('load'));
    await again;
    links[0].sheet = {};
    await styled();
    assert.equal(links.length, 1);
  } finally { document.getElementById = before.find; document.head.append = before.append; }
});

test('when the theme changes the picture has its colours, without being made anew', async () => {
  const { shown, graph } = await picture(), before = graph.data.nodes[0].__threeObj;
  Object.assign(THEME, { field: '#fafafa', document: '#000080', entity: '#804000' });
  page.dispatchEvent(new Event(THEME_CHANGE));
  assert.equal(graph.told.backgroundColor, '#fafafa');
  assert.equal(graph.data.nodes[0].__threeObj.material.color.now, '#000080');
  assert.equal(graph.data.nodes[0].__threeObj, before);
  assert.equal(graph.told.linkColor(graph.data.links[0]), '#80400080');
  assert.ok(graph.running, 'and is drawn once more');
  shown.destroy();
  Object.assign(THEME, { field: '#101010', document: '#0000ff', entity: '#ffa500' });
  page.dispatchEvent(new Event(THEME_CHANGE));
  assert.equal(graph.told.backgroundColor, '#fafafa', 'one that is gone hears nothing');
});

test('a click on what is shared narrows, one on a document opens it', async () => {
  const done = [], { shown, graph } = await picture({ act: { open: id => done.push(['open', id]), narrow: filter => done.push(['narrow', filter]) } });
  graph.told.onNodeClick(graph.data.nodes[3]);
  graph.told.onNodeClick(graph.data.nodes[1]);
  shown.choose(-1);
  assert.deepEqual(done, [['narrow', 'name.pest.slug'], ['open', 8]]);
});

/** A picture with a document under the pointer. send: a pointer event of it, and whether the library hears of it; told: what
 *  the library alone is told; done: what was opened */
async function pressable() {
  const done = [], told = [], made = await picture({ act: { open: id => done.push(id) } });
  globalThis.PointerEvent = class extends Event { constructor(type, given) { super(type); this.given = given; } };
  made.shown.scene.querySelector = () => ({ parentElement: { dispatchEvent: event => told.push([event.type, event.given]) } });
  const send = (type, x = 0, y = 0, more = {}) => {
    let heard = true;
    made.shown.element.dispatchEvent(Object.assign(new Event(type), { clientX: x, clientY: y, pointerId: 1, isPrimary: true, stopPropagation: () => { heard = false; } }, more));
    return heard;
  };
  return { ...made, done, told, send, click: () => made.graph.told.onNodeClick(made.graph.data.nodes[1]) };
}

test('a press that strays a little is a click, and the library does not hear that it moved', async () => {
  const { send, click, done } = await pressable();
  assert.ok(send('pointermove', 90, 90), 'without a button it hears everything');
  assert.ok(send('pointerdown', 100, 100));
  assert.deepEqual([send('pointermove', 104, 105), send('pointermove', 92, 100)], [false, false]);
  assert.ok(send('pointerup', 92, 100));
  assert.ok(send('pointermove', 93, 100), 'and everything again after the release');
  click();
  assert.deepEqual(done, [8]);
});

test('a press that strays farther is a drag to its end, and opens nothing even where it began', async () => {
  const { send, click, done } = await pressable();
  send('pointerdown', 100, 100);
  assert.deepEqual([send('pointermove', 108, 100), send('pointermove', 109, 100), send('pointermove', 100, 100)], [false, true, true]);
  send('pointerup', 100, 100);
  click();
  assert.deepEqual(done, []);
  send('pointerdown', 100, 100);
  send('pointerup', 100, 100);
  click();
  assert.deepEqual(done, [8], 'the next press is a click again');
});

test('two fingers zoom and open nothing, however little they move', async () => {
  const { send, click, done } = await pressable();
  send('pointerdown', 100, 100);
  send('pointerdown', 200, 100, { pointerId: 2, isPrimary: false });
  assert.ok(send('pointermove', 101, 100) && send('pointermove', 201, 100, { pointerId: 2, isPrimary: false }));
  send('pointerup', 101, 100);
  click();
  assert.deepEqual(done, []);
});

test('a finger that the browser takes to scroll the page leaves no press behind, and opens nothing', async () => {
  const { graph, send, click, done, told } = await pressable();
  assert.equal(graph.canvas.style.touchAction, 'pan-y');
  send('pointerdown', 100, 100);
  send('pointercancel');
  assert.deepEqual(told, [['pointerup', { button: 1 }]], 'by a button that the library has no click for');
  click();
  assert.deepEqual(done, []);
  assert.ok(send('pointermove', 101, 100), 'nothing is down');
});

test('the library is told that the pointer has gone only after it could say of a click', async () => {
  const { shown, graph, send, told, frames } = await pressable();
  graph.told.onNodeHover(graph.data.nodes[1]);
  send('pointerleave');
  assert.deepEqual([told, shown.hovered], [[], 1]);
  frames.at(-1)();
  assert.deepEqual([told, shown.hovered], [[['pointermove', { clientX: -1e5, clientY: -1e5 }]], -1]);
  send('pointerleave');
  shown.destroy();
  frames.at(-1)();
  assert.equal(told.length, 1, 'a picture that is gone says nothing');
});

test('a press does not make the view the reader\'s; a drag, two fingers and a zoom do, and a finger that scrolls does not', async () => {
  const press = async (...events) => { const { shown, send } = await pressable(); events.forEach(event => send(...event)); return shown.moved; };
  const second = { pointerId: 2, isPrimary: false };
  assert.equal(await press(['pointerdown', 100, 100], ['pointermove', 104, 105], ['pointerup', 104, 105]), false);
  assert.equal(await press(['pointerdown', 100, 100], ['pointermove', 120, 100], ['pointerup', 120, 100]), true);
  assert.equal(await press(['pointerdown', 100, 100], ['pointerdown', 200, 100, second], ['pointermove', 203, 100, second]), true);
  assert.equal(await press(['pointerdown', 100, 100], ['pointermove', 100, 120], ['pointercancel']), false);
  assert.equal(await press(['pointerdown', 1, 1], ['pointermove', 50, 1], ['pointerup', 50, 1], ['pointerdown', 1, 1], ['pointermove', 1, 50], ['pointercancel']), true, 'what was theirs stays theirs');
  assert.deepEqual([await press(['wheel', 0, 0, { ctrlKey: true }]), await press(['wheel'])], [true, true]);
});

test('a picture of another size is fitted again after a click, and not after a drag', async () => {
  const { shown, graph, send } = await pressable();
  graph.told.onEngineStop();
  const flown = width => { const before = graph.flights.length; shown.element.getBoundingClientRect = () => ({ width, height: 600 }); shown.resize(); return graph.flights.length - before; };
  send('pointerdown', 100, 100);
  send('pointerup', 100, 100);
  assert.equal(flown(500), 1);
  send('pointerdown', 100, 100);
  send('pointermove', 150, 100);
  send('pointerup', 150, 100);
  assert.equal(flown(800), 0);
});

test('the wheel zooms, and a scroll of the page that comes over the picture stays one of the page until it rests', async () => {
  const { shown, graph, timers } = await picture();
  graph.told.onEngineStop();
  timers.at(-1).run();
  const wheel = (at, on, keys) => { const event = Object.assign(new Event('wheel'), keys); let stopped = false; Object.defineProperty(event, 'timeStamp', { value: at }); event.stopPropagation = () => { stopped = true; }; on.dispatchEvent(event); return stopped; };
  wheel(1000, page);
  assert.ok(wheel(1100, shown.element), 'the library does not hear of it');
  assert.ok(wheel(1450, shown.element), 'as long as it goes on');
  assert.ok(!graph.running && !shown.moved, 'and nothing is drawn for it');
  assert.ok(!wheel(1500, shown.element, { ctrlKey: true }) && graph.running, 'a pinch zooms at once');
  assert.ok(!wheel(1900, shown.element));
  assert.ok(shown.moved);
});

test('a picture that is alone on its page has every turn of the wheel', async () => {
  const { shown } = await picture({ make: { scrolls: false } });
  let stopped = false;
  page.dispatchEvent(new Event('wheel'));
  shown.element.dispatchEvent(Object.assign(new Event('wheel'), { stopPropagation: () => { stopped = true; } }));
  assert.ok(!stopped && shown.moved);
});

test('every point is drawn to the middle, the farther the more', () => {
  const nodes = [{ x: 100, y: 0, z: -50, vx: 0, vy: 0, vz: 1 }], force = inward(0.1);
  force.initialize(nodes);
  force(0.5);
  assert.deepEqual([nodes[0].vx, nodes[0].vy, nodes[0].vz], [-5, 0, 3.5]);
});

test('of a search that is not drawn whole the filters are offered, each a click', () => {
  const chosen = [], made = narrower({ limit: 60, suggestions: [{ of: 'Pests', text: 'slug', count: 19, filter: 'name.pest.slug' }] }, filter => chosen.push(filter));
  assert.match(text(made), /To draw all of a search, narrow it.*Pests: slug 19/);
  all(made, 'button')[0].dispatchEvent(new Event('click'));
  assert.deepEqual(chosen, ['name.pest.slug']);
  assert.equal(narrower({ limit: 60, suggestions: [] }), null);
});

// ── how much is drawn: size.js ──
const LARGE = { ...DRAWING, total: 483, limit: 60, sort: 'newest', left_out: 39, choices: { documents: [30, 60, 120, 250, 483], shared: [28, 60] } };
const options = list => list.children.map(one => [one.attributes.value, text(one), one.hasAttribute('selected')]);

test('what the browser keeps is used only when it is a size', () => {
  assert.deepEqual(read('{"documents":120,"shared":60}'), { documents: 120, shared: 60 });
  assert.deepEqual(read('{"documents":"all"}'), { documents: ALL, shared: null });
  for (const none of [null, '', 'no', 'null', '[]', '{"documents":-3,"shared":"all"}', '{"documents":1.5}', '{"documents":"<b>"}']) assert.deepEqual(read(none), { documents: null, shared: null }, none);
  assert.equal(askedSize({ documents: null, shared: null }), '');
  assert.equal(askedSize({ documents: ALL, shared: 60 }), 'documents=all&shared=60');
});

test('a choice is kept, and another window of the browser is heard', () => {
  const kept = {};
  globalThis.localStorage = { getItem: key => kept[key] ?? null, setItem: (key, value) => { kept[key] = value; } };
  try {
    keep({ documents: 120 });
    keep({ shared: 60 });
    assert.deepEqual(JSON.parse(kept[KEY]), { documents: 120, shared: 60 });
    assert.equal(exportOf('q=shade'), '/export/graph.html?documents=120&shared=60&q=shade');
    kept[KEY] = '{"documents":30}';
    page.dispatchEvent(Object.assign(new Event('storage'), { key: KEY }));
    assert.deepEqual(size(), { documents: 30, shared: null });
    globalThis.localStorage = { getItem() { throw new Error('denied'); }, setItem() { throw new Error('denied'); } };
    keep({ documents: 250 });
    assert.equal(size().documents, 250, 'a browser that keeps nothing has it as long as the page lasts');
  } finally { keep({ documents: null, shared: null }); delete globalThis.localStorage; }
});

test('the sentence says how much of what is drawn, and both numbers can be chosen', () => {
  const chosen = [], made = chooser(LARGE, 'documents', change => chosen.push(change)), [documents, shared] = all(made, 'select');
  assert.match(text(made), /^Draw .* of 483 documents, newest first , and .* of the 42 things they share \.$/);
  assert.deepEqual(options(documents), [['30', 'the first 30', false], ['60', 'the first 60', true], ['120', 'the first 120', false], ['250', 'the first 250', false], ['all', 'all', false]]);
  assert.deepEqual(options(shared), [['28', '28', true], ['60', 'all', false]]);
  for (const [list, value] of [[documents, '120'], [documents, 'all'], [shared, '60']]) { list.value = value; list.dispatchEvent(new Event('change')); }
  assert.deepEqual(chosen, [{ documents: 120 }, { documents: ALL }, { shared: 60 }]);
});

test('as many as may be chosen are not called all when there are more', () => {
  const made = chooser({ ...LARGE, total: 1000, exact: false, limit: 500, sort: null, choices: { documents: [250, 500], shared: [] } }, 'documents', () => {});
  assert.deepEqual(options(all(made, 'select')[0]), [['250', 'the first 250', false], ['all', 'the first 500', true]]);
  assert.match(text(made), /of more than 1,?000 documents/);
  assert.match(text(chooser({ ...LARGE, total: 3, choices: { documents: [], shared: [28, 60] } }, 'documents', () => {})), /^Draw all 3 documents and/);
  assert.equal(chooser(DRAWING, 'documents', () => {}), null, 'nothing to choose');
});

test('a choice draws the same search again, in that size', async () => {
  const { shown, asked, made } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(LARGE);
  await first;
  assert.equal(asked[0].path, '/api/drawing');
  try {
    const again = shown.resize({ documents: 120 });
    assert.deepEqual([asked[1].path, asked[1].query], ['/api/drawing?documents=120', 'q=shade']);
    asked[1].done({ ...LARGE, limit: 120 });
    await again;
  } finally { keep({ documents: null }); }
  assert.equal(made.length, 2);
  assert.match(text(shown.body), /The numbers count the 3 that are drawn/);
});

test('what is shared is listed by what it is, and every document can be opened', () => {
  assert.deepEqual(groups(DRAWING.shared).map(one => [one.label, one.kind, one.things.length]), [['Pests', 'name', 1], ['Beds', 'term', 1], ['Source', 'facet', 1]]);
  const done = [], made = lists({ ...DRAWING, left_out: 2 }, { narrow: filter => done.push(filter), open: id => done.push(id) });
  const buttons = made.flatMap(each => all(each, 'button'));
  [buttons.find(one => text(one).startsWith('slug')), buttons.at(-1)].forEach(button => button.dispatchEvent(new Event('click')));
  assert.deepEqual(done, ['name.pest.slug', 9]);
  assert.match(made.map(text).join(' '), /2 more things that fewer of them share are not drawn/);
  assert.match(text(lists({ documents: DRAWING.documents, shared: [], left_out: 0 }, {})[1]), /share nothing/);
});

// Each point where its name says: known again in the next picture, where it has another position
const STOOD_BEFORE = ({ labels }) => ({ position: { x: 1, y: 2, z: 3 }, target: { x: 0, y: 0, z: 0 }, places: labels.map(label => [label.length, 0, 0]) });

function tab() {
  const asked = [], made = [], steps = [];
  let query = 'q=shade';
  const state = {
    now: () => ({ query: readQuery(query), open: null }),
    ask: (path, given) => new Promise((done, failed) => asked.push({ path, query: given.toString(), done, failed })),
    narrow: filter => steps.push(filter), go: (change, how) => steps.push([change, how])
  };
  const make = (model, act, given) => { const one = { model, act, given, standing: () => STOOD_BEFORE(model), moved: true, element: new Element(), calls: [], turn() {}, start() { this.calls.push('start'); }, run() { this.calls.push('run'); }, halt() { this.calls.push('halt'); }, destroy() { this.calls.push('destroy'); } }; made.push(one); return one; };
  const element = new Element();
  return { made, asked, steps, element, search: value => { query = value; }, shown: new Tab(element, state, undefined, make) };
}

test('only the answer to the present search is drawn, however late another comes', async () => {
  const { shown, asked, made, search, element } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  search('q=sun');
  const second = shown.update({ answer: { query: 'q=sun' } });
  asked[1].done({ ...DRAWING, query: 'q=sun' });
  await second;
  asked[0].done(DRAWING);
  await first;
  assert.equal(made.length, 1);
  assert.equal(JSON.parse(shown.drawn).query, 'q=sun');
  assert.ok(!element.hasAttribute('aria-busy'));
});

test('while an answer is on its way the layout stops, and the same drawing goes on', async () => {
  const { shown, asked, made, element } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  await shown.update({ answer: null });
  await shown.update({ answer: { query: 'q=shade&m=0' } });
  assert.equal(asked.length, 1, 'an answer of another search asks for nothing');
  assert.equal(element.attributes['aria-busy'], 'true');
  assert.equal(made[0].calls.at(-1), 'halt');
  const again = shown.update({ answer: { query: 'q=shade' } });
  asked[1].done(DRAWING);
  await again;
  assert.deepEqual([made.length, made[0].calls.at(-1)], [1, 'run']);
});

test('a click while the answer to the last one is on its way does nothing', async () => {
  const { shown, asked, steps } = tab();
  let act;
  const make = shown.make;
  shown.make = (...given) => { act = given[1]; return make(...given); };
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  act.narrow('name.pest.slug');
  act.narrow('name.pest.slug');
  assert.deepEqual(steps, ['name.pest.slug']);
  await shown.update({ answer: null });
  act.narrow('term..beds:north');
  assert.equal(steps.length, 1);
  const again = shown.update({ answer: { query: 'q=shade' } });
  asked[1].done(DRAWING);
  await again;
  act.narrow('term..beds:north');
  assert.deepEqual(steps, ['name.pest.slug', 'term..beds:north']);
});

test('a filter that is offered is taken once per click', async () => {
  const { shown, asked, steps } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done({ query: 'q=shade', total: 90, limit: 60, exact: true, documents: DRAWING.documents, shared: [], left_out: 0, suggestions: [{ of: 'Pests', text: 'slug', count: 19, filter: 'name.pest.slug' }] });
  await first;
  const button = all(shown.body, 'button').find(one => text(one).startsWith('Pests'));
  button.dispatchEvent(new Event('click'));
  button.dispatchEvent(new Event('click'));
  assert.deepEqual(steps, ['name.pest.slug']);
});

test('a suggestion that leaves more than are drawn is said to', () => {
  const said = count => text(narrower({ limit: 60, suggestions: [{ of: 'Pests', text: 'slug', count, filter: 'name.pest.slug' }] }, () => {}));
  assert.match(said(80), /None of these leaves 60 or fewer by itself/);
  assert.match(said(80), /slug 80/);
  assert.doesNotMatch(said(19), /None of these/);
});

test('a page that is not looked at is not laid out, and leaving ends it', async () => {
  const { shown, asked, made } = tab();
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  shown.seen(false);
  shown.seen(true);
  assert.deepEqual(made[0].calls.slice(-2), ['halt', 'run']);
  shown.leave();
  assert.equal(made[0].calls.at(-1), 'destroy');
});

test('a picture that cannot start, as without WebGL, leaves the lists', async () => {
  const { shown, asked, made } = tab(), log = console.error;
  const make = shown.make;
  shown.make = (...given) => Object.assign(make(...given), { start: () => Promise.reject(new Error('The picture cannot be drawn here: it needs WebGL.')) });
  console.error = () => {};
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  await new Promise(done => setImmediate(done));
  console.error = log;
  assert.match(text(shown.body), /needs WebGL.*Shared by these documents/);
  assert.deepEqual(all(shown.body, 'canvas'), []);
  assert.equal(made[0].calls.at(-1), 'destroy');
  assert.equal(shown.picture, null);
});

test('the picture has buttons to turn it, to come closer and to see all of it, and says how the mouse moves it', async () => {
  const { shown, asked, made } = tab(), turns = [];
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  made[0].turn = steps => turns.push(steps);
  const buttons = all(shown.body.children[1], 'button');
  assert.deepEqual(buttons.map(one => one.attributes['aria-label']), ['Turn left', 'Turn right', 'Closer', 'Farther', 'All of it']);
  buttons.slice(0, 2).forEach(button => button.dispatchEvent(new Event('click')));
  assert.deepEqual(turns, [-1, 1]);
  assert.match(text(shown.body.children[2]), /Drag to turn it.*to move it.*to zoom/);
});

test('without a way to draw, the lists still say it', async () => {
  const { shown, asked } = tab(), log = console.error;
  shown.make = () => { throw new Error('The graph needs a browser with WebGL 2.'); };
  console.error = () => {};
  const first = shown.update({ answer: { query: 'q=shade' } });
  asked[0].done(DRAWING);
  await first;
  console.error = log;
  assert.match(text(shown.body), /WebGL 2.*Shared by these documents/);
});

// Ferns lead to Mosses, which share nothing with them but the north bed; and Mosses lead back
const LINKS = [{ from: 7, to: 9, kind: 'embed' }, { from: 7, to: 9, kind: 'link' }, { from: 7, to: 9, kind: 'link' }, { from: 9, to: 7, kind: null },
  { from: 8, to: 8, kind: 'link' }, { from: 8, to: 404, kind: 'link' }];

test('a link is a line of its own from one document to another, once for each direction, with every kind it has', () => {
  const made = buildModel({ ...DRAWING, links: LINKS });
  assert.deepEqual(made.arrows, [{ from: 0, to: 2, kinds: ['embed', 'link'] }, { from: 2, to: 0, kinds: [] }]);
  assert.deepEqual([...made.layers.link.ends], [0, 2, 2, 0]);
  assert.deepEqual([made.near[0].filter(i => i === 2), made.near[2].filter(i => i === 0)], [[2], [0]], 'each is near the other once');
  assert.deepEqual([...buildModel(DRAWING).layers.link.ends], [], 'a drawing from before has none');
  assert.equal(linksOf(made).filter(one => one.layer === 'link').length, 2, 'and the layout pulls them together');
  assert.deepEqual(arrows([{ from: 1, to: 2, kind: 'x' }], new Map()), []);
});

test('two documents that share nothing are joined by their link', () => {
  const made = buildModel({ documents: DRAWING.documents.slice(0, 2), shared: [], links: [{ from: 7, to: 8, kind: 'link' }] });
  assert.deepEqual([made.near, [...made.links]], [[[1], [0]], [1, 1]]);
  assert.equal(brightness(made, 0)[1], 1);
});

test('a link is drawn in the ink of the theme, thicker than what is shared', () => {
  assert.equal(LAYERS.link.token, 'ink');
  assert.ok(LAYERS.link.wide > 1 && LAYERS.link.alpha > Math.max(LAYERS.name.alpha, LAYERS.term.alpha, LAYERS.facet.alpha));
});

test('the links are listed in words: from which to which, and of what kind', () => {
  const done = [], drawing = { ...DRAWING, links: LINKS.slice(0, 2), links_left_out: 3 };
  const made = lists(drawing, { narrow() {}, open: id => done.push(id) });
  const list = made.find(one => one.className === 'linked');
  assert.match(text(made[0]), /Leads to/);
  assert.match(text(list), /2 links between these documents/);
  assert.deepEqual(all(list, 'li').map(text), ['Ferns → Mosses embed', 'Ferns → Mosses link']);
  assert.match(text(list), /3 more links between them are not drawn/);
  all(list, 'button')[1].dispatchEvent(new Event('click'));
  assert.deepEqual(done, [9]);
  assert.equal(lists(DRAWING, {}).find(one => one.className === 'linked'), undefined, 'none, no list');
  assert.doesNotMatch(text(lists(DRAWING, {})[0]), /Leads to/);
});

test('documents that only links join are not said to have nothing that joins them', () => {
  const said = text(lists({ documents: DRAWING.documents, shared: [], left_out: 0, links: LINKS.slice(0, 1) }, {})[1]);
  assert.match(said, /share nothing\. Links join them\./);
});

test('the kind of a link is text, whatever its source wrote', () => {
  const hostile = '<img src=x onerror=alert(1)>';
  const list = linked(DRAWING.documents, [{ from: 7, to: 8, kind: hostile }], 0, () => {});
  assert.deepEqual(all(list, 'img'), []);
  assert.ok(all(list, 'small')[0].children.includes(hostile));
});

test('the page to take away is of the search that is drawn', () => {
  assert.equal(exportOf({ toString: () => 'q=shade&f=facet.room.hall' }), '/export/graph.html?q=shade&f=facet.room.hall');
  assert.equal(exportOf({ toString: () => '' }), '/export/graph.html');
});

test('the button to take the graph away says what one gets, and is pressed once until the file is made', async () => {
  let end;
  const times = [], made = download(said => { times.push(said); said('Making the file…'); return new Promise(done => { end = done; }); }), [button] = all(made, 'button');
  assert.match(text(button), /Download this graph/);
  assert.match(text(made), /interactive web page in one file, which opens with that view/);
  button.dispatchEvent(new Event('click'));
  button.dispatchEvent(new Event('click'));
  assert.equal(times.length, 1);
  assert.match(text(made), /Making the file/);
  end();
  await new Promise(done => setTimeout(done));
  assert.equal(button.disabled, false);
});

// ── a picture that begins as another stood ──
const STOOD = { width: 800, height: 600, position: { x: 100, y: 0, z: 0 }, target: { x: 0, y: 0, z: 0 }, places: Array.from({ length: 6 }, (_, i) => [i, 2 * i, 3 * i]) };

test('a picture says how it stands, and another of the same drawing begins so without a layout', async () => {
  const { graph, shown } = await picture({ make: { base: STOOD } });
  assert.deepEqual([graph.told.warmupTicks, graph.told.cooldownTicks], [0, 0]);
  assert.deepEqual(graph.data.nodes.map(({ x, y, z }) => [x, y, z]), STOOD.places);
  graph.told.onEngineStop();
  assert.deepEqual(graph.position, STOOD.position);
  assert.deepEqual(shown.standing(), STOOD);
});

test('Home brings back how it began, after it was turned and after all of it was shown', async () => {
  const { graph, shown } = await picture({ make: { base: STOOD } });
  graph.told.onEngineStop();
  for (const away of [() => shown.turn(1), () => shown.refit()]) {
    away();
    assert.notDeepEqual(graph.position, STOOD.position);
    assert.ok(shown.moved);
    shown.home();
    assert.deepEqual(graph.position, STOOD.position);
  }
});

test('a camera is held away from what it looks at, and one that is farther stays', () => {
  const at = { x: 1, y: 0, z: 0 };
  assert.deepEqual(held({ x: 11, y: 0, z: 0 }, at, 40), { x: 41, y: 0, z: 0 });
  assert.deepEqual(held({ x: 51, y: 0, z: 0 }, at, 40), { x: 51, y: 0, z: 0 });
  assert.deepEqual(held(at, at, 40), at);
});

test('a narrower picture is seen from farther away, and a wider one from as near', () => {
  assert.deepEqual(framed(STOOD, 400, 600).position, { x: 200, y: 0, z: 0 });
  assert.deepEqual(framed(STOOD, 1600, 600).position, STOOD.position);
});

test('a picture that takes the place of another goes on from where that stood', async () => {
  const places = STOOD.places.map((place, i) => i === 2 ? undefined : place);
  const { graph, shown } = await picture({ make: { from: { places, position: STOOD.position, target: STOOD.target } } });
  assert.deepEqual([graph.told.warmupTicks, graph.told.cooldownTicks], [0, 300], 'it is laid out anew, from there');
  assert.deepEqual(graph.data.nodes.map(({ x }) => x), [0, 1, 20, 3, 4, 5], 'one that is new gets a place from the library');
  assert.deepEqual(graph.position, STOOD.position);
  graph.told.onEngineStop();
  assert.notDeepEqual(graph.position, STOOD.position, 'and all of it is shown');
  assert.ok(graph.position.x > graph.target.x && Math.abs(graph.position.z - graph.target.z) < 1e-6, 'from the same side');
  assert.equal(shown.moved, false);
});

// ── what the reader takes out: hidden.js ──
const WITH_LINKS = { ...DRAWING, links: LINKS }, PESTS = kindOf(DRAWING.shared[0]);

test('a kind, a single thing and the arrows can be hidden and come back; every document stays', () => {
  const hidden = new Hidden();
  hidden.kind(PESTS);
  hidden.thing('term.beds.north');
  hidden.kind(ARROWS);
  const left = hidden.of(WITH_LINKS);
  assert.deepEqual([left.shared.map(one => one.text), left.links, left.documents.length], [['main'], [], 3]);
  assert.equal(WITH_LINKS.shared.length, 3, 'the drawing itself stays as it is');
  assert.deepEqual(hidden.names(WITH_LINKS), ['Pests', 'Leads to', 'north']);
  hidden.thing('name.pest.slug');
  assert.deepEqual(hidden.names(WITH_LINKS), ['Pests', 'Leads to', 'north'], 'the kind says it already');
  assert.deepEqual(Hidden.read(JSON.parse(JSON.stringify(hidden))), hidden);
  hidden.clear();
  assert.deepEqual(hidden.of(WITH_LINKS), WITH_LINKS);
  assert.deepEqual([null, { kinds: 3, things: [7, {}] }].map(kept => Hidden.read(kept)), [new Hidden(), new Hidden()], 'a file may say anything');
});

test('what is hidden is of one search, whatever its order and page', () => {
  hiddenOf(readQuery('q=moss')).kind(PESTS);
  assert.ok(hiddenOf(readQuery('q=moss&s=oldest&p=2')).kinds.has(PESTS));
  assert.equal(hiddenOf(readQuery('q=moss&f=facet.room.hall')).kinds.size, 0);
});

test('a switch takes its kind out of the picture, the rest goes on from its place, and Show all brings it back', async () => {
  const { shown, asked, made, search } = tab();
  search('q=hiding');
  const first = shown.update({ answer: { query: 'q=hiding' } });
  asked[0].done({ ...WITH_LINKS, query: 'q=hiding' });
  await first;
  const press = name => all(shown.body, 'button').find(one => text(one).startsWith(name) || one.attributes['aria-label'] === name).dispatchEvent(new Event('click'));
  assert.match(text(shown.body.children[0]), /Too much in the graph/);
  press('Pests');
  assert.equal(made[0].calls.at(-1), 'destroy');
  assert.deepEqual(made[1].model.labels, ['Ferns', 'Hostas', 'Mosses', 'north', 'main', '“hiding”']);
  assert.deepEqual(made[1].given.from, { position: { x: 1, y: 2, z: 3 }, target: { x: 0, y: 0, z: 0 }, places: [5, 6, 6, 5, 4, 8].map(x => [x, 0, 0]) });
  assert.match(text(shown.body.children[0]), /Hidden \(1\): *Pests *Show all/);
  press('Hide north in the graph');
  assert.deepEqual(made[2].model.labels.slice(3), ['main', '“hiding”']);
  assert.ok(all(shown.body, 'button').some(one => one.attributes['aria-label'] === 'Show north in the graph'));
  press('Show all');
  assert.deepEqual(made[3].model.labels.slice(3), ['slug', 'north', 'main', '“hiding”']);
  assert.deepEqual(made[3].given.from.places[3], [4, 0, 0], 'what comes back does so at its old place');
  assert.equal(asked.length, 1, 'nothing is asked of the server');
});

// ── the search itself as a point: asked.js ──
test('the search is the last point, joined to each document, and what it says is its words, its filters and how many were found', () => {
  const asked = pointOf(['“shade”', 'Pests: slug'], DRAWING, 'notes'), made = buildModel({ ...DRAWING, asked });
  assert.deepEqual([made.N, made.asked, made.labels[6], made.near[6]], [7, 6, '“shade”, Pests: slug', [0, 1, 2]]);
  assert.deepEqual([...made.layers.asked.ends], [0, 6, 1, 6, 2, 6]);
  assert.deepEqual(made.tip, { kind: 'Your search', title: '“shade”', lines: ['Pests: slug', '3 notes found'] });
  assert.equal(pointOf(['“shade”'], DRAWING, 'notes', false).tip.kind, 'What was searched for');
  assert.equal(pointOf([], DRAWING, 'notes'), null, 'a search for everything asks nothing');
  assert.deepEqual([buildModel(DRAWING).asked, buildModel(DRAWING).N], [-1, 6]);
  assert.equal(new Set(keysOf(made)).size, 7, 'each keeps its own place');
});

test('how many were found says when not all of them are drawn', () => {
  assert.equal(foundIn({ ...DRAWING, total: 483 }, 'notes'), '483 notes found; the first 3 are drawn');
  assert.equal(foundIn({ ...DRAWING, total: 1000, exact: false }, 'notes'), 'more than 1,000 notes found; the first 3 are drawn');
  assert.equal(foundIn({ documents: [1], total: 2, exact: true }, 'notes'), '2 notes found; the first 1 is drawn');
});

test('the search is shown in a small picture and not in a large one, until the reader says otherwise', () => {
  const small = { documents: Array(12) }, large = { documents: Array(13) }, hidden = new Hidden();
  assert.deepEqual([hidden.asks(small), hidden.asks(large)], [true, false]);
  hidden.ask(small);
  assert.deepEqual([hidden.asks(small), hidden.asked], [false, false]);
  hidden.clear();
  assert.ok(hidden.asks(small), 'Show all brings it back');
  hidden.ask(large);
  assert.ok(hidden.asks(large));
  hidden.clear();
  assert.ok(hidden.asks(large), 'and takes nothing away');
  hidden.ask(large);
  assert.equal(hidden.asked, null, 'as it was from the start, which is not hidden by anybody');
});

test('the tooltip of the search is its own, and a click on it leads nowhere', async () => {
  const went = [], asked = pointOf(['“shade”'], DRAWING, 'notes');
  const { shown, graph, tips } = await picture({ drawing: { ...DRAWING, asked }, act: { open: id => went.push(id), narrow: filter => went.push(filter) } });
  graph.told.onNodeHover(graph.data.nodes[6]);
  assert.deepEqual(tips, [asked.tip]);
  graph.told.onNodeClick(graph.data.nodes[6]);
  assert.deepEqual(went, []);
  shown.destroy();
});

test('the question mark is not written over a ball that is before it', () => {
  const back = { x: 0, y: 0, reach: 9, scale: 1 };
  assert.ok(open([back], 0) && open([back, { x: 20, y: 0, reach: 9, scale: 2 }, null], 0));
  assert.ok(open([back, { x: 3, y: 0, reach: 9, scale: 0.5 }], 0), 'one behind it covers nothing');
  assert.ok(!open([back, { x: 3, y: 0, reach: 9, scale: 2 }], 0));
  assert.ok(!open([back], -1) && !open([null], 0));
});

test('a switch takes the search out of the picture', async () => {
  const { shown, asked, made, search } = tab();
  search('q=asking');
  const first = shown.update({ answer: { query: 'q=asking' } });
  asked[0].done({ ...DRAWING, query: 'q=asking' });
  await first;
  assert.equal(made[0].model.asked, 6);
  all(shown.body, 'button').find(one => text(one).includes('Your search')).dispatchEvent(new Event('click'));
  assert.equal(made[1].model.asked, -1);
  assert.match(text(shown.body.children[0]), /Hidden \(1\): *Your search/);
});

test('where nothing can be hidden nothing is said of it', () => {
  assert.equal(without({ documents: DRAWING.documents, shared: [] }, new Hidden(), () => {}), null);
});
